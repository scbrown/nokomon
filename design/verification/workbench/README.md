# The workbench for creatures

From the running scene, 1280 x 720. How it is used:
[`docs/design/new-creature.md`](../../../docs/design/new-creature.md).

| Picture | What it shows |
| --- | --- |
| [looks](frazel-looks.png), [outfits](frazel-outfits.png), [numbers](frazel-numbers.png), [moves](frazel-moves.png), [battle](frazel-battle.png) | Frazel, pixel art with a key frame for each pose |
| [looks](ampust-looks.png), [outfits](ampust-outfits.png), [numbers](ampust-numbers.png), [moves](ampust-moves.png), [battle](ampust-battle.png) | Ampust, drawn by hand: its one picture is moved for the poses |
| [with an error](with-an-error.png) | Mossling without its picture for being hit, and with a move that does not exist |
| [1](new-1-form.png), [2](new-2-what-is-missing.png), [3](new-3-against-whom.png), [4](new-4-battle.png) | a new creature: the form, what is still missing, against whom, and its first battle |

![Frazel](frazel-looks.png)
![Ampust](ampust-outfits.png)
![With an error](with-an-error.png)

```sh
godot --path . --resolution 1280x720 --script res://tests/tools/capture_workbench.gd -- <folder>
```

`test_workbench.gd` makes a creature in a temporary folder, checks it and battles with it,
and opens every page for everybody. `test_export_presets.gd` and `test_content_export.gd`
hold that the workbench is not in the exported game.
