# The storyteller, as a player hears him

**A machine listened, no person did.** Whether he is pleasant to hear, a person has to judge.
All of this was made with packs of plain tones; no recording is in the repository.

![What left the browser, before and after](before-after.png)

What left the web build in headless Chrome, with a tone of 3.1 kHz for every line. The wide
band is the place. Both were recorded before the first friend began to wait for a greeting,
so the quick taps are on the four lines after the familiar's name.

| | Before | After |
| --- | --- | --- |
| Behind another tab | goes on as loud as before, -35.6 dB | digital silence once the page knows it is hidden |
| Four quick taps | three scraps of 0.16 to 0.23 s | none, only the hint after them |
| A line cut short | a click, the upright strokes: -40 to -42 dB between 5 and 12 kHz | not in this recording, because no line was cut in it |

Where a line comes to its own end, that band is at -74 to -76 dB.

- `tests/test_storyteller.gd` follows the voice from frame to frame: the fade, one line after
  the other, slow frames, a hidden page, quick taps, whatever covers the hint, and that a hint
  is spoken when it is new and not again. Ten of its checks fail with the code before.
- [`counts.md`](counts.md) says how often each sound begins while the story is played where
  the hints lead, with keys, in 12 minutes. No line was spoken twice. The most frequent sounds
  are steps, 212 in ten minutes, and the three of the menus, 208 together. Somebody who only
  walks hears four steps a second.

## Not checked

- The fade of a cut line in a browser. `tests/tools/hear_web.py` looks for its click, with
  tones long enough to be cut, but has not run in its present form.
- In the played story the hints that lead to Corin and to the sluice were not spoken. A player
  who stands still hears a new hint, as the test shows, so the likely reason is that the
  machine acts within the quarter of a second before a line begins. `count_sounds.gd` lists
  every hint and what became of its voice now, but has not run since.
- A real phone, Safari and Firefox.
