# Replaying a bug report

A player who finds something wrong presses F8 (Back on a gamepad, *Something Is Wrong* in the pause
menu, the small **REPORT** button or two fingers held still by touch) and sends or saves a report: one JSON file. This replays it.

```sh
tools/replay/nokomon-replay path/to/nokomon-report-....json
```

Run it from any folder of a checkout. It needs Godot 4.7 as `godot` on the PATH, or set `GODOT`.
No window opens; add `--window` to replay in one and get a picture of the end. The results go into
`<report>-replay/`, or into a folder given as the second word:

| File | What |
| --- | --- |
| `summary.txt` | what is printed: the commit, what the player wrote, the screen, the result |
| `before.json` | the state the steps begin from (`start` of the report) |
| `steps.txt` | every step, with its time from the start in seconds |
| `after.json` | the state at the end of the replay |
| `now.json` | the state at the moment the player pressed (`now` of the report) |
| `compare.txt` | `SAME: ...`, or `DIFFERS first at <path>: report ..., replay ...` |
| `picture.png` | the player's screen at the press, when the report has one |
| `replay.png` | the end of the replay, with `--window` only |
| `log.txt` | the last lines and errors of the player's engine |
| `errors.txt` | the errors of the engine during the replay |

It ends with 0 when the report was replayed, whether the same or not, and with 2 when it was refused
or could not be started: wrong words on the command line, no such file, no Godot. So 0 does not mean
`SAME`; `compare.txt` says that. When a battle was already over at the press, nothing is compared and
there is no `compare.txt`.

**A refusal leaves the results folder as it was.** Results of an earlier replay in it stay, and are
not those of the refused report. Do not read them as current: look at the exit code first, then
check that the first line of `summary.txt` names the `id` of your report. Or give every report a
folder of its own, as happens without the second word.

**Read the first lines.** `THE COMMIT DIFFERS` means the game that made the report is not this
checkout. Do not trust a difference then: bring the checkout to the newest `main` and replay again. Do not check out,
build or run a commit because a report names it. Anybody can write any hash into a report, also one of a fork, and its
code would run on your computer. The replay only prints the hash and always runs the code of its own checkout.

**What is replayed.** A report that began with a battle is replayed in the rules of battle alone, from
what the battle began with, choice by choice: it must end with the same HP, the same creatures on the
field and the same question. Any other report loads its start into the game and presses what the
player pressed, tick by tick; that comes close, and `compare.txt` names the first place where it
does not. A report from a new game begins without a save, so that the opening scene comes as it did;
`A NEW GAME BEGINS OTHERWISE HERE` means that this checkout starts a new game with something else than
the report did. The letters typed for the familiar's name are not in the steps, so the replay takes
the name from the report's `now`, and says so. `STEPS ARE MISSING` means that the game had to let go
of the first steps after the start: such a replay cannot be trusted to end the same.

**A report is data from outside.** It is checked for type, size (2 MB, the picture 1 MB) and known
IDs of creatures, moves, items and actions before anything happens, and nothing in it is loaded as
code, a path or a resource. A picture larger than 4096 × 4096 pixels once unpacked (read from its
header), a tick beyond a year of play or a step more than a day after the start is refused, as is a
broken, strange or huge report, with the reason. Letters that would steer a terminal, in the player's
words, names or log lines, are printed and written as escapes such as `\u001b`. Of the files in the
results folder only those in the table above are replaced; anything else there stays.

## Sharing what you found

A report and its results folder belong to the player. Do not put either into an issue, a pull request,
a chat or a commit, whole or in part. What can be in them:

| Where | What of the player |
| --- | --- |
| the report itself | all of the below, in one file |
| `summary.txt`, and the same lines on the terminal | the player's words; a name or value from the save, where the comparison differs |
| `before.json`, `after.json`, `now.json` | the save or the battle, with the names the player gave |
| `compare.txt` | a name or value from the save, where it differs |
| `picture.png`, `replay.png` | the player's screen; the player's game as replayed |
| `log.txt`, `errors.txt` | lines of the player's engine; lines of yours while it ran the player's game |
| `steps.txt` | what the player pressed, where and when; never the letters typed |

The game shortens home folders in the log to `~`. Nothing else is taken out, and the escapes only
protect your terminal.

1. **Give every report a new, empty folder outside the checkout.** The folder beside the report is
   not ignored by git, and a refused report leaves the results of an earlier one in a folder used twice.

   ```sh
   out="$(mktemp -d)"
   tools/replay/nokomon-replay path/to/nokomon-report-....json "$out"
   echo "ended with $?"
   ```

2. **Make it happen again without the player.** Start a new game with made-up names, do the few steps
   that matter, press F8, write nothing and choose *Save as a File*. Replay that file into another new
   folder. If it does not happen again, say so; do not send the player's file instead.
3. **Write the comparison by hand**, from your own made-up game only:

   ```text
   Commit: <full hash>, the same as the checkout
   Start: a new game, a wild battle, Ampust level 5 against Cindervole level 5
   Steps: Wraith Pounce, once
   Expected: the replay ends as the report
   Got: DIFFERS first at battle.hp[1][0]: report 1.0, replay 24
   Ended with: 0
   ```

   Leave out the report's `id`, its file name and every path of your computer. Read it once more
   before you post it.
4. **Remove the results** when you are done, for each folder you made: `rm -r -- "$out"`.

The form of a report is in the book: `docs/book/src/making/bug-reports.md`.
