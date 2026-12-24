# Three parts that took most of a frame

Three scripts of the world took most of the time that all of them take in a frame: the one
that lets nobody be hidden (`see_through.gd`), the one that moves the wild creatures
(`wild_creatures.gd`) and the one that hangs a mark over whoever would answer
(`interact_mark.gd`). Now the three take about a third of what they took, and nothing that
the player sees has changed.

## How long they take

In microseconds for one frame, with `tests/tools/measure_frame.gd`, in the editor build without
a display. Both states ran at the same time on the same six cores, nine rounds in town and
three elsewhere. Each figure is the best of its rounds. The share is another way to look at
the same rounds: what the three take now in a hundredth of what they took, in the median of
the rounds.

| Scene | See-through, before | after | Creatures, before | after | Mark, before | after | All three, before | after | Median share | All scripts, before | after |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| town, day | 936 | 178 | 787 | 238 | 604 | 199 | 2348 | 615 | 32 % | 3152 | 1099 |
| town, day, walking | 872 | 230 | 722 | 268 | 612 | 267 | 2218 | 783 | 35 % | 3120 | 1587 |
| town, evening | 652 | 226 | 632 | 321 | 461 | 217 | 1745 | 782 | 35 % | 2317 | 1286 |
| town, evening, walking | 870 | 230 | 622 | 306 | 546 | 241 | 2038 | 780 | 37 % | 2886 | 1454 |
| town, night | 728 | 205 | 605 | 286 | 531 | 276 | 1863 | 783 | 42 % | 2465 | 1302 |
| town, night, walking | 784 | 203 | 671 | 266 | 646 | 242 | 2122 | 739 | 31 % | 2927 | 1395 |
| fernwood, day | 1114 | 299 | 685 | 338 | 546 | 284 | 2344 | 922 | 37 % | 3083 | 1700 |
| fernwood, day, walking | 1045 | 304 | 630 | 296 | 398 | 201 | 2073 | 829 | 34 % | 2942 | 1702 |
| fernwood, evening | 1062 | 288 | 681 | 255 | 533 | 278 | 2276 | 851 | 40 % | 2981 | 1471 |
| fernwood, evening, walking | 969 | 291 | 637 | 303 | 373 | 164 | 1979 | 769 | 33 % | 2735 | 1498 |
| fernwood, night | 1277 | 299 | 695 | 315 | 596 | 261 | 2568 | 876 | 30 % | 3289 | 1481 |
| fernwood, night, walking | 1209 | 280 | 654 | 294 | 425 | 163 | 2288 | 788 | 31 % | 3140 | 1541 |
| farms, day | 723 | 69 | 698 | 261 | 536 | 224 | 1958 | 554 | 31 % | 2684 | 1079 |
| farms, day, walking | 773 | 89 | 697 | 239 | 624 | 229 | 2093 | 557 | 31 % | 3039 | 1243 |
| farms, evening | 701 | 73 | 797 | 284 | 624 | 220 | 2122 | 577 | 30 % | 2999 | 1134 |
| farms, evening, walking | 801 | 100 | 703 | 320 | 671 | 279 | 2176 | 700 | 32 % | 3292 | 1506 |
| farms, night | 511 | 64 | 544 | 238 | 454 | 200 | 1510 | 501 | 36 % | 2166 | 1000 |
| farms, night, walking | 751 | 154 | 620 | 355 | 563 | 329 | 1935 | 838 | 46 % | 3010 | 1810 |

The computer was very busy with other work, so all figures are higher than on a quiet one, and
single rounds differ much: from 18 % to 97 %. The median is less than half in every scene. In a
browser and on a handheld nothing was measured.

## Why they took so long, and what is different

- **See-through.** For every one of more than 400 tall things it asked in every frame whether
  somebody near is behind it, and then once more how opaque it is. Most of them are trees and
  houses, which never move. Now these are looked up by the place where somebody stands, and
  only what is not quite opaque is looked at again. Things that may move are still
  looked at in every frame.
- **Creatures.** Most of them stand still most of the time, and still the world looked for each
  one whether it may stand there: at every fence, every house and every feature. Whoever
  stays where they are is not asked any more. The view was worked out once for each creature
  and is now worked out once for all.
- **The mark.** It asks at three places in front of the player, and for each it put everybody in
  order anew and asked them all, also the farmers while the player is in town. Now the order is made
  once, and whoever can only be met elsewhere is left out.

To let creatures far away think less often was not done: their walks would be others than before.

## Nothing looks different

`tests/tools/compare_walks.gd` walked for a minute through town, Fernwood and the farms, each
by day, on a rainy evening and at night, always the same way. It wrote down the mark, every
creature with its place, its picture, its sign and what it is doing, and every thing that is
see-through, in all 32,400 frames. **Not one line differs** between before and after, and
**not one pixel** of the 360 pictures that it took on the way. Three of them:

| Town | Fernwood | Farms, at night |
| --- | --- | --- |
| ![](town.png) | ![](fernwood.png) | ![](farms-night.png) |

In town the signpost lets the creature behind it be seen, and in Fernwood the fern lets the player be
seen. The mark hangs over whoever would answer.

`tests/test_same_moment.gd` holds this: the mark, a creature that notices the player and a tree
in front of them all answer in the first frame in which they can. It also asks everybody and looks
at everything, the plain way, in each frame of nine short walks, and expects the same answer. With an
answer one frame late, in any of the three, it fails.

## Again

    godot --headless --path . --fixed-fps 60 --script res://tests/tools/measure_frame.gd
    godot --headless --path . --fixed-fps 60 --script res://tests/tools/compare_walks.gd -- <folder>

Both take the names of some scenes at the end, like `town-day`. With a display the second one
takes the pictures, too.
