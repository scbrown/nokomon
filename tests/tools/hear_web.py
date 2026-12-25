#!/usr/bin/env python3
"""Record what the web build with a sound pack sends to the loudspeaker, and look for faults
of the voice that only a browser has.

Usage: tests/tools/tone_pack.py PACK 20
       NOKOMON_SOUND_PACK=PACK scripts/build_game.sh web
       tests/tools/hear_web.py [--build FOLDER] [--recording FILE.wav]

Plays the opening in headless Chrome with real keys, and there
- hides the page behind another tab for a while, as a locked phone does: all has to be silent;
- goes on in the middle of a line: it has to fade and not break off, which clicks;
- taps on quickly: no line may be heard for a moment only;
- cuts the first hint short in the world, where nothing else sounds at that time.

It fails for each of these faults. That needs the plain tones of tone_pack.py, long enough to
be cut short on a slow computer as well: in real speech
a click cannot be told from a consonant, so with --speech it only prints what it measured.
FOLDER holds index.html; default is build/web. Needs google-chrome (or CHROME) and numpy.
"""

import argparse
import base64
import shutil
import sys
import tempfile
import time
import wave
from pathlib import Path

import numpy

import smoke_build
from smoke_build import OPENING_LINES, WebGame, expect_clean_log, leave_start_menu, wait_for

# As in tone_pack.py.
VOICE_HERTZ = 3100
HIDDEN_SECONDS = 3.0
# From the moment that the page knows it is hidden.
HIDING_SECONDS = 0.3
SILENT_DB = -70
# What a tone that ends within one sample puts between 5 and 12 kHz is far above this.
CLICK_DB = -58
# Quieter than any voice, louder than the voice's fading end.
VOICE_DB = -40
SPEECH_DB = -30
# A line that sounds for less than this was begun for nothing.
SCRAP_SECONDS = 0.5

# Runs before the page: keeps every sample that goes to the loudspeaker.
RECORD = """
(() => {
  const chunks = [];
  let context = null, recorder = null, waiting = [];
  window.heardSamples = 0;
  window.heardSince = (from) => {
    const all = new Int16Array(window.heardSamples);
    let at = 0;
    for (const chunk of chunks) { all.set(chunk, at); at += chunk.length; }
    const bytes = new Uint8Array(all.buffer, from * 2);
    let text = '';
    for (let i = 0; i < bytes.length; i += 32768) text += String.fromCharCode(...bytes.subarray(i, i + 32768));
    return btoa(text);
  };
  window.heardRate = () => context ? context.sampleRate : 0;
  const code = `registerProcessor('heard', class extends AudioWorkletProcessor {
    constructor() { super(); this.block = new Int16Array(2048); this.at = 0; }
    process(inputs) {
      const samples = inputs[0][0];
      for (let i = 0; i < 128; i++) {
        const value = samples ? samples[i] : 0;
        this.block[this.at++] = Math.max(-32768, Math.min(32767, Math.round(value * 32767)));
        if (this.at === this.block.length) { this.port.postMessage(this.block.slice()); this.at = 0; }
      }
      return true;
    }
  })`;
  const connect = AudioNode.prototype.connect;
  AudioNode.prototype.connect = function (target, ...rest) {
    if (target === this.context.destination && this !== recorder) {
      if (context === null) {
        context = this.context;
        context.audioWorklet.addModule(URL.createObjectURL(new Blob([code], {type: 'text/javascript'}))).then(() => {
          recorder = new AudioWorkletNode(context, 'heard');
          recorder.port.onmessage = (event) => { chunks.push(event.data); window.heardSamples += event.data.length; };
          connect.call(recorder, context.destination);
          waiting.forEach((node) => connect.call(node, recorder));
          waiting = [];
        });
      }
      if (recorder) connect.call(this, recorder); else waiting.push(this);
    }
    return connect.call(this, target, ...rest);
  };
})();
"""


class HeardGame(WebGame):
    has_tones = True
    is_speech = False

    def _launch(self):
        super()._launch()
        self._send("Page.addScriptToEvaluateOnNewDocument", source=RECORD)

    def now(self):
        """How many samples have been heard."""
        return self._evaluate("window.heardSamples")

    def heard(self):
        rate = self._evaluate("window.heardRate()")
        samples = numpy.frombuffer(base64.b64decode(self._evaluate("window.heardSince(0)")), "<i2") / 32768
        return rate, samples

    def is_spoken_to(self):
        """Whether the voice is heard right now."""
        rate = self._evaluate("window.heardRate()")
        last = f"window.heardSince(Math.max(0, window.heardSamples - {rate // 5}))"
        samples = numpy.frombuffer(base64.b64decode(self._evaluate(last)), "<i2") / 32768
        if not self.is_speech:
            samples = band(rate, samples, VOICE_HERTZ - 80, VOICE_HERTZ + 80)
        return level(samples) > (SPEECH_DB if self.is_speech else VOICE_DB)

    def wait_for_voice(self):
        wait_for("the voice", self.is_spoken_to, 40)
        time.sleep(0.4)

    def hide(self, seconds):
        """Another tab comes to the front for so long. Returns how much was heard before and after."""
        here = self.session
        target = self._send("Target.getTargetInfo")["targetInfo"]["targetId"]
        self.session = None
        other = self._send("Target.createTarget", url="about:blank")["targetId"]
        self._send("Target.activateTarget", targetId=other)
        self.session = here
        # Read in the page after its own listeners have been called.
        wait_for("the page to be hidden", lambda: self._evaluate("document.visibilityState") == "hidden", 10)
        before = self.now()
        time.sleep(seconds)
        after = self.now()
        self.session = None
        self._send("Target.activateTarget", targetId=target)
        self._send("Target.closeTarget", targetId=other)
        self.session = here
        return before, after


def decibels(value):
    return 20 * numpy.log10(max(float(value), 1e-6))


def level(samples):
    return decibels(numpy.sqrt(numpy.mean(samples ** 2))) if len(samples) else decibels(0)


def band(rate, samples, lowest, highest):
    strengths = numpy.fft.rfft(samples)
    pitches = numpy.fft.rfftfreq(len(samples), 1 / rate)
    strengths[(pitches < lowest) | (pitches > highest)] = 0
    return numpy.fft.irfft(strengths, len(samples))


def loudness(samples, window):
    """The level of every `window` samples, one after the other."""
    count = len(samples) // window
    return numpy.sqrt(numpy.mean(samples[:count * window].reshape(count, window) ** 2, axis=1))


def stretches(rate, samples):
    """From when to when the tone of the voice is heard, in seconds."""
    window = rate // 100
    is_loud = loudness(band(rate, samples, VOICE_HERTZ - 80, VOICE_HERTZ + 80), window) > 10 ** (VOICE_DB / 20)
    edges = numpy.flatnonzero(numpy.diff(numpy.concatenate(([0], is_loud.astype(int), [0]))))
    return [(start * window / rate, end * window / rate) for start, end in edges.reshape(-1, 2)]


def click(rate, samples, at):
    """The loudest 3 ms between 5 and 12 kHz around the sample `at`."""
    part = samples[max(0, at - rate // 5):at + rate // 2]
    return decibels(loudness(band(rate, part, 5000, 12000), rate * 3 // 1000).max())


def play(game):
    """Returns the sample at which each thing was done."""
    game.start()
    leave_start_menu(game, lambda _moment: None)
    marks = {}
    game.wait_for_voice()
    marks["hidden"] = game.hide(HIDDEN_SECONDS)
    game.pause(0.5)
    game.key("f")
    game.wait_for_voice()
    marks["next line"] = game.now()
    for _line in range(OPENING_LINES - 1):
        game.key("f")
        game.pause(0.5)
    game.key("Return")
    wait_for("the save with the familiar's name", game.save, 15)
    game.pause(1.0)
    game.key("f")
    game.pause(0.5)
    # The first friend stands on the right and speaks three lines.
    game.key("d")
    game.pause(0.5)
    marks["quick from"] = game.now()
    for _line in range(4):
        game.key("f", 0.05)
        time.sleep(0.12)
    # The first hint.
    time.sleep(1.0)
    game.wait_for_voice()
    marks["hint cut"] = game.now()
    game.key("f")
    game.pause(1.0)
    return marks


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--build", type=Path, help="the folder of a web build")
    parser.add_argument("--recording", type=Path, help="write down what was heard")
    parser.add_argument("--speech", action="store_true", help="the pack holds real speech: only measure")
    options = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="nokomon_hear_", ignore_cleanup_errors=True) as folder:
        work = Path(folder)
        if options.build:
            shutil.copytree(options.build, work / "build/web")
            smoke_build.ROOT = work
        smoke_build.BuildHandler.pages = {}
        game = HeardGame(work)
        game.is_speech = options.speech
        try:
            marks = play(game)
            rate, samples = game.heard()
            log = game.log
        finally:
            game.close()
    if options.recording:
        with wave.open(str(options.recording), "wb") as file:
            file.setparams((1, 2, rate, len(samples), "NONE", ""))
            file.writeframes((samples * 32767).astype("<i2").tobytes())
    print({name: numpy.round(numpy.array(at) / rate, 2).tolist() for name, at in marks.items()})

    faults = []
    before, after = marks["hidden"]
    visible = level(samples[before - rate:before])
    hidden = level(samples[before + int(HIDING_SECONDS * rate):after])
    print(f"hidden page: {visible:.1f} dB before, {hidden:.1f} dB behind the other tab")
    if hidden > SILENT_DB:
        faults.append("the hidden page goes on sounding")
    for name in ("next line", "hint cut"):
        strength = click(rate, samples, marks[name])
        print(f"{name}: {strength:.1f} dB between 5 and 12 kHz")
        if strength > CLICK_DB:
            faults.append(f"{name}: the voice breaks off with a click")
    if not options.speech:
        spoken = stretches(rate, samples)
        print("the voice, in seconds: " + ", ".join(f"{start:.2f} to {end:.2f}" for start, end in spoken))
        scraps = [end - start for start, end in spoken if start > marks["quick from"] / rate and end - start < SCRAP_SECONDS]
        if scraps:
            faults.append("tapping on quickly lets %d lines begin for nothing" % len(scraps))
        expect_clean_log(log)
    for fault in faults:
        print("  FAULT: " + fault)
    return int(bool(faults) and not options.speech)


if __name__ == "__main__":
    sys.exit(main())
