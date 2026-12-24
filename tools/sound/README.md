# Sample sounds

`make_samples.py` asks the ElevenLabs service for sample sounds, so that somebody can
compare them with the present ones by ear. It is run by hand. The game, its tests and
its builds never call the service, and every sound in this repository comes from
[`scripts/make_sounds.py`](../../scripts/make_sounds.py).

```sh
export SOUND_KEY_FILE=/a/private/file        # holds the key of the service, nothing else
tools/sound/make_samples.py plan.json /a/folder/outside --dry-run
tools/sound/make_samples.py plan.json /a/folder/outside --limit 1000
tools/sound/make_samples.py --list /a/folder/outside tools/sound/samples.json
```

The head of the script explains the plan and the options. Lines that follow each other
are asked for with what comes `before` and `after` them, so that they sound like one story. `tests/test_sound_samples.py`
checks it with a fake server.

[`samples.json`](samples.json) lists the first samples: six calls, a strike and two
places, with the prompt, model, settings and date of each file. **None of these files is
in the repository or in the game.** The same prompt gives another sound each time, so
`made.json`, which stays beside the files, also has the hash of each.
