# Sample sounds

`make_samples.py` asks the ElevenLabs service for sample sounds, so that somebody can
compare them with the present ones by ear. It is run by hand. The game, its tests and
its builds never call the service, and every sound in this repository comes from
[`scripts/make_sounds.py`](../../scripts/make_sounds.py).

```sh
export SOUND_KEY_FILE=/a/private/file        # holds the key of the service, nothing else
tools/sound/make_samples.py plan.json /a/folder/outside --dry-run
tools/sound/make_samples.py plan.json /a/folder/outside --limit 1000
tools/sound/make_samples.py --list /a/folder/outside /another tools/sound/samples.json
```

The head of the script explains the plan and the options. Lines that follow each other
are asked for with what comes `before` and `after` them, so that they sound like one story. `tests/test_sound_samples.py`
checks it with a fake server.

[`samples.json`](samples.json) lists the first samples: six calls, a strike and two
places, with the prompt, model, settings and date of each file.
[`remaining.json`](remaining.json) lists those for the rest of the game: twelve calls, ten
strikes, five sounds of a battle, eleven of the world, fourteen places and the murmur of
a talk. **None of these files is
in the repository or in the game.** The same prompt gives another sound each time, so
`made.json`, which stays beside the files, also has the hash of each.

[`new_pieces.json`](new_pieces.json) is a plan, and **nothing has been asked for with it yet**:
the twenty sounds of the newer pieces of the world, such as the dog, those who once were and the
moss on the fen. `length` is how long the game's own sound is, `heard` says in one sentence what
is heard, and `prompt` is that sentence and how it should be recorded. `seconds` is what the
service is asked for, at least half a second. `calls/tarrier` is in no list yet.

Fifteen sounds of the game have no sample and keep their own:

- **What is a melody today,** because the service makes no music for this game:
  `music/start`, `music/ending`, `battle/evolve`, `battle/exp`, `battle/friend`,
  `battle/heal`, `battle/level`, `battle/spent`, `world/clinic`, `world/evening`,
  `world/glow`, `world/landmark` and `world/morning`.
- **A short click of a menu:** `menu/choose` and `menu/confirm`. They last 0.08 and 0.19
  seconds, and the service makes nothing shorter than half a second.
