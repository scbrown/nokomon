# Sound

**Nobody has listened to these sounds.** They were written and checked by an agent that
cannot hear. The numbers below show that nothing clips, clicks at a loop or is missing,
and that the calls differ. Whether they are pleasant, fit 1900 and go well together, a
person has to judge. [`heard.ogg`](heard.ogg) is a good place to begin: 52 seconds from
the running game.

| File | What it shows |
| --- | --- |
| [`measurements.md`](measurements.md) | length, size, peak and loudness of all 69 files, and the step at each loop's seam |
| [`calls.png`](calls.png) | the spectra of all calls; grown creatures beside their first form |
| [`heard.md`](heard.md) | what was heard, and when, during a scripted walk, a battle and the ending |
| [`heard.ogg`](heard.ogg), [`heard.png`](heard.png) | what came out of the game meanwhile, and its spectrum |
| `start-menu.png`, `pause-menu.png` | the volumes in both menus |

![The spectra of all calls](calls.png)

## Results

- **Files:** 69 files, 6.0 MB in the repository. The highest peak is 7.4 dB below full
  scale. Every file that does not loop begins and ends at zero.
- **Loops:** the step from the last sample to the first is smaller than the largest one
  percent of steps inside each loop, so the seam is no louder than the sound itself.
- **From the running game:** the recording peaks at 8.2 dB below full scale and measures
  -24.7 LUFS, so sounds, places and music together do not clip.
- **In the browser:** headless Chrome, which lets nothing sound before a key, began no
  sound before the first key and 15 or 16 in the smoke run after it, and measured a
  signal leaving the page. `tests/tools/smoke_build.py` checks this on every run.
- **Size:** the web build grows by 0.94 MB, from 40.80 to 41.74 MB; the game's own file
  by 0.85 MB with gzip.

The rain, the night, the evening and the morning came later and are not in the recording;
see [rain and night](../rain-and-night/README.md). The sizes of the build are from before,
and so are those of the files: places and music are [packed](../sound-room/README.md) now.

In `heard.md`, the snags, the glow and the water decision were set by the script and not
played. The walk, the doctor, the battle and the closing scene are the real ones.

![The volumes in the start menu](start-menu.png)
![The volumes in the pause menu](pause-menu.png)

![The spectrum of the recording](heard.png)

