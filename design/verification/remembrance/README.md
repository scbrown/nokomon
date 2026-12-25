# People remember

The same people after different histories: how they are to the player, in the world and in the Field Journal.
The rules and the table are in [People remember](../../../docs/book/src/making/remembrance.md).

The pictures come from the running game at 1280 x 720, without touching a save, into this folder:

```
godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_remembrance.gd -- design/verification/remembrance
```

| Pictures | What they show |
| --- | --- |
| `farms-<history>` | the farmer: silent after the path went through the field, coming over after it was led around, asking for help after a lane, opening the house after the sheaves were carried in |
| `path-<history>` | the orchard keeper: coming over, going aside, silent, coming over after the herd was watched |
| `town-<history>` | the elder: coming over after the water went to the town, on the other side of the street after it went to the pool, coming over after the barrel was filled |
| `fernwood-<history>` | the milliner: silent after the water went to the town, holding something out after it went to the pool, greeting after the tadpoles were carried away |
| `<picture>-says` | what they say then |
| `work-sheaves`, `work-barrel`, `work-puddle` | the work that waits after a decision |
| `journal-empty`, `journal-some`, `journal-full` | *Who knows you* before anybody has spoken, after two people have, and with all four groups |

What the tests hold: `tests/test_remembrance.gd` plays the same meetings after five histories, and
`tests/test_field_journal.gd` measures the fullest page.

The most important ones in one picture:

![People who remember, in ten moments](overview.png)
