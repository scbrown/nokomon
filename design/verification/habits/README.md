# Habits

What everybody at the farms does with the hour and the rain, what the familiar does by itself since
each decision, and what three people think of it. The rules are in
[Time and weather](../../../docs/book/src/making/time-and-weather.md)
and [Features of the world](../../../docs/book/src/making/features.md#what-a-decision-leaves-with-the-familiar).

The pictures come from the running game at 1280 x 720, into this folder:

```
godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_habits.gd -- design/verification/habits
```

| Pictures | What they show |
| --- | --- |
| `<species>-noon`, `-dusk`, `-night`, `-rain` | Sparchin, Levinback, Lambcap, Ringram, Galewit and Hodmadross at that time, with nobody near |
| `familiar-stream`, `familiar-pool` | after the water |
| `familiar-gateway`, `familiar-stakes`, `familiar-lane` | after the old path |
| `talk-<person>-3`, `talk-<person>-8` | the elder, the child and the porter, once the familiar has learned three things and all eight |

What the tests hold: `tests/test_farm_hours.gd`, `tests/test_habits.gd` and `tests/test_wondering.gd`.
