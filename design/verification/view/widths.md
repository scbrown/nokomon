# Widths of the pixels of one sprite, before → after

In screen pixels, counted by `tests/tools/capture_view.gd`. The last column walks
through the forest and counts the pictures in which the trees are not exactly the
picture before, moved by whole pixels.

| Window | town | Hollow | clinic | battle | start menu | shimmering pictures of 39 |
| --- | --- | --- | --- | --- | --- | --- |
| 640 x 360 | 1 or 2 → 2 | 1 or 2 → 2 | 1 or 2 → 2 | 2 → 2 | 1 or 2 → 2 | 37 → 0 |
| 844 x 390 | 1 or 2 → 2 | 1 or 2 → 2 | 1 or 2 → 2 | 2 or 3 → 2 | 1 or 2 → 2 | 39 → 0 |
| 1280 x 720 | 3 → 3 | 3 → 3 | 3 → 3 | 4 → 4 | 3 → 3 | 0 → 0 |
| 1366 x 768 | 3 or 4 → 3 | 3 or 4 → 3 | 3 or 4 → 4 | 4 or 5 → 4 | 3 or 4 → 3 | 39 → 0 |
| 1600 x 900 | 3 or 4 → 3 | 3 or 4 → 3 | 3 or 4 → 4 | 5 → 4 | 3 or 4 → 4 | 33 → 0 |
| 1920 x 1080 | 4 or 5 → 4 | 4 or 5 → 4 | 4 or 5 → 5 | 6 → 6 | 4 or 5 → 4 | 36 → 0 |
| 2532 x 1170 | 4 or 5 → 4 | 4 or 5 → 4 | 4 or 5 → 6 | 6 or 7 → 6 | 4 or 5 → 6 | 36 → 0 |
| 2560 x 1440 | 6 → 6 | 6 → 6 | 6 → 6 | 8 → 8 | 6 → 6 | 0 → 0 |
| 2880 x 1800 | 6 or 7 → 6 | 6 or 7 → 6 | 6 or 7 → 8 | 9 → 8 | 6 or 7 → 6 | 37 → 0 |
| 390 x 844 | 1 or 2 → 3 | 1 or 2 → 3 | 1 or 2 → 3 | 1 or 2 → 1 | 1 or 2 → not in the picture | 39 → 0 |
| 1170 x 2532 | 2 or 3 → 7 | 2 or 3 → 7 | 2 or 3 → 9 | 3 or 4 → 3 | 2 or 3 → not in the picture | 39 → 0 |
