200 battles for each number, with the battle engine (tests/test_encounter_balance.gd).

One defense stage up takes off a third of the damage (now):

| Party, level 6 to 8 | Player | Rival won | Turns | Guardian won | Turns |
| --- | --- | --- | --- | --- | --- |
| 1 | sensible | 0 % | 5 | 0 % | 4 |
| 2 | sensible | 34 % | 15 | 44 % | 9 |
| 3 | sensible | 89 % | 24 | 89 % | 10 |
| 4 | sensible | 100 % | 28 | 100 % | 10 |
| 3 | heedless | 89 % | 24 | 76 % | 9 |
| 3 | random | 15 % | 20 | 55 % | 15 |

The same creatures with the earlier rule, where the stage scaled the statistic:

| Party, level 6 to 8 | Player | Rival won | Turns | Guardian won | Turns |
| --- | --- | --- | --- | --- | --- |
| 1 | sensible | 0 % | 5 | 0 % | 4 |
| 2 | sensible | 53 % | 20 | 55 % | 9 |
| 3 | sensible | 95 % | 27 | 95 % | 10 |
| 4 | sensible | 100 % | 29 | 100 % | 10 |
| 3 | heedless | 95 % | 27 | 87 % | 9 |
| 3 | random | 23 % | 27 | 64 % | 16 |
