# Something is wrong

Taken from the running game with `tests/tools/capture_bug_report.gd`, wide (1280x720) and upright
(390x844):

- `touch-button-*`: after a touch, the small **!** stands beside the pause button of touch, left of it
  when wide and below it when upright, where it covers no control and no line. It shows only while
  the touch controls do; over a screen, two fingers held still open the report.
- `report-in-world-*`, `report-in-battle-1280x720`: the window over the world and over a battle.
- `taken-at-the-press-*`, `taken-in-battle-1280x720`: the picture the report carries, decoded from it.
  It is taken at the press, before the window is drawn, so the window is not in it.
- `pause-menu-*`: *Something Is Wrong* in the pause menu, all six rows above the keys.
- `report-in-world-390x844`: the hint above the field is whole on an upright phone.
- `blocked-*`: the page kept nothing and says why: its reply in full, with *Send without the Words*
  beside *Back to the Game*.
