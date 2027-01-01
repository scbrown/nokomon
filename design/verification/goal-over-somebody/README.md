# The goal at the top of a phone, over somebody

On a phone the line at the top is large, and often a creature or the player is under it. Then
the whole line went down to 0.35 of its strength, letters and all, and by night the words
were almost gone: row 5 of [the second first half hour](../half-hour-again/README.md).

Two drafts, both with letters at full strength. The pictures are of the running game with a
made-up save, by touch. Under the line flies the moth of Fernwood.

| | Before | Draft 1, built: thin plate, letters with a dark edge | Draft 2: thicker plate, letters as they are |
| --- | --- | --- | --- |
| Letters | 0.35 | 1, with an edge of ink on every side | 1, without an edge |
| Plate | 0.35 | 0.35, as before | 0.6 |
| 844 x 390, day | ![before](before-844x390-day.png) | ![draft 1](edged-844x390-day.png) | ![draft 2](thicker-844x390-day.png) |
| 844 x 390, night | ![before](before-844x390-night.png) | ![draft 1](edged-844x390-night.png) | ![draft 2](thicker-844x390-night.png) |
| 390 x 844, day | ![before](before-390x844-day.png) | ![draft 1](edged-390x844-day.png) | ![draft 2](thicker-390x844-day.png) |
| 390 x 844, night | ![before](before-390x844-night.png) | ![draft 1](edged-390x844-night.png) | ![draft 2](thicker-390x844-night.png) |

Draft 1 is built (**Proposal**). The moth stays as easy to see as before, and the edge keeps the letters
apart from whatever is behind them, also from a light path by day. In draft 2 the moth is
fainter, most of all by night. Its plate looks more like the whole one.

For draft 2, in `NoticeLine._let_show_through()`, the plate gets 0.6 and the letters no
`EDGED`. `tests/test_goal_over_somebody.gd` then has to ask for other numbers.

The pictures were taken by

    godot --fixed-fps 60 --path . --script res://tests/tools/capture_goal_over_somebody.gd -- <folder>
