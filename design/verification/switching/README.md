# A change of places

What a player sees when somebody is sent in or called back, from the running game. The rules
are in [Battle rules](../../../docs/book/src/making/battle-rules.md#changing-places). Taken with

```sh
godot --path . --fixed-fps 60 --script res://tests/tools/capture_switching.gd -- design/verification/switching 1280 720
godot --path . --fixed-fps 60 --script res://tests/tools/capture_switching.gd -- design/verification/switching 720 1280
```

Each picture is there twice, `wide-` and `upright-`.

| Picture | What to look for |
| --- | --- |
| `1-will-be-called-back` | Two arrows in the bubble over Clinker, and in words below: "is about to be called back" |
| `2-what-punishes-it` | Undertow says that it hits twice as hard if the opponent is switching out |
| `3-struck-before-it-leaves` | Clinker is still there and takes the blow |
| `4-the-next-comes-in-fresh` | "comes in fresh", and the tag FRESH below the card |
| `5-what-switch-does` | The command says the whole rule before the player chooses |
| `6-a-fresh-friend` | The same tag above the player's card, and Techniques says that the first one hits harder |

`tests/test_switching_screen.gd` holds the words, the tag and the picture in both windows.

## Is it worth it?

