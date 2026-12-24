# Seeing yourself, the keys and the end

Pictures from the running game for the findings 8, 9, 11 and 17 of
[a first play](../first-play/README.md).

| Picture | What to look for |
| --- | --- |
| [signpost](signpost.png), [tree](tree.png) | The player stands behind something tall, which is see-through for as long as that lasts. The same holds for a creature behind it. |
| [mark](mark.png) | The small gold mark over Corin: he would answer the interact key now, one step before the player touches him |
| [windmill](windmill.png), [farmer](farmer.png), [oak](oak.png) | The same at the farms. The mark hangs in the crack of the oak. |
| [pause](pause.png) | All keys on their dark plate. In the world the same line names only what has not been used yet, and is gone in the end. |
| [the familiar](pool-familiar.png), [Corin](pool-corin.png) | At the sluice: Corin has walked in, and the familiar runs along the wet stones |
| [Brassleaf](pool-brassleaf.png), [the pool](pool-pool.png), [the pool gone dry](town-pool.png) | The closing scene. Whoever sits on the bank is clear of the words. |
| [`upright/`](upright/pool-pool.png) | The same scenes at 390 x 800, and the thanks to the party |

`tests/test_seeing.gd` stands the player behind every tall thing of the world and looks
whether enough of them can be seen, asks for the mark and the answer from several sides, and
follows the talk at the sluice. Made with

    godot --path . --fixed-fps 60 --script res://tests/tools/capture_seeing.gd -- <folder> [width height]
