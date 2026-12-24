200 battles for each number, with the battle engine (tests/test_encounter_balance.gd).
The parties are at the levels players arrive with, see ../pace/README.md, which also
compares this with the numbers before.

| Party | Player | Rival won, level 5 to 7 | Turns | Guardian won, level 7 to 9 | Turns |
| --- | --- | --- | --- | --- | --- |
| 1 | sensible | 0 % | 4 | 0 % | 4 |
| 2 | sensible | 25 % | 14 | 34 % | 10 |
| 3 | sensible | 74 % | 23 | 71 % | 12 |
| 4 | sensible | 95 % | 25 | 93 % | 11 |
| 3 | heedless | 74 % | 23 | 43 % | 11 |
| 3 | random | 13 % | 19 | 19 % | 14 |

Friends who tend each other are no way around a rest: three creatures, sensible, each
with 40 percent of its HP, then tended by whoever can.

| Three creatures, sensible | Rival won | Turns | Guardian won | Turns |
| --- | --- | --- | --- | --- |
| rested | 74 % | 23 | 71 % | 12 |
| worn | 0 % | 11 | 20 % | 9 |
| tended | 1 % | 12 | 20 % | 9 |
