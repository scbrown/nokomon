#!/usr/bin/env python3
"""Make a sound pack of plain tones, to try a build with a pack.

Usage: tests/tools/tone_pack.py FOLDER [SECONDS]
       NOKOMON_SOUND_PACK=FOLDER scripts/build_game.sh web linux
       tests/tools/smoke_build.py --tones

Every creature calls and every line of the story is spoken at a pitch of its own kind,
higher than anything in the game. A line lasts for SECONDS, or for one and a half. The rest is left to the game's own sounds. The opening is
written as .ogg and the guide as .mp3, for which this needs ffmpeg.
"""

import array
import math
import re
import subprocess
import sys
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
RATE = 22050
CALL_HERTZ, CALL_SECONDS = 2600, 2.0
VOICE_HERTZ, VOICE_SECONDS = 3100, 1.5


def write_tone(path, hertz, seconds):
    path.parent.mkdir(parents=True, exist_ok=True)
    count = int(RATE * seconds)
    fade = RATE // 100
    samples = array.array("h", (
        int(8000 * min(1, index / fade, (count - index) / fade) * math.sin(math.tau * hertz * index / RATE))
        for index in range(count)
    ))
    if sys.byteorder == "big":
        samples.byteswap()
    with wave.open(str(path), "wb") as file:
        file.setparams((1, 2, RATE, count, "NONE", ""))
        file.writeframes(samples.tobytes())


def main():
    if len(sys.argv) not in (2, 3):
        sys.exit(__doc__)
    seconds = float(sys.argv[2]) if len(sys.argv) == 3 else VOICE_SECONDS
    folder = Path(sys.argv[1])
    for call in sorted((ROOT / "assets/sound/calls").glob("*.wav")):
        write_tone(folder / "calls" / call.name, CALL_HERTZ, CALL_SECONDS)
    lines = re.findall(r"^\| `(narration/[\w/]+)`", (ROOT / "docs/book/src/making/narration.md").read_text(), re.MULTILINE)
    for line in lines:
        path = folder / f"{line}.wav"
        write_tone(path, VOICE_HERTZ, seconds)
        ending = {"opening": ".ogg", "guide": ".mp3"}.get(line.split("/")[1])
        if ending:
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", path, path.with_suffix(ending)], check=True)
            path.unlink()
    print(f"wrote {len(lines)} lines and the calls to {folder}")


if __name__ == "__main__":
    main()
