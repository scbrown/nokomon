# Proof

`tests/test_random_walk.gd` plays with random inputs and looks for engine errors, a held
player and saves that do not load again. For a longer look:
`godot --headless --path . --fixed-fps 60 --script res://tests/tools/random_walker.gd -- SEED INPUTS`.

A rule needs a test in `tests/`. A mechanic also needs a picture or recording
from the running game in `design/verification/<name>/`. Tests never use a
player's real save.
