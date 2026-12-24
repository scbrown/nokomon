# The whole story again, with hints that lead to a ready party

`tests/play/play_story.py` played both builds in three ways. Linux and web gave the same
battles, levels and minutes each time, so one column stands for both.

- [all.md](all.md): every step of the story, with sensible choices
- [hints.md](hints.md): nowhere but where the hint leads, with sensible choices
- [badly.md](badly.md): the same, but strikes with anything and heals only when the hint
  speaks of the clinic

**Before** is the [old report](../first-report.md). **Between** is `main` after the change to
wild levels and EXP, played again before this work began. The 29th step, the Field
Journal, came from `main` meanwhile, as did poses in battle that save a few seconds.

## Every step of the story

| | Before | Between | Now |
| --- | --- | --- | --- |
| Steps done, in each build | 28 of 28 | 28 of 28 | 29 of 29 |
| Battles, lost | 20, 0 | 17, 0 | 17, 0 |
| Minutes of play | 28 | 26 | 25 |
| Battles until the first evolution | 13 | 12 | 12 |
| Mossling against Mossling, both at level 4 | 16 turns, 118 s | 16 turns, 118 s | 7 turns, 47 s |
| Corin, against six | 28 turns | 20 turns, 126 s, three creatures | 23 turns, 139 s, four creatures |

Levels in the order Mossling, Ampust, Brackenewt, Cindervole, Srmimilghel, Gloamoth:

| After the step | Before | Between | Now |
| --- | --- | --- | --- |
| Own techniques and an Instinct | 4 5 4 | 5 6 6 | 4 6 6 |
| Learn a move | 6 6 5 | 6 7 7 | 6 7 7 |
| Evolve a creature | 8 7 7 | 7 8 8 | 7 8 8 |
| Six friends, before Corin | 8 7 7 4 4 4 | 8 8 9 6 6 7 | 8 9 9 6 6 7 |
| Corin | 8 7 9 5 6 5 | 10 9 10 7 7 8 | 10 10 10 8 7 8 |
| Antlermoth | 10 8 9 6 7 6 | 10 10 11 8 8 9 | 10 11 11 9 8 9 |

## Only where the hint leads

Before, the hint led to Corin at levels 5, 4 and 4. That was lost three times and won
after 12 more battles (finding 1 of the old report).

| | With sense | Badly |
| --- | --- | --- |
| Steps done, in each build | 14 of 14 | 14 of 14 |
| Battles, lost | 11, 0 | 19, 0 |
| Minutes of play | 12 | 22 |
| Corin: after how many battles, levels then | 6: 7 5 6 5 4 | 7: 7 5 6 5 5 |
| Corin: result, turns | won at the first try, 14 | won at the first try, 29 |
| Antlermoth: after how many battles, levels then | 10: 9 7 7 7 7 | 18: 9 6 9 8 10 |
| Antlermoth: result, turns | won at the first try, 15 | won at the first try, 14 |

Levels in the order Ampust, Mossling, Brackenewt, Cindervole, Srmimilghel. These minutes
are short because the player reads nothing twice and never looks for the way.

`test_route_balance.gd` follows the hints on 30 routes for each kind of player:

| Player | At the end | Wild battles before Corin | Corin at the first try | Antlermoth at the first try | All battles |
| --- | --- | --- | --- | --- | --- |
| sensible | 30 | 7 | 30 | 30 | 12 |
| never changes places | 30 | 6 | 30 | 30 | 11 |
| strikes with anything | 30 | 9 | 29 | 27 | 15 |

## The findings of the old report

1. **Hints too early: settled.** `Readiness` works out from HP, statistics, techniques and
   affinities how an exchange of blows would end. Until that looks good the hint leads to
   [friends](words/1-hint-friends.png), to [practice](words/2-hint-practice.png) or to the
   [clinic](words/3-hint-rest.png). Corin says that [he would wait](words/5-corin-would-wait.png)
   and [how many friends like these would be enough](words/9-corin-how-many.png), or that they
   have to grow stronger, or that [they look tired](words/4-corin-tired.png), and [asks all the same](words/7-corin-still-asks.png).
   At Antlermoth [the familiar shows it](words/8-familiar-would-wait.png). Nobody with two
   fit creatures is turned away. In 400 battles for the test, parties called ready won 135
   of 147 while striking with anything, the others 53 of 253.
2. **Wild creatures run out: was settled** by the levels by place. Others come after them.
3. **Friends beat training: settled now.** Six who had only just joined still beat Corin in
   nine of ten first tries. Against six he now brings [a fourth creature](words/6-corin-against-six.png):
   4 of 30, and 24 of 30 after four more battles.
4. **Long training for the first evolution: was settled** as far as it goes: level 7
   instead of 8, after 12 battles instead of 13, against levels that rise by place.
5. **Mossling against Mossling: settled now.** Wild creatures no longer recover in battle.
   With sensible choices it takes at most 6 turns in the test, up to 20 before. The player
   of the builds healed three times in a row, for almost nothing; it no longer does. That
   is a part of the 7 turns above: with the old habit it was 8.
6. **The line with the keys** was not part of this work.
7. **The back door of the clinic: settled.** It answers the key where one comes in.
   `test_clinic_inside.gd` asks that of every door.

## Good to know

- Those who strike with anything take a little longer than before: the slowest tenth
  needs an estimated 92 minutes instead of 80, because of Corin's fourth creature. The
  test allows them 100; for sensible players the limit stays at 90.
- Corin stands where a curious Mossling comes to meet the player. With both in reach the
  key talks to him. The player of the builds steps aside then, as a person would.
