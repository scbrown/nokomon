# What the newer pieces sound like

**Nobody has listened to these sounds.** They were written and checked by an agent that cannot
hear. The numbers show that each event has its own sound, that none clips, and that they are
short, quiet and differ from each other. Whether they are pleasant, whether a dog sounds like a
dog and whether they fit 1900, a person has to judge.

| File | What it shows |
| --- | --- |
| [`table.md`](table.md) | each event, its sound before and now, seconds, loudness, and the sound that is most like it |
| [`waves.png`](waves.png) | the wave form of each, all on one scale of time and loudness |

![The wave forms of all twenty](waves.png)

## Before

The newer pieces had borrowed their sounds. By the code and by the page of the design:

- **`world/snag`,** a branch pulled out of the pool, was also a boulder that rolls, a tree that
  falls, a log that comes apart and a stone that leaves a ditch.
- **`world/herd`** was also somebody who once was, and only the first time. After that they came
  and went without a sound.
- **`world/landmark`** was also the seventh stone. **`strikes/air`** was also every jump of the
  familiar, whether the wind had it or not. **`calls/drovewyrm`** was also the whole old row.
- **Nothing at all** was heard of a push that does not move, of the moss, of the turns in the
  lesson, of a question and an answer of an old one, of the line under the boots, and of the dog
  apart from its call. That the familiar has learned to listen was silent as well; it now has the
  sound of its other skills.

## Now

- **Twenty sounds,** 0.24 to 1.60 seconds, -20 to -27 dB in their loudest 50 ms. All files in
  `assets/sound/` together grow from 2.70 to 3.28 MB. The limit is 6.2 MB.
- **Apart from each other:** `table.md` names for each the one most like it. The closest are the
  two of the crown, 5.5, and they are a pair. Of the sounds that were there before, the two of the
  water decision are 3.3 apart.
- **Pairs go opposite ways:** `tests/test_sounds.py` measures that what comes rises in pitch and
  what goes sinks, for the spirits, the moss, the crown and the jump.
- **Played by their event:** `test_tarrier`, `test_spirits`, `test_fen`, `test_moving`,
  `test_listening` and `test_gliding` play the events and follow what `Sound` begins. They also
  look for the wrong one of a pair.

## Still shared

These have one sound for several things, and were left as they are:

- `world/snag`: a branch in the pool, stones out of the burrow and the tunnel, what is laid or
  moved on the old path, and, higher, a splash.
- `battle/friend`: a new friend, and a new skill of the familiar.
- `world/pool_free`: the pool, and clear water at the slag heap.
- `world/landmark`: every landmark at the farms.

Made with `python3 tests/tools/measure_new_sounds.py`.
