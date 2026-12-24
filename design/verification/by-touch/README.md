# The newest pieces with a finger on a phone

Leaning on heavy things, the line over a gap, the fen, the taking of turns with
Antlermoth, the box with the pictures of the old ones, two spreads of the journal, eight
signs on the party page and the evenings with the dog. Each was begun, done and left by
touch alone, with raw touch events: upright at 390 x 844 and sideways at 844 x 390.

**There are only pictures from before.** All 152 of them, 76 in each form, were looked at,
and the ones here show what was wrong. No pictures have been made since the repair, so
nobody has looked at the new sizes and places yet. What is said below about afterwards was
measured by the tests, not seen. The command at the end makes the pictures.

## What was wrong, the worst first

| Before | What was wrong | Now, as the tests measure it |
| --- | --- | --- |
| No picture: nothing happened | A talk that began while a thumb was on the ring took no tap of the other thumb. That is so whenever something heavy gives way | The thumb on the ring counts as lifted, and the other one taps |
| `name-` [upright](before/name-390x844.png), [sideways](before/name-844x390.png) | The letters for the name of the dog were 27 points high | 44. Ten stand side by side, so upright each is still only 31 wide |
| `answers-` [upright](before/answers-390x844.png), [sideways](before/answers-844x390.png) | The answers in a talk were 28 points high | 44, or less where there are too many for the window |
| `party-` [upright](before/party-390x844.png), [sideways](before/party-844x390.png) | The eight signs were 23 points high, the buttons below them 26, BACK 27, and the familiar's card 36 | 44. Sideways the signs are in four columns. BACK and the card look the same and take a finger above and below as well |
| `journal-` [upright](before/journal-390x844.png), [sideways](before/journal-844x390.png) | The tabs were 23 x 36 points, and BACK was 24 high | Tabs of 44 x 44: upright in three rows, sideways on both sides of the book. BACK as in the party |
| `gap-` [upright](before/gap-390x844.png), [sideways](before/gap-844x390.png) | The rod on the far side was outside the window, or under the paw | The view goes aside until it is in sight |
| `fen-` [upright](before/fen-390x844.png), [sideways](before/fen-844x390.png) | Sideways the one to go after was outside the window, and the last words of the line were cut off. Upright the line lay on the moss | She is in sight, and the line lies neither on her nor on the way to her |
| `shelf-` [upright](before/shelf-390x844.png), [sideways](before/shelf-844x390.png) | On the shelf over the sand pit the two bars covered the player and the tin. The view cannot go on there | A control lets the player show through who stands under it |
| [`seventh-390x844.png`](before/seventh-390x844.png) | The ring covered the familiar at the end of the row | The view goes aside |
| [`dog-390x844.png`](before/dog-390x844.png) | The line about the dog can come while the dog is outside an upright window | The view goes aside until the dog is in sight |

The taking of turns ([upright](before/turns-390x844.png), [sideways](before/turns-844x390.png))
and the box with the pictures ([upright](before/pictures-390x844.png),
[sideways](before/pictures-844x390.png)) had no fault of their own.

All of this is only for whoever plays by touch. With keys, a mouse or a gamepad nothing
has another size or place.

## Left as it is

- Upright the dead tree in the Hollow is wider than the window, and the paw lies on its
  trunk. Its foot, the player and the familiar are in sight.
- Upright the two bars can cover one of the three birds that fly up from the Mossbarrow.
- The rows with moves and outfits in the party are 30 and 42 points high. They were not
  among these pieces.

## Tests

`tests/test_by_touch.gd` plays all eight pieces upright, `tests/test_by_touch_sideways.gd`
sideways. At every moment that counts they check that what one has to see is in the window
and under nothing, that whatever can be touched is 44 points high, and that no words are
cut, covered or outside. Before the repair both failed.

With a folder they save a picture of each moment, and then they need a display:

    godot --path . --fixed-fps 60 --script res://tests/test_by_touch.gd -- steady <folder> [piece ...]

The pieces are `heavy`, `gap`, `fen`, `turns`, `pictures`, `journal`, `party` and `dog`.

**Not shown by any of this: a real phone.** A window of that size has neither its finer
screen nor its notch, and a test has no thumbs that hide what is below them. A person has
to try it on one.
