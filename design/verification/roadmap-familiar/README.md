# The familiar in the roadmap's timeline

`docs/assets/roadmap/timeline.svg` (wide) and `timeline-narrow.svg` (narrow), opened in a
browser at their own size, with every animation paused at one moment: four moments of one
step (5.06 s, 5.185 s, 5.31 s and 5.435 s of the 24 s), the end (22 s), and once more with
reduced motion. `before-*` is the picture before this change, `after-*` the one after it.

`close-up.png` puts the walkers side by side, four times larger. Its rows are before wide,
before narrow, after wide and after narrow. Its columns are the four moments, the end, reduced
motion, and the small familiar at "More for the familiar to learn".

Before: the familiar looks to the left while it goes to the right. In the second and fourth
moment it lies in water: those frames were swim_left, because the script picked frames by
their numbers and the sheet had grown since. The small familiar also looks to the left.

After: the frames are walk_right and then idle_right, read by name from
`assets/gen/familiar/familiar_frames.tres`. The familiar looks to the right, its four legs
take turns, there is no water under it and its feet stay on the path. At the end and with
reduced motion it stands and looks to the right. The small familiar looks to the right, with
its marks in their places. The player is unchanged.
