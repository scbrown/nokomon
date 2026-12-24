# The first playable prototype, played from start to finish

**Does every line of "First playable prototype" in [VISION.md](../../../VISION.md) work in
one play from a new game to the end, in the web build and in the Linux build?** **Yes, all twelve do.**

Both builds were made from commit `c3f1a21fc5cbd78863349cdf7973f49923684fb6` and played by
`tests/play/play_story.py`, which only presses keys: it sets no fact, moves nobody and
changes no save. How it works: [`tests/play/README.md`](../../../tests/play/README.md).

| | Linux | Web | Web, upright, fingers alone |
| --- | --- | --- | --- |
| Steps done | 37 of 37 | 37 of 37 | 37 of 37 |
| Battles, lost | 17, 0 | 17, 0 | 17, 0 |
| Time in the game | 36 minutes | 36 minutes | 37 minutes |
| Engine errors and warnings | none | none | none |
| Text cut off, or somebody answers without a mark | never | never | never |

[report.md](report.md) has every step of both plays with time, battles, levels and hint,
and [touch.md](touch.md) those of the play with fingers.

## Every line of the prototype

The number is the step in the play, of 37.

| Line of the vision | Where in the play | Web | Linux | Works |
| --- | --- | --- | --- | --- |
| One settlement with a working clinic | 3, 11. Brassleaf from the start; the doctor puts the hurt party into the nests | [town_before](web/town_before.png) [heal-doctor](web/heal-doctor.png) | [town_before](linux/town_before.png) [heal-doctor](linux/heal-doctor.png) | yes |
| One nearby biome | 13, 18. Fernwood: the pool, the ferns, the dark Hollow | [glow-learned](web/glow-learned.png) | [glow-learned](linux/glow-learned.png) | yes |
| Approximately six battle-capable creatures | 20. Seven kinds were met in battle or are friends by then | [six_species](web/six_species.png) | [six_species](linux/six_species.png) | yes |
| A representative subset of the initial affinities | 15, 20. Fire, Ghost, Bug, Plant, Earth and Water; each technique names its own | [four_moves-techniques](web/four_moves-techniques.png) | [four_moves-techniques](linux/four_moves-techniques.png) | yes |
| A party of up to six, with one active creature at a time | 19. Six friends; one of them is in the battle | [full_party](web/full_party.png) [corin-begins](web/corin-begins.png) | [full_party](linux/full_party.png) [corin-begins](linux/corin-begins.png) | yes |
| Four-move battles, including Instincts and creature-based healing | 15. Three techniques and an Instinct; Mossling recovers by itself | [four_moves-techniques](web/four_moves-techniques.png) [four_moves-healing](web/four_moves-healing.png) | [four_moves-techniques](linux/four_moves-techniques.png) [four_moves-healing](linux/four_moves-healing.png) | yes |
| One meaningful non-battle recruitment encounter | 13, 14. Free the choked pool, and Brackenewt comes along | [pool_before-free](web/pool_before-free.png) [brackenewt](web/brackenewt.png) | [pool_before-free](linux/pool_before-free.png) [brackenewt](linux/brackenewt.png) | yes |
| The named familiar and one permanently unlocked adaptation | 2, 18, 26. It gets its name at the locomotive, learns to glow in the ferns, and lights the Hollow | [familiar-naming](web/familiar-naming.png) [hollow](web/hollow.png) | [familiar-naming](linux/familiar-naming.png) [hollow](linux/hollow.png) | yes |
| Creature naming and a small set of head or neck cosmetics | 5, 6. Mossling becomes Tuffet, with goggles and a neckerchief | [name_friend](web/name_friend.png) [dress-neck](web/dress-neck.png) | [name_friend](linux/name_friend.png) [dress-neck](linux/dress-neck.png) | yes |
| One rival battle and one guardian encounter | 25, 27. Corin Vale at the edge of town, Antlermoth in the Hollow | [corin-begins](web/corin-begins.png) [antlermoth-begins](web/antlermoth-begins.png) | [corin-begins](linux/corin-begins.png) [antlermoth-begins](linux/antlermoth-begins.png) | yes |
| One decision that visibly affects both the settlement and its ecosystem | 28, 29, 30. The water goes to the town: the wheel turns, the garden is green, the pool is dry | [town_after](web/town_after.png) [pool_after](web/pool_after.png) | [town_after](linux/town_after.png) [pool_after](linux/pool_after.png) | yes |
| Desktop and browser builds | 22, 34. Both play the same story, and both open it again after closing | [reopened](web/reopened.png) [kept-world](web/kept-world.png) | [reopened](linux/reopened.png) [kept-world](linux/kept-world.png) | yes |

The decision is played both ways: after the end the player goes back to the sluice in a
copy of the save and gives the water to the pool ([the town then](web/town_other.png),
[the pool](web/pool_other.png)).

## Closing the game

| | What was done | What was missing after opening it again |
| --- | --- | --- |
| In the middle, after step 21 | The window or the tab was closed on a walk, without saving and without a menu ([before](web/walk_on.png), [after](web/reopened.png)) | Linux: 0 units and 0 s of the walk. Web: 0 units and 0 s of the walk. Nothing else. |
| At the end, step 33 | "Save and Go to the Start Menu" ([picture](web/save-start-menu.png)), then closed | Nothing: party, satchel, journal, facts, place and time are the same ([the world](web/kept-world.png), [the party](web/kept-party.png)) |

Everything that happens was saved at once before, but a walk was not: whoever closed the
game lost the way and the time since the last event. Now a walk is saved where the player
stops, every ten seconds, and when the window closes.

**What can still be lost:** a browser says nothing when a tab is closed, so somebody who
closes it while still walking loses up to ten seconds of that walk. In the web play the tab
is closed only once the browser has put the last save away, which takes it a moment.

## Played again in the browser, up to the last word

What the game says while its tab is closed was not looked at in the play above. It is now, so
the web build of commit `7dda2fc620f2` was played once more from a new game to the end, with
keys. **The engine reported no error and no warning, not while playing and none of the times
that the tab was closed.** 73 of 74 steps are done, in 71 minutes of play and 20 battles, none
of them lost. [web-report.md](web-report.md) has every step.

The one that is not done is no fault of the game. It rained when the player asked at the mill
what the water has changed, so the mill keeper spoke
[from behind the door](web-again/town_after-words.png), first of the rain. The player reads only
the first line and took that for the answer. It has to read on.

## With fingers, upright

The web build in a window of 390 x 800, with touch events and nothing else. Asked for were
the first friend, the clinic and one battle won; it played the whole story.

| Naming the familiar | The first friend | The clinic | A battle |
| --- | --- | --- | --- |
| ![The board with the letters](touch/familiar-naming.png) | ![Mossling, large above its words](touch/name_friend.png) | ![The room of the clinic](touch/clinic_room-room.png) | ![The techniques of Mossling](touch/four_moves-techniques.png) |

## Repaired on the way

1. **A walk was lost** when the game was closed, as told above.
2. **The start menu said "Brassleaf"** for a save at the farms. It says
   ["The Farms"](web/save-start-menu.png).
3. **"You have won the battle." came back** after the next talk, long after it had been
   read. What was seen for two seconds stays away now; a hint still comes back.
4. **The upright party** had a large, almost empty paper beside the moves. The chosen
   friend [stands there, large](../any-window/party-390x800.png), above its words.
5. **The upright party did not fit** at 360 x 640 when the words about a friend were long.
   The line with the keys gives way there.
6. **BACK hung over the edge** of the strap in the upright party.

## Left alone, most important first

Seen by looking at the pictures as somebody who does not know the game. All but number 3 are
settled since then: [room for words, pictures and people](../room/README.md).

1. **By touch, buttons cover words in the world.** "It cannot move the stone. It looks at
   you." at the burrow lies partly under the ring and the satchel
   ([picture](touch/rain.png)). The automatic player did not notice: it looks for text
   that is cut off, not for text that is covered. *Proposal:* such words move up until they
   are clear of the buttons, and the player looks for covered text, too.
2. **An outfit is hard to see.** Mossling wears [both things](web/dress-neck.png), but the
   neckerchief is green on green, and the goggles are a few pixels between its leaves.
   *Proposal:* show the friend large in the outfit list as well, where half of the side is
   empty, and give the first neckerchief a warm color.
3. **Nobody goes in at night or in the rain.** The people of Brassleaf stand where they
   stood at noon ([night](web/night.png), [rain](web/rain.png)). *Proposal:* some of them go
   inside after dark, and the lit windows tell where they are.
4. **The player covers whom they talk to.** Of Corin only the head shows
   ([picture](web/corin-meeting.png)). *Proposal:* stop the player a few pixels further away.
5. **An upright page of the journal** is half empty ([picture](touch/journal.png)), and so
   are the lists of the satchel. *Proposal:* larger pictures there, too.
6. **At 360 x 640 there is no room for the large friend**, and the words stand low on their
   paper. *Proposal:* fold the empty places of the party away.
7. **In the closing scene at the pool** a strip of bare ground shows below the talk
   ([picture](web/decide_other-closing-the-pool.png)). *Proposal:* paint the ground a little
   further down.

## What this does not tell

- The player is a program. It does not say whether the story is fun, clear or too hard.
- It did not go to the new places beside the story: the icehouse, the tracks and the glade
  have tests and pages of their own.
- Touch was a browser without a screen, not a phone in a hand. Nobody listened to the
  sound. Neither Firefox nor Safari was tried. The Windows build was played later, and has
  [a page of its own](windows.md).

## Earlier plays

- [first.md](first.md): the first play, and what felt wrong in it
- [after/](after/README.md): played again with new hints and balance
- [broken-step/report.md](broken-step/report.md): one step broken on purpose, which has to
  be reported as failed
