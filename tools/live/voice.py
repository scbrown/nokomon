#!/usr/bin/env python3
"""Ears and mouth of the workshop.

    ears(sound, kind) -> str           what somebody said, written down on this computer
    mouth(words) -> bytes | None       the words as Ogg Vorbis, or None: then somebody else speaks

The README beside this file explains both, their settings and how well they work.

What a person says never leaves this computer, is never written to a file and never
logged. What the agent says goes to the ElevenLabs service, through
tools/sound/make_samples.py, and only as far as the limits below allow.
"""

import datetime
import functools
import hashlib
import importlib.util
import io
import logging
import os
import re
import subprocess
import threading
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CREATURES = ROOT / "src/data/creatures"
log = logging.getLogger("nokomon.voice")


def _load_make_samples():
    spec = importlib.util.spec_from_file_location("make_samples", ROOT / "tools/sound/make_samples.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


make_samples = _load_make_samples()
Problem = make_samples.Problem


# --- Ears ---------------------------------------------------------------------------

RATE = 16000
# The container that a browser names. It is not guessed from the bytes: some formats
# that a decoder would recognise are lists of other files and addresses.
CONTAINERS = {
    "audio/webm": "matroska",
    "video/webm": "matroska",
    "audio/ogg": "ogg",
    "application/ogg": "ogg",
    "audio/wav": "wav",
    "audio/x-wav": "wav",
    "audio/wave": "wav",
    "audio/mp4": "mov",
    "video/mp4": "mov",
    "audio/x-m4a": "mov",
}
SHORTEST = 0.3
LONGEST = 60
# Hiss, a door or the call of a creature from the loudspeaker also become words, if one lets
# them. The recogniser says how sure it is (a logarithm), and how likely it is that nobody
# spoke. The README has what was measured with these two limits.
SURE = -0.9
REPEATED = 2.0


def names_of_creatures(folder=CREATURES):
    """The names that were made up for this game, which no recogniser has heard before."""
    found = []
    for path in sorted(folder.glob("*.tres")):
        found += re.findall(r'^species_name = "([^"]+)"', path.read_text(encoding="utf-8"), re.M)
    return found


def decode(sound, container):
    """The sound as numbers from -1 to 1, RATE of them a second. Nothing is written to a file."""
    import av
    import numpy

    parts, length = [], 0
    resampler = av.AudioResampler(format="s16", layout="mono", rate=RATE)
    with av.open(io.BytesIO(sound), format=container) as opened:
        if not opened.streams.audio:
            raise ValueError("no sound in it")
        for frame in opened.decode(audio=0):
            for piece in resampler.resample(frame):
                parts.append(piece.to_ndarray().reshape(-1))
                length += len(parts[-1])
            if length >= LONGEST * RATE:
                break
        else:
            parts += [piece.to_ndarray().reshape(-1) for piece in resampler.resample(None)]
    if not parts:
        return numpy.zeros(0, numpy.float32)
    return numpy.concatenate(parts)[: LONGEST * RATE].astype(numpy.float32) / 32768


def is_said(part):
    """Whether somebody said this, or the recogniser made it up from a noise."""
    return part.avg_logprob - 2 * part.no_speech_prob > SURE and part.compression_ratio < REPEATED


def _find_graphics_libraries():
    """The libraries that pip puts where the system does not look for them."""
    import ctypes

    found = importlib.util.find_spec("nvidia")
    for place in found.submodule_search_locations if found else ():
        for pattern in ("cublas/lib/libcublasLt.so.*", "cublas/lib/libcublas.so.*", "cudnn/lib/libcudnn.so.*"):
            for path in Path(place).glob(pattern):
                ctypes.CDLL(str(path), ctypes.RTLD_GLOBAL)


@functools.cache
def _model():
    """The recogniser. It is loaded once and stays."""
    try:
        import ctranslate2
        import faster_whisper
        import numpy
    except ImportError:
        raise Problem("no ears: faster-whisper is not installed, see tools/live/README.md") from None
    ways = [("cpu", "int8", "base.en")]
    if ctranslate2.get_cuda_device_count():
        ways.insert(0, ("cuda", "float16", "small.en"))
    for device, numbers, name in ways:
        name = os.environ.get("NOKOMON_EARS_MODEL") or name
        try:
            if device == "cuda":
                _find_graphics_libraries()
            model = faster_whisper.WhisperModel(name, device=device, compute_type=numbers, local_files_only=True)
            # The first sound is slow, and only now does a missing library show itself.
            list(model.transcribe(numpy.zeros(RATE, numpy.float32), language="en")[0])
            return model
        except (OSError, RuntimeError, ValueError) as error:
            log.warning("no recogniser %s on %s: %s", name, device, type(error).__name__)
    raise Problem("no ears: the recogniser is not on this computer, see tools/live/README.md")


_one_at_a_time = threading.Lock()


def warm():
    """Load the recogniser now, so that the first sentence does not have to wait for it."""
    with _one_at_a_time:
        _model()


def ears(sound, kind):
    """What is said in a recording of a browser. Empty if nobody speaks."""
    container = CONTAINERS.get(kind.split(";")[0].strip().lower())
    if container is None:
        raise ValueError("a kind of sound that the ears do not know")
    with _one_at_a_time:
        model = _model()
        try:
            heard = decode(sound, container)
        except (OSError, ValueError) as error:
            log.warning("a recording that cannot be read: %s", type(error).__name__)
            return ""
        if len(heard) < SHORTEST * RATE:
            return ""
        parts, _about = model.transcribe(
            heard,
            language="en",
            hotwords=", ".join(names_of_creatures()),
            vad_filter=True,
            condition_on_previous_text=False,
            temperature=0,
            # Nobody speaks faster. Without this an invented sentence may take 15 seconds.
            max_new_tokens=min(200, 20 + 8 * len(heard) // RATE),
        )
        return " ".join(part.text.strip() for part in parts if is_said(part))


# --- Mouth --------------------------------------------------------------------------

# "Maisie", one of the voices that the service made from licensed recordings and keeps.
VOICE = "QtY3JBOUKEB5xzrRfOKc"
MODEL = "eleven_flash_v2_5"
LETTERS = 300
PATIENCE = 4.0
# The most that a day may cost. A setting can lower it, not raise it.
CREDITS_A_DAY = 3000
# How long the answer of the service about the plan is believed, in seconds.
BELIEVED = 600


def shorten(words, letters=LETTERS):
    """The words as one line, and of a long answer only the first whole sentences."""
    words = " ".join(words.split())
    if len(words) <= letters:
        return words
    ends = [end.end() for end in re.finditer(r"[.!?][\"')]*(?= )", words[: letters + 1])]
    cut = ends[-1] if ends else words.rfind(" ", 0, letters + 1)
    return words[: cut if cut > 0 else letters]


def to_ogg(sound):
    """The game plays Ogg Vorbis, which the service does not make."""
    done = subprocess.run(
        ["ffmpeg", "-loglevel", "error", "-f", "mp3", "-i", "pipe:0", "-c:a", "libvorbis", "-q:a", "4", "-f", "ogg", "pipe:1"],
        input=sound, capture_output=True, timeout=30,
    )
    if done.returncode or not done.stdout:
        raise Problem("ffmpeg could not make an ogg of what the service sent")
    return done.stdout


class Mouth:
    def __init__(self, environment=os.environ, address=make_samples.ADDRESS, convert=to_ogg):
        self._environment = environment
        self._address = address
        self._convert = convert
        self._buying = threading.Lock()
        self._plan = None  # what is left, and when that was

    def _number(self, name, otherwise=None):
        value = self._environment.get(name, otherwise)
        if value is None or not str(value).isdecimal():
            raise Problem(f"{name} is not set to a number")
        return int(value)

    def _folder(self):
        base = self._environment.get("XDG_CACHE_HOME") or Path.home() / ".cache"
        folder = Path(self._environment.get("NOKOMON_VOICE_CACHE") or Path(base) / "nokomon-voice").expanduser().resolve()
        if folder.is_relative_to(ROOT):
            raise Problem("NOKOMON_VOICE_CACHE has to be outside the project")
        folder.mkdir(mode=0o700, parents=True, exist_ok=True)
        return folder

    def _names_somebody(self, words):
        place = self._environment.get("NOKOMON_VOICE_PEOPLE")
        if not place:
            return False
        try:
            people = Path(place).expanduser().read_text(encoding="utf-8").split("\n")
        except (OSError, UnicodeError):
            raise Problem("the file that NOKOMON_VOICE_PEOPLE names cannot be read") from None
        return any(re.search(rf"\b{re.escape(name.strip())}\b", words, re.I) for name in people if name.strip())

    @staticmethod
    def _spent(book):
        return sum(map(int, book.read_text().split())) if book.exists() else 0

    @staticmethod
    def _note(book, credits):
        with book.open("a") as file:
            file.write(f"{credits}\n")

    def _left(self, service):
        if self._plan is None or time.monotonic() - self._plan[1] > BELIEVED:
            self._plan = service.left(), time.monotonic()
        return self._plan[0]

    def _buy(self, sound, words, folder, until):
        """Ask the service, within every limit, and keep what comes. Late is better than paid twice."""
        path = folder / (sound + ".ogg")
        if path.exists():
            return path.read_bytes()
        service = make_samples.Service(make_samples.read_key(self._environment), self._address)
        request = {"voice": self._voice(), "text": words, "model": self._model()}
        price = make_samples.expected_cost(request)
        book = folder / f"credits-{datetime.date.today()}.txt"
        limit = min(CREDITS_A_DAY, self._number("NOKOMON_VOICE_CREDITS", CREDITS_A_DAY))
        if self._spent(book) + price > limit:
            raise Problem("the credits for today are used up")
        if self._left(service) - price < self._number("NOKOMON_VOICE_FLOOR"):
            raise Problem("the plan is down to NOKOMON_VOICE_FLOOR")
        if time.monotonic() > until:
            raise Problem("nobody waits for this sentence any more")
        # Written down first: if this process ends now, it may have been paid.
        self._note(book, price)
        try:
            made, cost = service.make(make_samples.request_for(request))
        except make_samples.Refused:
            self._note(book, -price)
            raise
        cost = price if cost is None else cost
        self._note(book, cost - price)
        self._plan = self._plan[0] - cost, self._plan[1]
        made = self._convert(made)
        partly = folder / (sound + ".part")
        partly.write_bytes(made)
        partly.replace(path)
        return made

    def _voice(self):
        return self._environment.get("NOKOMON_VOICE") or VOICE

    def _model(self):
        return self._environment.get("NOKOMON_VOICE_MODEL") or MODEL

    def speak(self, words):
        until = time.monotonic() + PATIENCE
        words = shorten(words)
        if not words:
            return None
        came = []

        def work():
            try:
                if self._names_somebody(words):
                    raise Problem("a person is named, and that stays here")
                folder = self._folder()
                sound = hashlib.sha256("\0".join((self._voice(), self._model(), words)).encode()).hexdigest()
                if not self._buying.acquire(timeout=max(0, until - time.monotonic())):
                    raise Problem("the service is still busy with another sentence")
                try:
                    came.append(self._buy(sound, words, folder, until))
                finally:
                    self._buying.release()
            except make_samples.Refused as refused:
                # What it says may repeat the words.
                log.warning("no voice: the service answered %s", refused.code)
            except Problem as problem:
                log.warning("no voice: %s", problem)
            except Exception as error:
                log.warning("no voice: %s", type(error).__name__)

        worker = threading.Thread(target=work, daemon=True)
        worker.start()
        worker.join(until - time.monotonic())
        return came[0] if came else None


_mouth = Mouth()


def mouth(words):
    """The words as Ogg Vorbis, or None within PATIENCE: then the browser speaks, or the chat shows them."""
    return _mouth.speak(words)
