# Proof

`tests/test_random_walk.gd` plays with random inputs and looks for engine errors, a held
player and saves that do not load again. For a longer look:
`godot --headless --path . --fixed-fps 60 --script res://tests/tools/random_walker.gd -- SEED INPUTS`.

A rule needs a test in `tests/`. A mechanic also needs a picture or recording
from the running game in `design/verification/<name>/`. Tests never use a
player's real save.

## The whole story, played on GitHub

After every push to `main` that changes the game, a
[check](../../../../.github/workflows/story-play.yml) builds the web and the Linux game,
without a sound pack, and lets [the player](../../../../tests/play/README.md) play the whole
story in each, on two of GitHub's machines at the same time. A running play finishes; of the
runs waiting behind it only the newest stays. Look under **Actions**, **Story play**: the
summary of a run says for each build how many of the steps were done, how long the play
took, and which step failed first, with the name of its picture. The artifacts
`story-web` and `story-linux` hold the report, the log and a handful of pictures, for
seven days; the report names more pictures than are kept.

It can be started by hand on any branch, also with a step during which no key arrives,
which has to turn it red:

```sh
gh workflow run story-play.yml --ref BRANCH
gh workflow run story-play.yml --ref BRANCH -f break=heal
```

Those machines have no graphics card and no sound. If a step fails there only because
the machine is slow, the player has to wait for the right thing, not for longer.
