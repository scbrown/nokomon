# Back to Fernwood for half an hour

All three parties cleared the pool and learned to glow. **The orange clue worked.**
The bigger interruption on the phone was leaving a fight while trying to read on.
The [diary](diary.md) records the route, including the night passage.

| Input | At about 30 minutes | Compared with the [first diary](../half-hour-new/diary.md) |
| --- | --- | --- |
| Keys | Six friends. Accepted Corin’s challenge and heard about the well. | At minute 27 the first player was still looking for the sooty one. By then I had found and fed it. |
| Virtual pad | Four friends. Lost to Corin, then Mossbarrow. Back outside after healing, still asked to feed Mossbarrow. | At minute 15 both had lost to Corin. I was at the pool with three friends. The earlier run ended at the journal. |
| Emulated touch | Five friends. Recruited Cindervole and asked to practice. | At minute 18 I was naming the newt. The earlier run ended trying to clear the brush. |

The clocks ran together. I alternated inputs and reused discoveries. Only the
first diary's keyboard run approached half an hour. The extra minutes on pad
and touch matter, so the end counts alone cannot measure the repairs.

## What became of the [twelve earlier observations](../half-hour-new/README.md)?

“Clear” means the old obstacle was absent on the route tried. “Open” means I
did not exercise the relevant case. These are observations of the public preview.

| Row | Result | Evidence | On main, 1 January 2027 |
| --- | --- | --- | --- |
| 1 | Clear | Orange and west of the pool both matched the picture. Keys and touch found and recruited it. Pad already had it and got a different goal. | Repaired (#158), held by `test_story_guide.gd` |
| 2 | Improved | Final lines said Close on all three devices. I could still reopen the reeds and the log, but knew when I was leaving dialogue. | Repaired (#163): CLOSE on the last line, held by `test_dialogue_box.gd`, and the press after it begins nothing, held by `test_press_meant.gd` |
| 3 | Improved | All three cleared the stump. Even out of order it answered with the log clue on pad. I used the east bank for completion each time, so cannot certify the old south and west positions. | Repaired (#163): the test in `test_press_meant.gd` tries the snags from every bank |
| 4 | Improved | Goals faded and journal notices took the line. The pool prompt reappeared on pad and Pause reliably gave the current task. I did not reload a save. | Repaired (#158), also after Continue, held by `test_goal_comes_back.gd` |
| 5 | Open | No trip to the extreme south edge or behind the old trunk. I did briefly lose sight of myself under creatures by the pool. | Repaired (#160) at the lower edge and behind tall things, held by `test_always_seen.gd`. **Still there:** out of sight behind a creature, see 6 below |
| 6 | Clear on route | Going into the plants north of the water and waiting worked three times without a battle interrupting the lesson. I did not measure the outer edge. | Repaired (#158), also a step outside the ferns, held by `test_familiar.gd` |
| 7 | Still present in part | D replaced Wick and F replaced the map creature’s name on keys. These were subsequent inputs. No evidence of a single event being processed twice. Touch kept the suggested names. | Repaired (#179), see repair 3 below |
| 8 | Clear on touch | The hand got Mossling immediately. Keys got Corin first when standing against him and reached Mossling one step later. No repeated refusal test. | Repaired (#163): the nearer one answers, held by `test_press_meant.gd` |
| 9 | Clear | The opening named Ampust before the first experience award. | Repaired (#158), held by `test_familiar.gd` |
| 10 | Open | I found the journal in the satchel late on pad. I never found Ask or read its answer during play. Pause did the job. | The answer is repaired (#158): it is the goal itself, held by `test_asking.gd`. That Ask lies inside the journal is a matter of taste, for the owner of the game |
| 11 | Improved | Phone dialogue was large and wrapped comfortably. The right buttons still lay over the pool when approaching from the west. The goal was hard to read as it faded at night. | The size of the words and the see-through buttons are repaired (#160), held by `test_phone_words.gd`. **Still there:** the faint goal at night, see 5 below |
| 12 | Mixed | Three naming layouts remain. I could read the move comparison and replace a move deliberately. I did not test holding F through that exact choice or the earlier doctor line. | Passing over the move choice is repaired (#163), held by `test_progress.gd`. Three ways to give a name are a matter of taste, for the owner of the game |

## Repairs to try, in priority order

The last column says what is true on main at `da55d086`, on 1 January 2027. The preview
that was played is older. Each test named here passed on that commit; the pictures and
times were made one commit earlier, which differs only in the workshop tool, with
made-up saves.

| | What to repair | On main, 1 January 2027 |
| --- | --- | --- |
| 1 | **Keep the next tap from ending a fight.** At 844 × 390, advance battle text at the lower-right TAP arrow, then tap there again as actions return. Around (663, 345) I got “You withdrew safely.” This happened against Mossling, Mossbarrow and Cindervole. The orange one then refused an immediate rematch. Move Withdraw away from the arrow or ask for confirmation. Check that repeated taps there leave the battle open and deliberate withdrawal works. | **Still there, in part.** Since #177 a tap in the first quarter of a second after the commands appear does nothing, held by `test_battle_screen.gd`. The next one withdraws. I tapped there once every 0.1, 0.2, 0.3, 0.4, 0.5, 0.7, 1 and 1.5 seconds: all eight battles ended in “You withdrew safely.” After the first battle of a game, [the arrow lies inside the place of Withdraw](withdraw-under-the-tap.png). |
| 2 | **Give a useful next step after a failed offer.** With four friends after glow, the guide sent me to Mossbarrow. The encounter warned it was too strong. Two offers cost two food and both said it meant to stay. After defeat the goal sent me straight back to a resting creature. Explain when to try again or suggest practice while it rests. Check the goal at the clinic and on return. I did not establish that recruitment is impossible. | **Still there, in part.** Pause is repaired (#178), held by `test_wild_creatures.gd`: it names Srmimilghel, which was meant, and says to practice while it rests. The line at the top, the satchel and the answer in the journal still say “Tire the wide one in the clearing”, at the clinic and [beside the sleeper](goal-while-it-rests.png). Mossbarrow is wide too. That a refused offer costs food was kept on purpose. |
| 3 | **Protect the suggested name across transitions.** Try F then D after the opening and F twice across a move replacement followed by naming. Give typing a clear starting point and a way to restore the suggestion. Check that deliberate names starting with either letter still work. | **Repaired** (#179): the suggestion stays until Backspace or a picked letter, and can be restored. Held by `test_naming_box.gd`, `test_dialogue_box.gd` and, across a move replacement, `test_progress.gd`. |
| 4 | **Distinguish the problem button from a quest marker.** I tapped “!” for directions. Use a bug symbol or a short label and point to Pause for the current goal. Keep the problem form easy to leave without saving. | **Repaired** (#227): the button says REPORT, and Back leaves nothing behind. Held by `test_bug_report.gd`. Nothing points to Pause for the goal: a matter of taste, for the owner of the game. |
| 5 | **Keep the goal readable on a phone at night.** From row 11: the goal was hard to read as it faded at night. | **Still there.** The line turns to about a third of its strength while a creature or the player is under it, so that they can be seen. At 844 × 390 by night [the words can hardly be read](goal-at-night.png). No test asks for it. |
| 6 | **Show the player behind a wide creature.** From row 5: I briefly lost sight of myself under creatures by the pool. | **Still there.** Trees and houses turn see-through over the player, creatures do not. North of Mossbarrow, in the rain south of the pool, [only the mark over the player’s head is left](behind-mossbarrow.png). `test_always_seen.gd` tries tall things only. |

The first, second and fourth findings are additions to the earlier list.
The third is a narrower repeat of row 7. The fifth and sixth stood in the table
above and have lines of their own since the check on main. No game files changed.
