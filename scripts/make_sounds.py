#!/usr/bin/env python3
"""Make every sound of the game in assets/sound/ by simple synthesis.

Usage: scripts/make_sounds.py [--check] [FOLDER]

Nothing here is recorded or downloaded: each sound is a few notes and some
filtered noise, written down below. Needs only Python. The same source gives the
same bytes on every machine: what the C library computes is rounded before it is
used, and all chance comes from the sound's name. --check writes nothing and fails
when a committed file differs, is missing, or has no source.

Short sounds are .wav files, which Godot packs to a fifth when it imports them. The
places and the music are long, so their files (.tres) hold them packed already, with
the very bytes that Godot's import would make. The game plays the same either way,
apart from a click at the end of a loop, which resource() avoids.

Tone: 1900, wood, brass, reeds, water, leaves. Soft and short, nothing shrill, so
hardly anything lies above 2500 Hz.
"""

import array
import base64
import math
import random
import re
import struct
import sys
import zlib
from pathlib import Path

FOLDER = Path(__file__).resolve().parents[1] / "assets/sound"
RATE = 16000
# Quiet and dull enough for less, which keeps the long files small.
PLACE_RATE = 12000
PLACE_SECONDS = 10
# What is long and therefore packed in the repository. Sound.path_of() has the same list.
PACKED = ("places/", "music/")
# No sound goes further, so that several at once still fit.
HIGHEST_PEAK = 0.5
# An evolved creature calls two pitches (whole tones) lower than its first form.
LOWER = 2 ** (-4 / 12)

TABLE = 4096
BLOCK = 32
SINE = [round(math.sin(math.tau * index / TABLE), 9) for index in range(TABLE)]

# How strong each overtone is, from the pitch itself upwards.
TIMBRES = {
    "flute": [1, 0.14, 0.05],
    "reed": [1, 0.2, 0.5, 0.12, 0.25, 0.06, 0.1],
    "brass": [1, 0.6, 0.35, 0.18, 0.08],
    "wood": [1, 0.08, 0, 0.12],
    "pure": [1],
}
NOTES = {"C": -9, "D": -7, "E": -5, "F": -4, "F#": -3, "G": -2, "A": 0, "B": 2}


def exact(value):
    """The C library may differ in the last digit; this does not."""
    return round(value, 9)


def tone(name):
    """The pitch of a note such as F#4 in Hz."""
    return exact(440 * 2 ** (NOTES[name[:-1]] / 12 + int(name[-1]) - 4))


def rise(part):
    """From 0 to 1 without a corner."""
    return 0.5 - 0.5 * SINE[int(part * TABLE / 2 + TABLE / 4) % TABLE]


def wave(timbre, pitch, rate):
    """One turn of this timbre, without overtones that the rate cannot hold."""
    parts = [(k, loud) for k, loud in enumerate(TIMBRES[timbre], 1) if loud and k * pitch < rate * 0.4]
    turn = [sum(loud * SINE[index * k % TABLE] for k, loud in parts) for index in range(TABLE)]
    top = max(map(abs, turn))
    return [value / top for value in turn]


class Sheet:
    """The samples of one sound. On a loop, what runs past the end goes on at the start."""

    def __init__(self, name, seconds, rate=RATE, loop=False):
        self.rate = rate
        self.loop = loop
        self.samples = [0.0] * round(seconds * rate)
        self.random = random.Random(zlib.crc32(name.encode()))

    def _envelope(self, count, attack, fall, release):
        """Loudness at the start of each block, and one more."""
        seconds = count / self.rate
        result = []
        for block in range(count // BLOCK + 2):
            at = min(block * BLOCK / self.rate, seconds)
            value = rise(at / attack) if at < attack else 1.0
            if fall:
                value *= math.exp(-at / fall)
            if seconds - at < release:
                value *= rise((seconds - at) / release)
            result.append(exact(value))
        return result

    def _add(self, at, values, scale):
        samples, size = self.samples, len(self.samples)
        start = round(at * self.rate)
        for index, value in enumerate(values, start):
            if index >= size:
                if not self.loop:
                    break
                index %= size
            samples[index] += value * scale

    def note(self, at, seconds, pitch, loud, timbre="flute", attack=0.012, fall=None, release=0.03,
             bend=0, bend_from=0, sway=0.0, sway_rate=5.5, flutter=0.0, flutter_rate=20):
        """`bend_from` and `bend` are half tones off the pitch at the start and at the
        end; `sway` moves the pitch up and down, `flutter` the loudness."""
        rate, count = self.rate, round(seconds * self.rate)
        turn = wave(timbre, pitch * 2 ** (max(bend, bend_from, 0) / 12), rate)
        envelope = self._envelope(count, attack, fall, release)
        phase, values = 0.0, []
        for block in range(count // BLOCK + 1):
            now = block * BLOCK / rate
            half_tones = bend_from + (bend - bend_from) * now / seconds
            half_tones += sway * SINE[int(now * sway_rate * TABLE) % TABLE]
            step = exact(pitch * 2 ** (half_tones / 12) * TABLE / rate)
            level, slope = envelope[block], (envelope[block + 1] - envelope[block]) / BLOCK
            if flutter:
                before = 1 - flutter * rise(now * flutter_rate * 2 % 2)
                after = 1 - flutter * rise((now + BLOCK / rate) * flutter_rate * 2 % 2)
                slope = (envelope[block + 1] * after - level * before) / BLOCK
                level *= before
            for _ in range(min(BLOCK, count - block * BLOCK)):
                values.append(turn[int(phase)] * level)
                level += slope
                phase += step
                if phase >= TABLE:
                    phase -= TABLE
        self._add(at, values, loud)

    def _band(self, white, pitches, sharp):
        """Only what lies around these pitches, one for each block. A state-variable
        filter, which stays calm while its pitch moves."""
        low = band = 0.0
        damping = 1 / sharp
        result = []
        for block, pitch in enumerate(pitches):
            g = exact(math.tan(math.pi * pitch / self.rate))
            first = exact(1 / (1 + g * (g + damping)))
            second = g * first
            third = g * second
            for value in white[block * BLOCK:(block + 1) * BLOCK]:
                rest = value - low
                now = first * band + second * rest
                level = low + second * band + third * rest
                band = 2 * now - band
                low = 2 * level - low
                result.append(now)
        return result

    def noise(self, at, seconds, pitch, loud, sharp=1.0, attack=0.005, fall=None, release=0.03, to=None,
              flutter=0.0, flutter_rate=20):
        """Breath, leaves, earth or water: noise around a pitch that glides to `to`."""
        count = round(seconds * self.rate)
        white = [self.random.random() * 2 - 1 for _ in range(count)]
        blocks = count // BLOCK + 1
        end = pitch if to is None else to
        values = self._band(white, [pitch + (end - pitch) * block / blocks for block in range(blocks)], sharp)
        envelope = self._envelope(count, attack, fall, release)
        for index in range(count):
            block, part = divmod(index, BLOCK)
            level = envelope[block] + (envelope[block + 1] - envelope[block]) * part / BLOCK
            if flutter:
                level *= 1 - flutter * rise(index / self.rate * flutter_rate * 2 % 2)
            values[index] *= level
        self._add(at, values, loud / max(map(abs, values)))

    def bed(self, pitch, loud, sharp=0.7, swell=0.5, turns=(1, 3), drift=0.0):
        """Noise all through a loop. It swells and drifts whole `turns` in one round, and
        the filter starts as the end leaves it, so that no place differs from another."""
        count = len(self.samples)
        white = [self.random.random() * 2 - 1 for _ in range(count)]
        blocks = -(-count // BLOCK)
        starts = [self.random.random() for _ in turns]

        def wander(block):
            return sum(
                SINE[int((turn * block / blocks + start) * TABLE) % TABLE] for turn, start in zip(turns, starts)
            ) / len(turns)

        ways = [wander(block) for block in range(blocks + 1)]
        pitches = [pitch * (1 + drift * way) for way in ways[:blocks]]
        warm = blocks // 8 * BLOCK
        values = self._band(white[-warm:] + white, pitches[-(warm // BLOCK):] + pitches, sharp)[warm:]
        for index in range(count):
            block, part = divmod(index, BLOCK)
            way = ways[block] + (ways[block + 1] - ways[block]) * part / BLOCK
            values[index] *= 1 - swell * (0.5 - 0.5 * way)
        self._add(0, values, loud / max(map(abs, values)))

    def knock(self, at, pitch, loud, fall=0.05):
        """Wood on wood."""
        self.note(at, fall * 5, pitch, loud, "wood", 0.003, fall)
        self.note(at, fall * 2, pitch * 2.76, loud * 0.35, "pure", 0.002, fall / 3)
        self.noise(at, 0.03, pitch * 3, loud * 0.3, 0.8, 0.002, 0.008, 0.01)

    def bell(self, at, pitch, loud, fall=0.4):
        """A small brass bell, struck with felt."""
        for times, part in ((1, 1), (2.76, 0.3), (5.4, 0.08)):
            if pitch * times < self.rate * 0.4:
                self.note(at, fall * 3.5 / times ** 0.5, pitch * times, loud * part, "pure", 0.006, fall / times ** 0.5)

    def drop(self, at, pitch, loud, seconds=0.09):
        """A bubble: its pitch runs up as it closes."""
        self.note(at, seconds, pitch, loud, "pure", 0.006, seconds / 2.5, seconds / 3, bend=9)

    def finish(self, level):
        """The loudest twentieth of a second gets this level in dB. One-shots begin and
        end in silence."""
        samples, count = self.samples, len(self.samples)
        if not self.loop:
            edge = self.rate // 200
            for index in range(edge):
                samples[index] *= index / edge
                samples[-1 - index] *= index / edge
        window = self.rate // 20
        loudest = max(
            sum(value * value for value in samples[start:start + window]) for start in range(0, count - window + 1, window // 2)
        )
        scale = 10 ** (level / 20) / math.sqrt(loudest / window)
        scale = exact(min(scale, HIGHEST_PEAK / max(map(abs, samples))))
        return array.array("h", (round(value * scale * 32767) for value in samples))


def wav(samples, rate):
    """16 bits, one channel."""
    whole = array.array("h", samples)
    if sys.byteorder == "big":
        whole.byteswap()
    data = whole.tobytes()
    chunks = b"fmt " + struct.pack("<IHHIIHH", 16, 1, 1, rate, rate * 2, 2, 16)
    chunks += b"data" + struct.pack("<I", len(data)) + data
    return b"RIFF" + struct.pack("<I", len(chunks) + 4) + b"WAVE" + chunks


# --- The packed form: QOA, the "Quite OK Audio" format (qoaformat.org), which Godot's
# import uses for every .wav. Twenty samples share eight bytes: how coarse the steps are,
# and one of eight steps for each sample, off a guess made from the four samples before.
# Whole numbers only, so it gives the same bytes on every machine. ---

QOA_FRAME, QOA_SLICE = 5120, 20
QOA_STEPS = (0.75, -0.75, 2.5, -2.5, 4.5, -4.5, 7, -7)
QOA_FACTORS = (1, 7, 21, 45, 84, 138, 211, 304, 421, 562, 731, 928, 1157, 1419, 1715, 2048)
# Which step is nearest to -8 ... 8 factors.
QOA_NEAREST = (7, 7, 7, 5, 5, 3, 3, 1, 0, 0, 2, 2, 4, 4, 6, 6, 6)
QOA_PARTS = [((1 << 16) + factor - 1) // factor for factor in QOA_FACTORS]
QOA_BACK = [[int(math.copysign(int(abs(factor * step) + 0.5), step)) for step in QOA_STEPS] for factor in QOA_FACTORS]


def qoa(samples, rate):
    """The bytes that Godot 4.7 makes of these samples."""
    # Its import goes through fractions of 32767 and cuts off what is behind the point.
    samples = [value - (value > 0) + (value < 0) for value in samples]
    result = [struct.pack(">4sI", b"qoaf", len(samples))]
    weights, last = (0, 0, -(1 << 13), 1 << 14), (0, 0, 0, 0)
    before = 0
    for start in range(0, len(samples), QOA_FRAME):
        frame = samples[start:start + QOA_FRAME]
        size = 24 + 8 * -(-len(frame) // QOA_SLICE)
        result.append(struct.pack(">IHH8h", 1 << 24 | rate, len(frame), size, *last, *weights))
        for at in range(0, len(frame), QOA_SLICE):
            part = frame[at:at + QOA_SLICE]
            least = None
            for turn in range(16):
                # What fitted the slice before is tried first, and is often the best.
                factor = (before + turn) % 16
                found = _qoa_slice(part, QOA_PARTS[factor], QOA_BACK[factor], weights, last, least)
                if found:
                    least, code, *state = found
                    best, best_code, best_state = factor, code, state
            before = best
            weights, last = best_state
            result.append((best << 60 | best_code << 3 * (QOA_SLICE - len(part))).to_bytes(8, "big"))
    return b"".join(result)


def _qoa_slice(part, share, back, weights, last, least):
    """How far off this factor is, its code, and what the next guess is made from. None
    as soon as it is no better than `least`."""
    w0, w1, w2, w3 = weights
    s0, s1, s2, s3 = last
    off = code = 0
    for sample in part:
        guess = (w0 * s0 + w1 * s1 + w2 * s2 + w3 * s3) >> 13
        rest = sample - guess
        steps = (rest * share + (1 << 15)) >> 16
        steps += (rest > 0) - (rest < 0) - (steps > 0) + (steps < 0)
        step = QOA_NEAREST[max(-8, min(8, steps)) + 8]
        heard = max(-32768, min(32767, guess + back[step]))
        too_heavy = max(0, ((w0 * w0 + w1 * w1 + w2 * w2 + w3 * w3) >> 18) - 0x8ff)
        off += (sample - heard) ** 2 + too_heavy ** 2
        if least is not None and off >= least:
            return None
        change = back[step] >> 4
        w0 += -change if s0 < 0 else change
        w1 += -change if s1 < 0 else change
        w2 += -change if s2 < 0 else change
        w3 += -change if s3 < 0 else change
        s0, s1, s2, s3 = s1, s2, s3, heard
        code = code << 3 | step
    return off, code, (w0, w1, w2, w3), (s0, s1, s2, s3)


def unpacked(data):
    """The rate and the samples that are heard from these bytes of qoa()."""
    count = struct.unpack_from(">4xI", data)[0]
    samples, at = [], 8
    while len(samples) < count:
        head, length, size, *state = struct.unpack_from(">IHH8h", data, at)
        last, weights = state[:4], state[4:]
        end = len(samples) + length
        for (bits,) in struct.iter_unpack(">Q", data[at + 24:at + size]):
            back = QOA_BACK[bits >> 60]
            for shift in range(57, -1, -3):
                step = back[bits >> shift & 7]
                guess = sum(weight * value for weight, value in zip(weights, last)) >> 13
                heard = max(-32768, min(32767, guess + step))
                weights = [weight + (-(step >> 4) if value < 0 else step >> 4) for weight, value in zip(weights, last)]
                last = [*last[1:], heard]
                samples.append(heard)
        del samples[end:]
        at += size
    return head & 0xffffff, array.array("h", samples)


def resource(samples, rate, loop):
    """A sound as a Godot resource, written as Godot itself would. Behind the end of a loop
    Godot 4.7 plays one sample more, and finds there what it unpacked before: a click. So
    the first sample stands there once more."""
    kept = [*samples, samples[0]] if loop else samples
    lines = [
        '[gd_resource type="AudioStreamWAV" format=4]', "", "[resource]",
        f'data = PackedByteArray("{base64.b64encode(qoa(kept, rate)).decode()}")', "format = 3",
    ]
    if loop:
        lines += ["loop_mode = 1", f"loop_end = {len(samples)}"]
    return "\n".join([*lines, f"mix_rate = {rate}", ""]).encode()


def read_resource(path):
    """The rate and the samples in a file of resource(), without the one behind a loop."""
    text = path.read_bytes()
    rate, samples = unpacked(base64.b64decode(re.search(rb'PackedByteArray\("([^"]*)"\)', text)[1]))
    end = re.search(rb"loop_end = (\d+)", text)
    return rate, samples[:int(end[1])] if end else samples


# --- The sounds. Each function fills a sheet; the table at the end names them. ---


# Calls. `low` is 1 for a first form and LOWER for the evolved one, which also takes
# more time and has a body: the same call an octave below.


def mossling(sheet, low=1.0, slow=1.0, body=0.0):
    """Two soft whistles, the second one asking, and a rustle."""
    for at, seconds, pitch, bend in ((0.0, 0.16, 523, 2), (0.2, 0.27, 587, 5)):
        sheet.note(at * slow, seconds * slow, pitch * low, 0.9, "flute", 0.03, None, 0.08, bend=bend, sway=0.2, sway_rate=9)
        if body:
            sheet.note(at * slow, seconds * slow, pitch * low / 2, body, "reed", 0.04, None, 0.1, bend=bend)
    sheet.noise(0.05, 0.4 * slow, 2100 * low, 0.16, 0.9, 0.1, None, 0.2)


def cindervole(sheet, low=1.0, slow=1.0, body=0.0):
    """Three quick scolding chirps that fall, with a crackle of embers."""
    for at, pitch in ((0.0, 880), (0.1, 784), (0.21, 659)):
        sheet.note(at * slow, 0.09 * slow, pitch * low, 0.8, "reed", 0.01, None, 0.04, bend_from=3, bend=-3)
        if body:
            sheet.note(at * slow, 0.12 * slow, pitch * low / 2, body, "brass", 0.015, None, 0.05, bend=-3)
    for index in range(7):
        sheet.noise(0.03 + index * 0.05 * slow, 0.02, 1500 * low, 0.2 + 0.1 * (index % 3), 2, 0.002, 0.006, 0.008)


def brackenewt(sheet, low=1.0, slow=1.0, body=0.0):
    """Three wet croaks, each with a bubble on top."""
    for index in range(3):
        at = index * 0.17 * slow
        sheet.note(at, 0.13 * slow, 247 * low, 0.8, "reed", 0.015, None, 0.05, bend_from=-3, bend=4, flutter=0.7, flutter_rate=46)
        sheet.drop(at + 0.05 * slow, 520 * low, 0.45, 0.1 * slow)
        if body:
            sheet.note(at, 0.15 * slow, 247 * low / 2, body, "brass", 0.02, None, 0.06, bend_from=-2, bend=2)


def gloamoth(sheet):
    """Wing beats around a thin falling voice."""
    sheet.noise(0, 0.75, 620, 0.8, 1.1, 0.12, None, 0.3, to=380, flutter=0.95, flutter_rate=19)
    sheet.note(0.12, 0.58, 494, 0.42, "flute", 0.15, None, 0.25, bend=-5, sway=0.35, sway_rate=6)


def ampust(sheet):
    """A dry rasp like a locust's, then a short bark."""
    sheet.note(0, 0.42, 311, 0.6, "reed", 0.06, None, 0.06, bend=1, flutter=0.95, flutter_rate=33)
    sheet.noise(0, 0.42, 1900, 0.4, 1.6, 0.06, None, 0.06, flutter=0.95, flutter_rate=33)
    sheet.note(0.47, 0.2, 370, 0.9, "brass", 0.02, 0.12, 0.08, bend_from=5, bend=-6)


def srmimilghel(sheet):
    """Ground that shifts, two stones, and a hum from below."""
    sheet.noise(0, 0.7, 150, 0.9, 0.9, 0.1, None, 0.3, to=95, flutter=0.5, flutter_rate=12)
    sheet.note(0.1, 0.65, 131, 0.75, "brass", 0.12, None, 0.25, bend=-2)
    sheet.knock(0.16, 330, 0.55, 0.035)
    sheet.knock(0.33, 262, 0.5, 0.04)


def antlermoth(sheet):
    """A far horn on two pitches, over slow wide wings."""
    sheet.note(0, 0.95, 110, 0.8, "brass", 0.18, None, 0.4, bend_from=-1)
    sheet.note(0.32, 0.95, 165, 0.7, "brass", 0.2, None, 0.5, sway=0.12, sway_rate=4)
    sheet.note(0.36, 0.85, 330, 0.16, "flute", 0.3, None, 0.4, sway=0.25)
    sheet.noise(0, 1.25, 300, 0.35, 0.8, 0.3, None, 0.5, flutter=0.9, flutter_rate=7)


def sparchin(sheet, low=1.0, slow=1.0, body=0.0):
    """Two snuffling grunts, and dry sparks that run over the quills."""
    for at, pitch in ((0.0, 415), (0.17, 466)):
        sheet.note(at * slow, 0.13 * slow, pitch * low, 0.8, "reed", 0.02, None, 0.05, bend_from=-2, bend=2, flutter=0.6, flutter_rate=38)
        if body:
            sheet.note(at * slow, 0.15 * slow, pitch * low / 2, body, "brass", 0.02, None, 0.06, bend=1)
    for index in range(9):
        sheet.noise((0.2 + index * 0.03 + 0.01 * (index % 3)) * slow, 0.014, 1900 * low, 0.18 + 0.09 * (index % 4), 2.2, 0.001, 0.004, 0.006)


def lambcap(sheet, low=1.0, slow=1.0, body=0.0):
    """A small bleat, and a puff of spores."""
    sheet.note(0, 0.4 * slow, 392 * low, 0.85, "reed", 0.03, None, 0.12, bend_from=1, bend=-2, flutter=0.55, flutter_rate=13)
    if body:
        sheet.note(0, 0.42 * slow, 392 * low / 2, body, "brass", 0.04, None, 0.14, bend=-2, flutter=0.4, flutter_rate=13)
    sheet.noise(0.3 * slow, 0.26 * slow, 900 * low, 0.3, 0.8, 0.03, None, 0.2, to=500 * low)


def galewit(sheet):
    """Two notes that say pee-wit, the second one tumbling upwards."""
    sheet.note(0, 0.26, 622, 0.7, "flute", 0.03, None, 0.05, bend_from=-1, bend=1)
    sheet.note(0.28, 0.3, 698, 0.9, "flute", 0.02, None, 0.1, bend=8, sway=0.3, sway_rate=12)
    sheet.noise(0.1, 0.5, 700, 0.22, 1.0, 0.1, None, 0.25, flutter=0.9, flutter_rate=15)


def frazel(sheet):
    """A thin chirr, and three needles of ice that ring against each other."""
    sheet.note(0, 0.2, 784, 0.7, "reed", 0.02, None, 0.05, bend_from=3, bend=-1, flutter=0.7, flutter_rate=26)
    for at, pitch in ((0.16, 1175), (0.21, 1397), (0.27, 1047)):
        sheet.note(at, 0.17, pitch, 0.35, "pure", 0.003, 0.05)


def drovewyrm(sheet):
    """A long breath out of a deep chest, and stones that settle."""
    sheet.note(0, 0.75, 98, 0.9, "brass", 0.16, None, 0.3, bend_from=-3, bend=-1, sway=0.25, sway_rate=4)
    sheet.note(0.08, 0.6, 196, 0.4, "reed", 0.2, None, 0.25, bend_from=-3, bend=-2)
    sheet.noise(0, 0.7, 420, 0.3, 0.9, 0.2, None, 0.3, to=240)
    for at, pitch in ((0.56, 330), (0.66, 262), (0.74, 392)):
        sheet.note(at, 0.09, pitch, 0.4, "wood", 0.003, None, 0.06)


def tarrier(sheet):
    """A whine that asks, and one short bark that has made up its mind."""
    sheet.note(0, 0.21, 587, 0.45, "flute", 0.04, None, 0.06, bend_from=-2, bend=2, sway=0.25, sway_rate=8)
    sheet.note(0.25, 0.14, 294, 1.0, "brass", 0.008, 0.06, 0.05, bend_from=5, bend=-5)
    sheet.noise(0.25, 0.12, 900, 0.5, 1.1, 0.004, 0.05, 0.05, to=500)


def hodmadross(sheet):
    """A long wet pull, a swallow, and a ring of glass."""
    sheet.note(0, 0.22, 175, 0.8, "reed", 0.05, None, 0.04, bend_from=-5, bend=3, flutter=0.5, flutter_rate=30)
    sheet.noise(0, 0.22, 500, 0.35, 1.2, 0.05, None, 0.04, to=1100)
    sheet.drop(0.22, 300, 0.7, 0.09)
    for at, pitch in ((0.25, 1047), (0.28, 1568)):
        sheet.note(at, 0.13, pitch, 0.3, "pure", 0.003, 0.05)


# Strikes, by what they are made of. The affinities name theirs in their own files.


def strike_water(sheet):
    sheet.noise(0, 0.32, 900, 0.9, 0.8, 0.004, 0.09, 0.1, to=350)
    for at, pitch in ((0.05, 420), (0.11, 560), (0.19, 480)):
        sheet.drop(at, pitch, 0.4)


def strike_ice(sheet):
    sheet.noise(0, 0.1, 2200, 0.5, 1.5, 0.002, 0.02, 0.04)
    for at, pitch in ((0, 1175), (0.05, 988), (0.12, 1319)):
        sheet.note(at, 0.22, pitch, 0.5, "pure", 0.003, 0.05)


def strike_fire(sheet):
    sheet.noise(0, 0.4, 260, 1.0, 0.7, 0.03, 0.14, 0.12, to=700)
    for at in (0.06, 0.1, 0.17, 0.21, 0.29):
        sheet.noise(at, 0.025, 1500, 0.45, 2, 0.002, 0.007, 0.01)


def strike_earth(sheet):
    sheet.note(0, 0.3, 92, 1.0, "wood", 0.004, 0.08, bend=-5)
    sheet.noise(0, 0.28, 240, 0.8, 0.8, 0.003, 0.06, 0.1)
    sheet.knock(0.09, 210, 0.3, 0.03)


def strike_air(sheet):
    sheet.noise(0, 0.38, 380, 1.0, 1.8, 0.12, None, 0.2, to=1250)


def strike_leaf(sheet):
    for at, pitch in ((0, 1500), (0.06, 1900), (0.12, 1350)):
        sheet.noise(at, 0.13, pitch, 0.8, 1.1, 0.008, 0.035, 0.05)
    sheet.knock(0.02, 392, 0.4, 0.025)


def strike_spore(sheet):
    sheet.noise(0, 0.36, 520, 1.0, 0.7, 0.02, 0.1, 0.15, to=260)
    sheet.note(0, 0.14, 175, 0.5, "pure", 0.008, 0.05, bend=-7)


def strike_spirit(sheet):
    sheet.note(0, 0.45, 440, 0.5, "flute", 0.06, 0.2, 0.15, bend=-3, sway=0.3, sway_rate=8)
    sheet.note(0, 0.45, 466, 0.4, "flute", 0.06, 0.2, 0.15, bend=-4)
    sheet.noise(0, 0.42, 700, 0.5, 2.5, 0.08, None, 0.2, to=420)


def strike_sting(sheet):
    sheet.note(0, 0.16, 233, 0.6, "reed", 0.02, None, 0.03, bend=5, flutter=0.8, flutter_rate=42)
    sheet.knock(0.15, 587, 0.7, 0.02)


def strike_spark(sheet):
    for index, at in enumerate((0, 0.022, 0.05, 0.064, 0.1, 0.15)):
        sheet.noise(at, 0.03, 1900 - 130 * index, 0.9 - 0.1 * index, 1.4, 0.0015, 0.008, 0.01)
    sheet.note(0, 0.22, 147, 0.4, "reed", 0.004, 0.07)


def strike_claw(sheet):
    for at in (0, 0.055, 0.11):
        sheet.noise(at, 0.09, 1100, 0.8, 1.2, 0.012, 0.03, 0.03, to=600)
    sheet.note(0.02, 0.24, 130, 0.7, "wood", 0.006, 0.07, bend=-4)


# The rest of a battle, and what follows it.


def heal(sheet):
    for index, name in enumerate(("G4", "B4", "D5")):
        sheet.note(index * 0.09, 0.42, tone(name), 0.55, "flute", 0.04, 0.2, 0.15)
    sheet.noise(0, 0.5, 1400, 0.12, 0.9, 0.15, None, 0.25)


def guard(sheet):
    sheet.knock(0, 196, 0.9, 0.06)
    sheet.note(0, 0.32, 147, 0.5, "brass", 0.01, 0.1)


def stat_up(sheet):
    for index, name in enumerate(("D4", "G4")):
        sheet.note(index * 0.09, 0.2, tone(name), 0.8, "reed", 0.015, 0.1, 0.06)


def stat_down(sheet):
    for index, name in enumerate(("F4", "C4")):
        sheet.note(index * 0.11, 0.23, tone(name), 0.8, "reed", 0.015, 0.1, 0.06, bend=-1)


def status(sheet):
    sheet.note(0, 0.36, 277, 0.6, "reed", 0.03, 0.2, 0.12, bend=-2, sway=0.8, sway_rate=11)
    sheet.note(0, 0.36, 294, 0.4, "reed", 0.03, 0.2, 0.12, bend=-2)


def switch(sheet):
    sheet.noise(0, 0.24, 900, 0.8, 1.0, 0.07, None, 0.12, to=420)
    sheet.knock(0.2, 247, 0.5, 0.03)


def spent(sheet):
    for index, name in enumerate(("A3", "F3", "D3")):
        sheet.note(index * 0.17, 0.42, tone(name), 0.7, "reed", 0.04, 0.22, 0.15, bend=-1)


def friend(sheet):
    for index, name in enumerate(("G4", "B4", "D5", "G5")):
        sheet.note(index * 0.12, 0.5 if index == 3 else 0.2, tone(name), 0.6, "flute", 0.02, 0.25, 0.1)
        sheet.note(index * 0.12, 0.3, tone(name) / 2, 0.4, "wood", 0.004, 0.08)
    sheet.bell(0.36, tone("G5"), 0.2, 0.2)


def experience(sheet):
    """As long as the bars take to fill."""
    for index in range(10):
        sheet.note(index * 0.11, 0.16, tone("G4") * 2 ** (index / 12), 0.35 + 0.03 * index, "wood", 0.004, 0.04)


def level(sheet):
    for index, name in enumerate(("D4", "G4", "B4")):
        sheet.note(index * 0.1, 0.55 if index == 2 else 0.16, tone(name), 0.6, "brass", 0.02, 0.3, 0.12)
    sheet.bell(0.2, tone("D5"), 0.3, 0.2)


def evolve(sheet):
    for index, name in enumerate(("G3", "D4", "G4", "B4", "D5")):
        sheet.note(index * 0.17, 1.35 - index * 0.17, tone(name), 0.4, "brass" if index < 2 else "flute", 0.12, None, 0.5)
    sheet.noise(0, 1.3, 500, 0.2, 1.0, 0.7, None, 0.5, to=1500)
    sheet.bell(0.85, tone("G5"), 0.25, 0.2)


# The world and the menus.


def step_earth(sheet):
    sheet.noise(0, 0.09, 330, 1.0, 0.7, 0.006, 0.02, 0.03)
    sheet.noise(0.012, 0.06, 1300, 0.25, 0.9, 0.006, 0.015, 0.02)


def step_wood(sheet):
    sheet.knock(0, 165, 1.0, 0.022)
    sheet.noise(0, 0.05, 700, 0.3, 0.9, 0.003, 0.012, 0.02)


def door(sheet):
    sheet.knock(0, 440, 0.4, 0.02)
    sheet.note(0.04, 0.22, 185, 0.35, "reed", 0.05, None, 0.08, bend=4, flutter=0.8, flutter_rate=27)
    sheet.knock(0.29, 123, 1.0, 0.05)


def leaves(sheet):
    """Somebody goes through a bush."""
    for at, pitch in ((0, 900), (0.13, 1500), (0.24, 1100), (0.4, 700)):
        sheet.noise(at, 0.24, pitch, 0.6, 0.9, 0.05, None, 0.12, to=pitch * 0.7, flutter=0.5, flutter_rate=23)
    sheet.knock(0.18, 262, 0.2, 0.02)


def sniff(sheet):
    """A small nose close to the ground: short, short, long."""
    for at, seconds, loud in ((0, 0.08, 0.6), (0.14, 0.08, 0.7), (0.3, 0.2, 1.0)):
        sheet.noise(at, seconds, 750, loud, 1.3, seconds * 0.6, None, seconds * 0.3, to=1450)


def satchel(sheet):
    sheet.noise(0, 0.16, 650, 0.7, 0.9, 0.05, None, 0.06, to=1000)
    sheet.note(0.15, 0.09, 988, 0.3, "pure", 0.003, 0.02)
    sheet.knock(0.15, 330, 0.4, 0.02)


def clinic(sheet):
    sheet.noise(0, 0.7, 800, 0.2, 0.8, 0.2, None, 0.3)
    for index, name in enumerate(("D4", "G4", "B4", "D5")):
        sheet.note(0.1 + index * 0.16, 0.7, tone(name), 0.45, "flute", 0.05, 0.35, 0.2)
        sheet.bell(0.1 + index * 0.16, tone(name), 0.22, 0.16)


def evening(sheet):
    """The last bird of the day, three notes that sink, over a soft harmonium."""
    for at, name, seconds, bend in ((0.1, "D5", 0.34, 0), (0.46, "B4", 0.34, 0), (0.84, "G4", 0.8, -1)):
        sheet.note(at, seconds, tone(name), 0.42, "flute", 0.06, None, 0.14, bend=bend, sway=0.12, sway_rate=5)
    for name, loud in (("G2", 0.34), ("D3", 0.26), ("B3", 0.12)):
        sheet.note(0.2, 1.75, tone(name), loud, "reed", 0.5, None, 0.8)
    sheet.noise(0, 1.9, 420, 0.16, 0.7, 0.6, None, 0.8, to=260)


def morning(sheet):
    """The first bird, two short notes and one that rises, and leaves that stir."""
    for at, name, seconds, bend in ((0.15, "D5", 0.13, 1), (0.34, "D5", 0.13, 1), (0.56, "G5", 0.4, 2)):
        sheet.note(at, seconds, tone(name), 0.36, "flute", 0.03, None, 0.09, bend=bend, sway=0.15, sway_rate=8)
    for at, name in ((0.3, "G3"), (0.6, "D4"), (0.9, "G4")):
        sheet.note(at, 1.9 - at, tone(name), 0.2, "flute", 0.25, None, 0.6)
    sheet.noise(0, 1.9, 700, 0.18, 0.7, 0.7, None, 0.8, to=1200)


def snag(sheet):
    sheet.noise(0, 0.3, 280, 0.9, 0.9, 0.08, None, 0.12, to=520, flutter=0.6, flutter_rate=17)
    sheet.knock(0.26, 175, 0.7, 0.05)
    for at, pitch in ((0.33, 330), (0.41, 440), (0.52, 392), (0.6, 523)):
        sheet.drop(at, pitch, 0.5)


def pool_free(sheet):
    sheet.noise(0, 1.4, 420, 0.7, 0.7, 0.5, None, 0.6, to=850, flutter=0.35, flutter_rate=6)
    for index in range(9):
        sheet.drop(0.15 + index * 0.115, 300 + 45 * (index * 4 % 9), 0.4)
    for index, name in enumerate(("G4", "D5")):
        sheet.note(0.55 + index * 0.2, 0.6, tone(name), 0.35, "flute", 0.1, 0.4, 0.25)


def landmark(sheet):
    """A place that nobody has shown you: a breath of wind, and three notes on a reed."""
    sheet.noise(0, 1.1, 420, 0.3, 0.8, 0.35, None, 0.45, flutter=0.4, flutter_rate=5)
    for index, name in enumerate(("G4", "D5", "B4")):
        sheet.note(0.12 + index * 0.24, 0.6, tone(name), 0.4, "flute", 0.09, 0.35, 0.25, sway=0.12)
    sheet.bell(0.6, tone("B4"), 0.14, 0.2)


def herd(sheet):
    """Many hooves on soft ground, one low call, and a glint of the amber."""
    for index in range(9):
        at = 0.02 + index * 0.17 + 0.03 * (index % 3)
        sheet.knock(at, 82 + 9 * (index * 2 % 5), 0.42 + 0.12 * (index % 2), 0.045)
        sheet.noise(at, 0.07, 300, 0.22, 0.8, 0.008, 0.02, 0.03)
    sheet.note(0.35, 1.05, tone("D3"), 0.42, "reed", 0.2, None, 0.4, bend_from=-2, bend=3, sway=0.15, sway_rate=4)
    sheet.note(0.4, 0.95, tone("A3"), 0.16, "flute", 0.25, None, 0.4, bend_from=-2, bend=3)
    sheet.bell(1.0, tone("A4"), 0.12, 0.2)


def glow(sheet):
    for index, name in enumerate(("D4", "A4", "D5", "F#5")):
        sheet.note(index * 0.22, 1.5 - index * 0.22, tone(name), 0.4, "flute", 0.2, None, 0.6, sway=0.1)
        sheet.bell(index * 0.22, tone(name), 0.12, 0.2)
    sheet.noise(0, 1.3, 520, 0.18, 1.2, 0.4, None, 0.5, flutter=0.9, flutter_rate=9)


def _lever(sheet):
    sheet.note(0, 0.3, 139, 0.6, "reed", 0.06, None, 0.08, bend=5, flutter=0.85, flutter_rate=21)
    sheet.knock(0.32, 98, 1.0, 0.07)


def water_town(sheet):
    """The lever, a rush in a wooden channel, and the first turns of the wheel."""
    _lever(sheet)
    sheet.noise(0.4, 1.7, 500, 0.7, 0.8, 0.5, None, 0.7, to=900)
    for index in range(4):
        sheet.knock(1.0 + index * 0.27, 147, 0.45, 0.05)


def water_pool(sheet):
    """The lever, and water that finds its way down over stones."""
    _lever(sheet)
    sheet.noise(0.4, 1.7, 900, 0.6, 0.8, 0.4, None, 0.8, to=380)
    for index in range(10):
        sheet.drop(0.7 + index * 0.13, 620 - 34 * index + 60 * (index % 2), 0.4, 0.11)


# What the newer pieces of the world tell somebody who does not look. Pairs belong
# together: what comes rises, and what goes takes the same notes down again.


def dog_bark(sheet):
    """One short bark from the chest: here I am."""
    sheet.note(0, 0.2, 220, 1.0, "brass", 0.008, 0.07, 0.06, bend_from=6, bend=-7)
    sheet.noise(0, 0.16, 780, 0.5, 1.1, 0.004, 0.055, 0.06, to=380)


def dog_sniff(sheet):
    """A blunt nose under a board: four quick pulls, and it blows the dust out again."""
    for at, loud in ((0, 0.6), (0.09, 0.75), (0.18, 0.7), (0.27, 0.9)):
        sheet.noise(at, 0.06, 520, loud, 1.2, 0.03, None, 0.02, to=900)
    sheet.noise(0.38, 0.17, 760, 0.8, 0.9, 0.02, 0.07, 0.08, to=330)


def dog_sigh(sheet):
    """It lets itself down on the coat, and all its breath goes out."""
    sheet.noise(0, 0.12, 210, 0.7, 0.8, 0.01, 0.04, 0.05)
    sheet.noise(0.14, 0.85, 780, 0.55, 0.9, 0.16, None, 0.55, to=300)
    sheet.note(0.18, 0.6, 196, 0.3, "reed", 0.12, None, 0.35, bend=-5)


def spirit_comes(sheet):
    """A breath without a mouth, and two notes that open, one out of the other."""
    sheet.noise(0, 1.2, 240, 0.35, 2.5, 0.55, None, 0.5, to=480)
    sheet.note(0, 0.9, tone("A3"), 0.45, "pure", 0.35, None, 0.45, sway=0.2, sway_rate=4)
    sheet.note(0.4, 0.85, tone("E4"), 0.45, "pure", 0.35, None, 0.45, sway=0.2, sway_rate=4)


def spirit_goes(sheet):
    """The same two notes the other way round, and the breath sinks."""
    sheet.noise(0, 1.1, 480, 0.35, 2.5, 0.25, None, 0.65, to=200)
    sheet.note(0, 0.6, tone("E4"), 0.45, "pure", 0.15, None, 0.4, sway=0.2, sway_rate=4)
    sheet.note(0.32, 0.8, tone("A3"), 0.4, "pure", 0.2, None, 0.55, bend=-1, sway=0.2, sway_rate=4)


def moss_bears(sheet):
    """Three cushions come up out of the water, one after the other, and the last holds."""
    for at, pitch in ((0, 147), (0.2, 220), (0.4, 370)):
        sheet.noise(at, 0.22, pitch, 0.4, 1.4, 0.06, None, 0.1, to=pitch * 2)
        sheet.drop(at + 0.08, pitch, 0.5, 0.11)
    sheet.note(0.56, 0.32, 440, 0.5, "wood", 0.015, 0.12, 0.1)


def moss_sinks(sheet):
    """The moss lets go: a long wet pull downwards, and bubbles, each lower than the last."""
    sheet.noise(0, 0.8, 400, 0.5, 1.6, 0.06, 0.4, 0.3, to=110)
    for at, pitch in ((0.16, 330), (0.36, 262), (0.58, 196)):
        sheet.note(at, 0.13, pitch, 0.5, "pure", 0.008, 0.06, 0.05, bend=-6)


def push_moves(sheet):
    """Something heavy rolls over on gravel, and settles."""
    sheet.noise(0, 0.85, 140, 0.9, 0.8, 0.12, None, 0.25, to=95, flutter=0.55, flutter_rate=8)
    sheet.noise(0.05, 0.75, 760, 0.18, 0.9, 0.1, None, 0.3, flutter=0.8, flutter_rate=17)
    sheet.note(0.78, 0.25, 87, 0.9, "wood", 0.006, 0.07, 0.08, bend=-3)


def push_holds(sheet):
    """A shoulder against stone: one dull bump, a boot that slips, and nothing else."""
    sheet.note(0, 0.14, 117, 1.0, "wood", 0.005, 0.03, 0.05)
    sheet.noise(0.1, 0.17, 430, 0.35, 1.0, 0.04, None, 0.09, to=290)


def tree_falls(sheet):
    """Old wood creaks, gives way, and lies. Its last leaves come down after it."""
    sheet.note(0, 0.66, 98, 0.5, "reed", 0.15, None, 0.08, bend=5, flutter=0.85, flutter_rate=19)
    sheet.noise(0.4, 0.36, 330, 0.5, 0.9, 0.22, None, 0.06, to=800)
    sheet.note(0.72, 0.4, 73, 1.0, "wood", 0.006, 0.12, 0.12, bend=-4)
    sheet.noise(0.72, 0.4, 230, 0.8, 0.8, 0.004, 0.1, 0.12)
    for at, pitch in ((0.9, 1300), (1.03, 1000), (1.2, 1200)):
        sheet.noise(at, 0.22, pitch, 0.2, 1.0, 0.05, None, 0.12, to=pitch * 0.7)


def log_breaks(sheet):
    """No roll and no crack: something soft comes apart, and crumbs fall."""
    sheet.noise(0, 0.38, 360, 0.8, 0.7, 0.04, 0.14, 0.15, to=200)
    for at, pitch in ((0.03, 185), (0.14, 156)):
        sheet.note(at, 0.13, pitch, 0.45, "wood", 0.01, 0.035, 0.05, bend=-3)
    for index in range(7):
        sheet.noise(0.22 + index * 0.055 + 0.015 * (index % 2), 0.035, 900 - 70 * index, 0.32 - 0.03 * index, 1.4, 0.003, 0.01, 0.012)


def stone_laid(sheet):
    """A small flat stone goes down into the grass, and one low note stays with it."""
    sheet.noise(0, 0.2, 1100, 0.3, 0.9, 0.07, None, 0.1, to=700)
    sheet.knock(0.18, 233, 0.7, 0.035)
    sheet.note(0.24, 0.75, tone("E3"), 0.5, "flute", 0.08, 0.35, 0.35)


def crown_down(sheet):
    """A great crown of wood is lowered: one slow creak that sinks, and leaves that hang still."""
    sheet.note(0, 0.6, 175, 0.55, "reed", 0.12, None, 0.25, bend=-6, flutter=0.6, flutter_rate=15)
    sheet.noise(0, 0.7, 900, 0.3, 0.8, 0.1, None, 0.4, to=420)


def crown_up(sheet):
    """And lifted again: the creak climbs, and the leaves shake out."""
    sheet.note(0, 0.5, 124, 0.55, "reed", 0.1, None, 0.18, bend=8, flutter=0.6, flutter_rate=15)
    sheet.noise(0.08, 0.6, 480, 0.35, 0.8, 0.25, None, 0.25, to=1150)


def old_asks(sheet):
    """Somebody very old asks: two low notes, and the second one stays open."""
    sheet.note(0, 0.6, tone("D3"), 0.7, "brass", 0.14, None, 0.25)
    sheet.note(0.45, 0.8, tone("A3"), 0.6, "brass", 0.16, None, 0.4, bend=2)
    sheet.noise(0, 1.2, 330, 0.18, 0.8, 0.4, None, 0.5)


def old_answers(sheet):
    """It has understood: the two notes come home, with one still lower under them."""
    sheet.note(0, 0.5, tone("A3"), 0.55, "brass", 0.12, None, 0.25)
    sheet.note(0.36, 0.95, tone("D3"), 0.7, "brass", 0.14, None, 0.5)
    sheet.note(0.42, 0.9, tone("G2"), 0.35, "brass", 0.2, None, 0.5)
    sheet.bell(0.4, tone("D4"), 0.12, 0.2)


def row_comes(sheet):
    """Behind you: feet of different sizes on soft ground, one after the other, in no hurry."""
    for at, pitch, loud in ((0, 131, 0.45), (0.24, 165, 0.35), (0.46, 104, 0.6), (0.78, 82, 0.8), (1.16, 73, 1.0)):
        sheet.note(at, 0.2, pitch, loud, "wood", 0.012, 0.05, 0.08, bend=-2)
        sheet.noise(at, 0.13, pitch * 3, loud * 0.4, 0.8, 0.015, 0.04, 0.05)
    sheet.noise(1.2, 0.35, 260, 0.35, 0.9, 0.12, None, 0.2, to=170)


def glide_carries(sheet):
    """Two ears open with a clap, and the wind takes them and does not let go."""
    sheet.noise(0, 0.09, 420, 0.8, 0.9, 0.006, 0.03, 0.03)
    sheet.noise(0.06, 0.62, 420, 0.7, 1.7, 0.2, None, 0.32, to=1050)
    sheet.note(0.1, 0.5, tone("D4"), 0.16, "flute", 0.15, None, 0.3, bend=5)


def glide_drops(sheet):
    """The same clap, but the wind is gone: two quick beats, and down."""
    for at, loud in ((0, 0.8), (0.11, 0.6), (0.21, 0.5)):
        sheet.noise(at, 0.08, 420, loud, 0.9, 0.006, 0.03, 0.03)
    sheet.noise(0.24, 0.32, 520, 0.6, 1.8, 0.05, None, 0.16, to=140)


def line_holds(sheet):
    """A line goes tight under a boot: it creaks, and hums one low note."""
    sheet.note(0, 0.26, 247, 0.4, "reed", 0.04, None, 0.08, bend=3, flutter=0.85, flutter_rate=31)
    sheet.note(0.2, 0.42, 110, 0.8, "wood", 0.006, 0.15, 0.14, sway=0.3, sway_rate=9)


def choose(sheet):
    sheet.knock(0, 494, 1.0, 0.014)


def confirm(sheet):
    sheet.knock(0, 392, 0.8, 0.02)
    sheet.knock(0.055, 587, 0.7, 0.025)


def talk(sheet):
    """Two muffled syllables behind a closed door."""
    sheet.note(0, 0.07, 208, 0.8, "reed", 0.015, None, 0.03, bend=2)
    sheet.note(0.08, 0.08, 185, 0.7, "reed", 0.015, None, 0.04, bend=-2)


# Places: loops of ten seconds.


def _creak(sheet, at, pitch, loud):
    sheet.note(at, 0.5, pitch, loud, "reed", 0.12, None, 0.2, bend=2, flutter=0.8, flutter_rate=23)


def town(sheet):
    """Dry wind, somebody mends a roof far away, a sign creaks."""
    sheet.bed(260, 0.6, 0.6, 0.5, (1, 2), 0.2)
    sheet.bed(900, 0.12, 0.7, 0.8, (2, 3))
    for at in (1.3, 1.75, 2.2, 6.1, 6.55):
        sheet.knock(at, 330, 0.14, 0.03)
    _creak(sheet, 4.2, 196, 0.07)
    _creak(sheet, 8.6, 175, 0.06)


def town_water(sheet):
    """The brook runs to the mill, and the wheel turns."""
    sheet.bed(240, 0.35, 0.6, 0.4, (1, 2))
    sheet.bed(620, 0.45, 0.8, 0.3, (3, 7), 0.15)
    for index in range(8):
        sheet.knock(index * 1.25, 131 if index % 2 else 147, 0.24, 0.06)
        sheet.noise(index * 1.25 + 0.3, 0.6, 750, 0.2, 0.9, 0.2, None, 0.3, to=480)
        sheet.drop(index * 1.25 + 0.9, 380 + 40 * (index % 3), 0.12)
    _creak(sheet, 3.4, 147, 0.06)


def town_still(sheet):
    """More wind than before, a loose shutter, and no hammer."""
    sheet.bed(210, 0.6, 0.8, 0.7, (1, 2), 0.3)
    sheet.bed(480, 0.22, 4.0, 0.95, (1, 3), 0.25)
    for at in (2.6, 2.95, 7.7):
        sheet.knock(at, 185, 0.16, 0.05)
    _creak(sheet, 5.3, 156, 0.08)


def fernwood(sheet):
    """Leaves in the wind, and birds a long way off."""
    sheet.bed(330, 0.35, 0.6, 0.5, (1, 2), 0.2)
    sheet.bed(1700, 0.3, 0.7, 0.85, (2, 3), 0.15)
    for at, pitch, bend in ((1.1, 1175, -3), (1.4, 1319, -4), (4.7, 988, 3), (5.0, 988, 3), (5.3, 988, 5), (8.2, 1175, -5)):
        sheet.note(at, 0.2, pitch, 0.09, "flute", 0.05, None, 0.1, bend=bend, sway=0.3, sway_rate=11)
    sheet.knock(6.9, 392, 0.06, 0.03)


def farmland(sheet):
    """Wind over open ground, dry stalks, and a lark very high up."""
    sheet.bed(290, 0.55, 0.6, 0.6, (1, 2), 0.25)
    sheet.bed(1900, 0.14, 0.8, 0.9, (2, 3), 0.15)
    for start in (1.6, 6.4):
        for index in range(9):
            sheet.note(start + index * 0.13, 0.1, 1175 + 131 * (index * 2 % 3), 0.05, "flute", 0.03, None, 0.05, bend=3 - index % 2 * 5)
    _creak(sheet, 4.6, 165, 0.05)


def hollow(sheet):
    """Deep still air, drops that fall far down, old wood that moves."""
    sheet.bed(105, 0.6, 1.2, 0.5, (1, 2), 0.15)
    sheet.bed(300, 0.14, 2.5, 0.8, (1, 3), 0.2)
    for at, pitch in ((0.9, 440), (3.8, 370), (6.3, 494), (8.8, 392)):
        for echo in range(4):
            sheet.drop(at + echo * 0.28, pitch, 0.17 * 0.45 ** echo, 0.12)
    sheet.note(4.9, 1.4, 82, 0.2, "reed", 0.5, None, 0.6, bend=-3, flutter=0.5, flutter_rate=13)


def clinic_room(sheet):
    """A clock, the stove, a kettle that does not boil yet."""
    sheet.bed(170, 0.3, 0.7, 0.3, (1, 2))
    sheet.bed(1300, 0.07, 0.8, 0.5, (1, 3))
    for second in range(PLACE_SECONDS):
        sheet.knock(second + 0.2, 523 if second % 2 else 440, 0.09, 0.012)
    for _ in range(14):
        sheet.noise(sheet.random.random() * PLACE_SECONDS, 0.03, 1100, 0.05 + 0.12 * sheet.random.random(), 1.5, 0.002, 0.007, 0.01)


def pool_low(sheet):
    """Little water left: leaves, a slow drip, mud."""
    sheet.bed(330, 0.35, 0.6, 0.5, (1, 2))
    sheet.bed(1500, 0.16, 0.7, 0.8, (2, 3))
    for at, pitch in ((0.7, 330), (3.1, 294), (5.8, 349), (8.4, 311)):
        sheet.drop(at, pitch, 0.24, 0.13)
    sheet.note(6.9, 0.25, 147, 0.14, "pure", 0.02, 0.1, bend=-6)


def pool_full(sheet):
    """Water laps at the bank, bubbles rise, somebody croaks among the reeds."""
    sheet.bed(480, 0.45, 0.8, 0.75, (5, 6), 0.15)
    sheet.bed(1300, 0.12, 0.8, 0.7, (4, 7))
    for index in range(16):
        sheet.drop(index * 0.625 + 0.2 * (index % 3), 340 + 60 * (index * 5 % 7), 0.17, 0.11)
    for at in (2.3, 2.5, 7.1, 7.3, 7.5):
        sheet.note(at, 0.13, 220, 0.1, "reed", 0.02, None, 0.05, bend_from=-3, bend=3, flutter=0.7, flutter_rate=40)


def pool_dry(sheet):
    """Dry reeds rub against each other, and the mud cracks."""
    sheet.bed(290, 0.35, 0.6, 0.6, (1, 2), 0.2)
    sheet.bed(2300, 0.32, 0.9, 0.95, (3, 4), 0.1)
    for at in (1.9, 2.0, 5.6, 9.1):
        sheet.knock(at, 700, 0.08, 0.012)


# The rain and the night. They are heard over a place or instead of it, so nothing in
# them tells where the player is, apart from town and forest.


def _patter(sheet, count, pitches, loud):
    """Drops on leaves, wood and earth, all through the loop."""
    chance = sheet.random.random
    for _ in range(count):
        at, pitch = chance() * PLACE_SECONDS, pitches[0] + (pitches[1] - pitches[0]) * chance()
        sheet.noise(at, 0.03, pitch, loud * (0.3 + 0.7 * chance()), 1.6, 0.002, 0.007, 0.01)


def _crickets(sheet, times, pitch, loud):
    """A few soft strokes on a comb of wood, never as high as a real cricket."""
    for at in times:
        sheet.note(at, 0.62, pitch, loud, "flute", 0.14, None, 0.2, flutter=0.95, flutter_rate=17)


def rain_light(sheet):
    """Single drops on leaves, and a thin hush behind them."""
    sheet.bed(1050, 0.3, 0.6, 0.4, (2, 3), 0.1)
    _patter(sheet, 150, (700, 1700), 0.3)
    for index in range(7):
        sheet.drop(0.6 + index * 1.37, 420 + 70 * (index * 3 % 5), 0.1)


def rain_strong(sheet):
    """An even rush on the roofs and the ground, with water that runs off."""
    sheet.bed(620, 0.6, 0.6, 0.25, (1, 3), 0.1)
    sheet.bed(1500, 0.24, 0.6, 0.35, (2, 5), 0.1)
    _patter(sheet, 260, (450, 1300), 0.22)
    for index in range(12):
        sheet.drop(0.3 + index * 0.81, 300 + 45 * (index * 5 % 7), 0.12, 0.11)


def drops(sheet):
    """After the rain: the leaves let go of it, one drop here and one there."""
    sheet.bed(520, 0.09, 0.6, 0.5, (1, 2))
    for at, pitch, loud in (
        (0.5, 494, 0.3), (0.72, 440, 0.16), (1.9, 587, 0.26), (3.1, 392, 0.32), (3.26, 523, 0.15), (4.6, 659, 0.22),
        (5.7, 440, 0.3), (6.1, 554, 0.17), (7.3, 494, 0.27), (8.2, 370, 0.32), (8.45, 587, 0.15), (9.2, 523, 0.2),
    ):
        sheet.drop(at, pitch, loud, 0.1)
        sheet.noise(at, 0.03, 900, loud * 0.4, 1.2, 0.002, 0.007, 0.01)


def night_town(sheet):
    """The wind has gone down. Crickets by the wall, a sign, a gate somewhere."""
    sheet.bed(170, 0.4, 0.6, 0.45, (1, 2), 0.15)
    sheet.bed(600, 0.07, 0.7, 0.7, (2, 3))
    _crickets(sheet, (0.8, 1.7, 2.6, 5.4, 6.3, 8.4), 1175, 0.07)
    _creak(sheet, 4.0, 165, 0.05)
    sheet.knock(7.6, 175, 0.08, 0.05)


def night_fernwood(sheet):
    """Hardly a leaf moves. Crickets near and far, and an owl that asks once."""
    sheet.bed(250, 0.32, 0.6, 0.5, (1, 2), 0.2)
    sheet.bed(1200, 0.08, 0.7, 0.85, (2, 3), 0.1)
    _crickets(sheet, (0.6, 1.5, 2.4, 7.2, 8.1), 1109, 0.08)
    _crickets(sheet, (1.1, 3.3, 6.6, 8.6), 1319, 0.04)
    for at, seconds, bend in ((4.3, 0.42, -1), (5.0, 0.16, 0), (5.24, 0.6, -2)):
        sheet.note(at, seconds, 349, 0.15, "flute", 0.08, None, 0.14, bend=bend, sway=0.2, sway_rate=7)


# Music: a harmonium, plucked wood and a flute.


def _melody(sheet, beat, notes, accompany):
    """`notes` is lines of name and beats, one line for a bar."""
    at = 0.0
    for bar in notes:
        for part in bar.split():
            name, beats = part.split(":")
            seconds = float(beats) * beat
            sheet.note(at, seconds * 1.08, tone(name), 0.5, "flute", 0.05, seconds * 2, 0.12, sway=0.08)
            sheet.note(at, seconds, tone(name) / 2, 0.12, "reed", 0.08, None, 0.12)
            at += seconds
    accompany()


def start(sheet):
    beat = 0.6
    chords = ("G2 B3 D4", "E3 B3 E4", "C3 C4 E4", "G2 B3 D4", "A2 C4 E4", "E3 B3 E4", "D3 A3 C4", "G2 B3 D4")

    def accompany():
        for bar, chord in enumerate(chords):
            low, *high = chord.split()
            at = bar * 3 * beat
            sheet.note(at, 1.2, tone(low) * 2, 0.35, "wood", 0.005, 0.35)
            for step in (1, 2) if bar < 7 else (1,):
                for name in high:
                    sheet.note(at + step * beat, 0.6, tone(name), 0.16, "wood", 0.005, 0.18)
            for name in high:
                sheet.note(at, 3.1 * beat, tone(name), 0.06, "reed", 0.25, None, 0.35)
        sheet.bell(7 * 3 * beat, tone("G5"), 0.08, 0.5)

    _melody(sheet, beat, (
        "G4:2 A4:1", "B4:2 D5:1", "E5:2 D5:1", "B4:3", "C5:2 B4:1", "A4:2 G4:1", "A4:1 B4:1 F#4:1", "G4:4",
    ), accompany)


def ending(sheet):
    beat = 0.72
    chords = ("E3 B3 G4", "G2 B3 D4", "A2 C4 E4", "E3 B3 G4", "C3 C4 G4", "D3 A3 F#4", "G2 B3 D4")

    def accompany():
        for bar, chord in enumerate(chords):
            low, *high = chord.split()
            at = bar * 4 * beat
            sheet.note(at, 1.8, tone(low) * 2, 0.35, "wood", 0.005, 0.5)
            for index, name in enumerate((high[0], high[1], high[0])):
                sheet.note(at + (index + 1) * beat, 0.8, tone(name), 0.2, "wood", 0.005, 0.25)
            for name in [low] + high:
                sheet.note(at, 4.1 * beat, tone(name), 0.08, "reed", 0.35, None, 0.45)
        sheet.bell(6 * 4 * beat, tone("G5"), 0.1, 0.5)
        sheet.bell(6 * 4 * beat + beat, tone("D5"), 0.08, 0.5)

    _melody(sheet, beat, (
        "G4:2 A4:1 B4:1", "D5:3 B4:1", "C5:2 B4:1 A4:1", "B4:4", "E5:2 D5:1 B4:1", "A4:2 G4:1 A4:1", "G4:5",
    ), accompany)


def evolved(call, body=0.6):
    return lambda sheet: call(sheet, LOWER, 1.35, body)


# Name: how to make it, seconds, and the level of its loudest moment in dB.
SOUNDS = {
    "calls/ampust": (ampust, 0.72, -20),
    "calls/antlermoth": (antlermoth, 1.35, -18),
    "calls/brackenewt": (brackenewt, 0.52, -20),
    "calls/cindervole": (cindervole, 0.42, -21),
    "calls/frazel": (frazel, 0.44, -21),
    "calls/drovewyrm": (drovewyrm, 0.9, -19),
    "calls/galewit": (galewit, 0.65, -21),
    "calls/gloamoth": (gloamoth, 0.8, -21),
    "calls/hodmadross": (hodmadross, 0.4, -20),
    "calls/kilnvole": (evolved(cindervole), 0.56, -19),
    "calls/lambcap": (lambcap, 0.6, -21),
    "calls/levinback": (evolved(sparchin), 0.74, -19),
    "calls/mirewarden": (evolved(brackenewt), 0.7, -19),
    "calls/mossbarrow": (evolved(mossling), 0.68, -19),
    "calls/mossling": (mossling, 0.5, -21),
    "calls/ringram": (evolved(lambcap), 0.8, -19),
    "calls/sparchin": (sparchin, 0.55, -21),
    "calls/tarrier": (tarrier, 0.4, -20),
    "calls/srmimilghel": (srmimilghel, 0.8, -19),
    "strikes/air": (strike_air, 0.4, -20),
    "strikes/claw": (strike_claw, 0.3, -19),
    "strikes/earth": (strike_earth, 0.32, -18),
    "strikes/fire": (strike_fire, 0.42, -19),
    "strikes/ice": (strike_ice, 0.36, -22),
    "strikes/leaf": (strike_leaf, 0.28, -20),
    "strikes/spark": (strike_spark, 0.24, -20),
    "strikes/spirit": (strike_spirit, 0.46, -20),
    "strikes/spore": (strike_spore, 0.38, -20),
    "strikes/sting": (strike_sting, 0.28, -20),
    "strikes/water": (strike_water, 0.34, -20),
    "battle/evolve": (evolve, 1.7, -20),
    "battle/exp": (experience, 1.2, -29),
    "battle/friend": (friend, 1.0, -20),
    "battle/guard": (guard, 0.36, -20),
    "battle/heal": (heal, 0.65, -22),
    "battle/level": (level, 0.95, -20),
    "battle/spent": (spent, 0.8, -21),
    "battle/stat_down": (stat_down, 0.36, -23),
    "battle/stat_up": (stat_up, 0.32, -23),
    "battle/status": (status, 0.38, -23),
    "battle/switch": (switch, 0.36, -23),
    "world/clinic": (clinic, 1.4, -21),
    "world/crown_down": (crown_down, 0.75, -26),
    "world/crown_up": (crown_up, 0.72, -26),
    "world/dog_bark": (dog_bark, 0.24, -22),
    "world/dog_sigh": (dog_sigh, 1.05, -27),
    "world/dog_sniff": (dog_sniff, 0.58, -27),
    "world/door": (door, 0.55, -22),
    "world/evening": (evening, 2.0, -25),
    "world/glide_carries": (glide_carries, 0.72, -23),
    "world/glide_drops": (glide_drops, 0.58, -23),
    "world/glow": (glow, 1.6, -21),
    "world/herd": (herd, 1.6, -22),
    "world/landmark": (landmark, 1.25, -22),
    "world/leaves": (leaves, 0.68, -24),
    "world/line_holds": (line_holds, 0.66, -23),
    "world/log_breaks": (log_breaks, 0.65, -23),
    "world/morning": (morning, 2.0, -25),
    "world/moss_bears": (moss_bears, 0.9, -24),
    "world/moss_sinks": (moss_sinks, 0.85, -24),
    "world/old_answers": (old_answers, 1.4, -22),
    "world/old_asks": (old_asks, 1.3, -22),
    "world/pool_free": (pool_free, 1.5, -21),
    "world/push_holds": (push_holds, 0.3, -24),
    "world/push_moves": (push_moves, 1.05, -21),
    "world/row_comes": (row_comes, 1.6, -23),
    "world/satchel": (satchel, 0.28, -25),
    "world/snag": (snag, 0.72, -21),
    "world/sniff": (sniff, 0.52, -25),
    "world/spirit_comes": (spirit_comes, 1.25, -25),
    "world/spirit_goes": (spirit_goes, 1.15, -26),
    "world/step_earth": (step_earth, 0.1, -35),
    "world/step_wood": (step_wood, 0.12, -33),
    "world/stone_laid": (stone_laid, 1.05, -24),
    "world/tree_falls": (tree_falls, 1.5, -20),
    "world/water_pool": (water_pool, 2.15, -20),
    "world/water_town": (water_town, 2.15, -20),
    "menu/choose": (choose, 0.08, -32),
    "menu/confirm": (confirm, 0.19, -28),
    "menu/talk": (talk, 0.17, -31),
    "music/ending": (ending, 22.0, -23),
    "music/start": (start, 16.0, -23),
    "places/clinic": (clinic_room, PLACE_SECONDS, -35),
    "places/drops": (drops, PLACE_SECONDS, -36),
    "places/farmland": (farmland, PLACE_SECONDS, -33),
    "places/fernwood": (fernwood, PLACE_SECONDS, -33),
    "places/hollow": (hollow, PLACE_SECONDS, -32),
    "places/night_fernwood": (night_fernwood, PLACE_SECONDS, -34),
    "places/night_town": (night_town, PLACE_SECONDS, -34),
    "places/pool_dry": (pool_dry, PLACE_SECONDS, -34),
    "places/pool_full": (pool_full, PLACE_SECONDS, -32),
    "places/pool_low": (pool_low, PLACE_SECONDS, -34),
    "places/rain_light": (rain_light, PLACE_SECONDS, -35),
    "places/rain_strong": (rain_strong, PLACE_SECONDS, -31),
    "places/town": (town, PLACE_SECONDS, -33),
    "places/town_still": (town_still, PLACE_SECONDS, -33),
    "places/town_water": (town_water, PLACE_SECONDS, -31),
}


def path_of(name, folder=FOLDER):
    return folder / (name + (".tres" if name.startswith(PACKED) else ".wav"))


def draw(name):
    """The rate and the samples of one sound, before they are packed."""
    fill, seconds, level_db = SOUNDS[name]
    is_place = name.startswith("places/")
    sheet = Sheet(name, seconds, PLACE_RATE if is_place else RATE, is_place)
    fill(sheet)
    return sheet.rate, sheet.finish(level_db)


def make(name):
    """The bytes of one sound file."""
    rate, samples = draw(name)
    return resource(samples, rate, name.startswith("places/")) if name.startswith(PACKED) else wav(samples, rate)


def problems(folder=FOLDER):
    """What is not as this script would write it."""
    result = []
    for name in SOUNDS:
        path = path_of(name, folder)
        if not path.exists():
            result.append(f"{name} is missing")
        elif path.read_bytes() != make(name):
            result.append(f"{name} differs from its source")
    expected = {path_of(name, folder) for name in SOUNDS}
    for path in sorted(folder.rglob("*")):
        if path.suffix in (".wav", ".tres") and path not in expected:
            result.append(f"{path.relative_to(folder).as_posix()} has no source")
    return result


def main():
    arguments = [value for value in sys.argv[1:] if value != "--check"]
    folder = Path(arguments[0]) if arguments else FOLDER
    if "--check" in sys.argv:
        found = problems(folder)
        print("\n".join(found) or f"{len(SOUNDS)} sounds are as their source says")
        return int(bool(found))
    for name in SOUNDS:
        path = path_of(name, folder)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(make(name))
    print(f"wrote {len(SOUNDS)} sounds")
    return 0


if __name__ == "__main__":
    sys.exit(main())
