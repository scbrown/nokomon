# Screens, input and prompts

**Start and pause** (`src/ui/start/`, `src/ui/pause/`): the game starts in
`start_menu.tscn`, which gives `Main` its `save_store`. New Game over an existing
save asks once more and first calls `SaveStore.keep_backup()`, which renames the
save to `save.backup-1.json` and so on. The pause menu opens only while
`world.player.input_enabled`, so a feature or screen that stops the player also
keeps it shut. Leaving saves; if that fails, the menu says so and offers to leave
without saving (**Proposal**). `Main` started directly has no menu, and without a
`save_store` its pause menu has no way out to one.

## Talking, naming and input

Talking and choosing go through one box, `src/ui/dialogue/dialogue_box.gd`:
`await dialogue.say(speaker, lines)` and `await dialogue.choose(question, options)`,
which returns the index of the option. `await dialogue.ask(question, suggestion)`
returns a name of at most 12 letters, never an empty one. It is typed, or written on
the board of letters below (`src/ui/naming/naming_board.gd`) with a gamepad, the
mouse or a finger. The player stands still while the box is open. `say` shows the
portrait of the doctor, the mill keeper, the milliner, Corin Vale and the familiar beside their lines;
`portrait_of(speaker)` knows whose there are.
The box stands at the lower edge of the window, or at the upper one where less of those who
talk is under it there: in the south, where the world ends and the view goes no further down.

The party screen (`src/ui/party/party_screen.gd`) opens with P or X, from USE on a
cosmetic in the satchel, at the sanctuary, where a feature sends
`world.sanctuary_requested`, and when somebody in the world has something to wear and sends
`world.outfit_requested(item_id)`. All menus accept with A and go back with B; `project.godot` adds
these to `ui_accept` and `ui_cancel`, which have no gamepad button of their own.
What the familiar has learned stands there as small signs with names, and only the chosen one is
explained. There is room for eight, and upright for nine. A sign is the picture `skill_<id>` in
`art/pxl/ui/skills.pxl`, 12 x 12, in the color of the mark that the skill leaves on the familiar.

`src/ui/naming/naming_box.gd` is a larger box with a portrait, for the familiar and
any creature: `await naming.ask(question, suggestion,
portrait)` returns a name of 1 to 12 letters. The caller adds the box beside the
dialogue box and keeps the player from walking meanwhile.

**Input and prompts.** Everything works with keyboard and mouse, with a gamepad
alone and by touch alone. Code reads the actions of the input map, never a key or
a button:

| Action | Keys | Gamepad | Touch |
| --- | --- | --- | --- |
| `move_up`, `_left`, `_down`, `_right` | W A S D | left stick, cross | ring |
| `interact` | F | A | hand |
| `open_inventory` | Tab, Backspace | Y | bag |
| `open_party` | P | X | paw |
| `pause` | Escape | Start | two bars |
| `ui_accept`, `ui_cancel` | Enter, Escape | A, B | tap, a BACK button |
| `page_previous`, `page_next` | Q, E | LB, RB | tap the page |
| `sort_items` | S | Start | a SORT button |

- No text names a key itself. `Prompts.text(&"interact")` gives `F`, `A` or `HAND`
  for the device used last, and `Prompts.fill("{interact}  CONTINUE")` puts it in
  a text. A `PromptLabel` with `show_prompt(...)` also changes when the player
  picks up another device. Both take other words for a gamepad and for touch:
  `show_prompt("{interact}  CONTINUE", "", "TAP  CONTINUE")`. The last line of a talk says
  `CLOSE` instead, because the press after it is for the world again.
- The line at the bottom of the world (`KeyLine`) has a dark plate and names each key until
  the player has used it once in this game; in the end it is gone. It never shows beside
  a box or a screen. The pause menu names all of them (**Proposal**).
- `interact` reaches what is under the player, and up to 48 units farther in the direction
  they look. Of all who could answer there, features and wild creatures alike, the nearest
  does: each is measured from where it stands, a creature by its feet and a feature by
  `answers_from()`, which is below its mark as below a person's unless the feature says
  otherwise. Of two about as near (16 units), the one the player looks at answers. Whoever
  would answer has a small gold mark overhead (`InteractMark`), and `world.try_interact()`
  and the mark are decided by the same function: whoever has the mark answers, and nobody
  else. When the marked one's `interact()` returns false, nobody else answers that press, and
  a feature without a mark is never asked, so a feature with an `interact(place)` needs a
  `mark_over(place)` for the same places: a point over what answers, or `NOBODY`. A feature
  in the middle of something, such as a fade through a door, keeps a press that nobody with a
  mark takes by saying so in `is_busy()`. A feature
  that answers only when nothing else does, such as the familiar, says so in
  `answers_last()`. Whoever `answers_first()`, such as Corin, is not asked at all while a
  creature that has come over waits in reach, and wins where two are equally near. The mark
  asks in every frame, so a feature that is found in one part of the world only may name that
  in `marks_in`, with all of its reach. A feature whose script has no `mark_over()` of its own
  is not asked at all.
- Whoever has just talked answers the same player again only after they have taken a step or
  1.5 seconds have passed, and has no mark meanwhile, so that the press after the last line
  does not begin the same talk again. Somebody else beside them answers at once. Who has
  just talked is known by who they are, not by where their mark hangs, which moves when they
  walk: a feature that holds several people, such as the farm folk, names the one at a place
  in `answerer(place)`, so that a neighbour of the same feature answers at once. Without it the
  feature itself is the one, so the reeds and the snag of the pool rest together. Only the
  end of the talk that the press began starts that moment, not a talk that the game begins
  by itself afterwards (the familiar learning to swim on the jetty), and any change in the
  world's facts ends it, because then they may have something new to say. Whoever keeps
  silent at first and talks the next time (see `Remembrance.keeps_silent()`) has no such
  moment: `ExplorationWorld.has_more_to_say()`.
- The player stays 60 units below the upper edge of the world and of the farms, so that
  their head stays in the picture. At the sides they may walk to the edge, where the ways
  out are.
- "There is nothing close enough" goes away as soon as anything opens.
- A key that was already down when a menu, a battle, a talk or a box for a name opened
  does nothing there until it was let go (`HeldKeys`). Whatever opens and stops the
  player gets this by itself, through `world.set_player_input_enabled(false)`; anything
  else calls `HeldKeys.let_go_first()`.
- One press too many chooses nothing: a box for a name, the question whether to give food
  and every choice after a battle (a new move, a new form) take no confirming key and no
  tap for 0.4 seconds, and for 0.4 seconds again after each press that came too early, so
  that whoever presses on writes no letter and chooses nothing until they stop for a moment.
  The suggested name stays. A gamepad that presses by itself, or taps faster than about
  two and a half a second, would wait for ever, so once the box has been open for 3 seconds
  (`HeldKeys.PRESSING_ON_SECONDS`) the next new press counts, pause or not; a key that is
  held and its repeats never do. A menu in a battle takes none for 0.25 seconds after the text.
- Tapping on through the text of a battle chooses nothing: a place where the
  text was tapped only marks the command that opens under it, until the menu has been left
  alone for 2 seconds (`BattleScreen.READ_SECONDS`). Any other place counts at once, and so
  does a mouse that has gone elsewhere. The arrow that is tapped stands above the commands.
  Keys do not wait for it. `tests/test_tapping_on.gd` holds this.
- A gamepad's buttons are named as printed on the one in use: `CROSS` on a PlayStation
  gamepad, `B` for the same lowest button on a Nintendo one, `L1` and `MENU` on a
  handheld's own controls. `Prompts.gamepad_kind` tells them apart by the numbers of
  the maker or by the name; any other gamepad has A, B, X, Y as in the table. The place
  of a button decides what it does, never its letter (**Proposal**).
- The ring and the four buttons (`src/ui/controls/touch_controls.gd`) show after
  a touch, until a key or button is pressed, and only while the player may walk.
  A screen that covers the world therefore stops the player, and needs buttons of
  its own for touch. The party screen has no way back by touch, so the controls add a
  BACK button to it. A control under which the player stands lets them show through.
  The round buttons at the right are half see-through while no finger is on one, and
  quite there while one is (`TouchControls.RESTING`).
- Where the interface is drawn at half its size, as in a window of 844 x 390, 667 x 375
  or 390 x 844, its letters would be ten screen pixels high. There the line at the top
  and the box of a talk, with the name, the answers and the letters for a name, are
  drawn twice as large (`LargeLetters`), two whole screen pixels for each pixel of a
  letter, so that they stay sharp. A box that would not fit like that, such as the
  letters for a name upright, or a talk that would take more than two thirds of an
  upright window, is drawn as before. Upright and large the talk leaves out the
  portrait. More than two answers stand in two columns. The line at the top waits
  while a box would lie on it. Where it lies over somebody who has to be seen, its plate
  lets the world show through, and the letters stay whole and get a dark edge
  (**Proposal**; `tests/test_goal_over_somebody.gd`). A battle drawn at one screen pixel for each of its
  own has the layouts `BattleLayout.wide_large` and `upright_large`, with boxes for
  words twice as large; a line too long for its box is drawn as small as elsewhere.
  On these cards `BattleCard.arrange()` doubles the name, level and HP too. The player's
  name has a row wide enough for twelve of the widest letters. Level and HP share the
  next row, with the bar in the dark strip below. Six party marks fit on each rim.
  Sideways each card stands above its creature and the replacement question has a dark
  ground below the player's ring. Upright the player's card goes below the ring and the
  question stands above the list. Tags keep their usual size because five double-sized
  tags in one row would take 508 pixels.
  `tests/test_phone_words.gd` checks five sizes, by keys and by touch.
- Whatever is touched is at least 44 points of the phone high. `FingerSize.least(control,
  usual)` says how many units that is now, and gives the usual height to everybody who
  does not play by touch. A button in a strap that is lower is a `FingerButton`: it looks
  the same and takes a finger a little above and below as well (**Proposal**).
- On a phone the player may not see what the words are about. A feature calls
  `world._camera.show_too(part of the world)` in every step in which it has to be seen,
  and by touch the view goes aside for it, out from under the controls (**Proposal**).
- `InputGuard` lets go of what is held when the window or browser tab loses the
  focus and when a gamepad is unplugged. Without the focus the whole game stands still
  (`get_tree().paused`), also a talk or a battle, and a walking player comes back into
  the pause menu. The start menu has one too, so that the
  game begins with the prompts of the device used there.

## Shaking and flashes

**Shaking and Flashes** is an option of the pause menu and of the settings in the
start menu (`src/game/settings.gd`). The start menu has no room for a sixth entry, so *Sound*,
*Packs* and this one share the page *Settings* there. Off means that the view never shakes, nobody brightens and the
bright middle of a strong hit is left out; poses, recoil and rays stay, so nothing is
lost that a player has to know. Until the player chooses, it follows the system's wish
for less motion, where the system tells. It is kept in `settings.cfg` beside the save and
not in it, because it belongs to the device and not to the story (**Proposal**).
