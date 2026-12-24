# Room for more sounds

All sounds together may be 6.2 MB. They had reached 6.19 MB. Now they are 2.67 MB, and
what the game plays is the same, apart from a small click at the end of every place's
loop, which is gone.

## What the limit is for

The limit counts the files in `assets/sound/`, so it is about the **repository**, which
keeps every version of every file for ever. It is not about the game: Godot's import packs
every `.wav` to a fifth (QOA), so the browser never got those 6.2 MB.

## Before and after

Measured with the 75 sounds of main at #85.

| Bytes | Before | After |
| --- | --- | --- |
| 15 places, ten seconds each | 3,601,680 | 974,040 |
| 2 melodies | 1,216,088 | 328,320 |
| 58 short sounds | 1,367,352 | 1,367,352 |
| **All files in `assets/sound/`** | **6,185,120** | **2,669,712** |
| Places and melodies with gzip, about what git keeps and sends | 3,858,554 | 957,944 |
| **Web build, all files** | **43,158,962** | **43,157,938** |
| Its game file, `index.pck` | 3,311,260 | 3,310,236 |
| The game file with gzip | 2,454,128 | 2,452,420 |

3.5 MB are free. A short sound is 23.6 kB on average, so about 149 fit, and each
adds about 5 kB to the web build. The limit is as it was. The older `.wav` files stay in the
history of the repository, so a full clone does not shrink; it grows by about 1 MB once.

## What was done

`scripts/make_sounds.py` packs places and melodies itself, into the very bytes that Godot's
import makes. That was compared byte for byte with the import of Godot 4.7.1 for three
sounds and a rough test signal. Nothing was drawn anew, made shorter or given a lower rate.

A lower rate was measured and left out. At 8000 instead of 12000 samples a second the
places would save less, 1.2 MB, and sound different, because their rustling reaches up to
the highest pitch: as the engine plays `fernwood`, the third of an octave around 5000 Hz
gets 3 dB louder and the one around 8000 Hz gets 26 dB weaker.

## What is heard

`tests/tools/hear_sounds.gd` wrote every sound as the engine plays it, out of the game file
of the web build before and after, each place for one and a quarter rounds.
[`differences.md`](differences.md) has all 75.

- **The limits:** 0.5 dB in the loudness of any 50 ms and 1 dB in any third of an octave. Side by
  side an ear notices a change of about 1 dB; loudness is noticed first, so it gets half.
- **60 sounds,** the melodies and all short ones, are the same in every sample.
- **15 places** differ for a third of a millisecond, where the loop begins again: by 0.04 dB in
  loudness at most (`town`) and 0.10 dB in the spectrum at most (`town_still`).

That third of a millisecond was a fault. Godot 4.7 plays one sample from behind the end of
a loop, and finds one there that is left over from what it unpacked before. The script now
puts the first sample there. `tests/test_sound.gd` listens to every seam as the engine plays
it; without that sample it fails for `town` and `town_still`.

The three that differ most, a hundredth of a second around the seam:

![Before there is a spike where the loop begins again, and after there is none](waves.png)

And their spectra, which look the same before and after:

![The spectra of town_still, town and drops, before and after](spectra.png)

## What was not checked

- Nobody has listened. This is measured.
- A browser has its own way of playing a loop, and its seam was not measured.
- The Linux and Windows builds were not made. They get their sounds from the same import.

## Again

```sh
scripts/build_game.sh web    # once before a change and once after
godot --headless --main-pack <build>/index.pck --script "$PWD/tests/tools/hear_sounds.gd" -- <folder>
tests/tools/compare_sounds.py <folder before> <folder after> <target>
```
