# One lettering and one kind of frame

Every screen that shows words, at [1280 x 720](1280x720) and at [640 x 360](640x360).
In each picture the left half is before and the right half is after. They are the real
size, so look at them at 100 %.

| Pictures | What to look for |
| --- | --- |
| 01, 60, 61 | Start menu |
| 02, 10 to 15 | Dialogue: the frame of the party screen, and portraits of the doctor, the mill keeper, Corin Vale and the familiar |
| 03 | Naming the familiar |
| 04, 05 | Line of help and notices |
| 20 to 24 | Satchel, party, moves, outfit, sanctuary |
| 30 | Pause menu |
| 40 to 42 | Battle and what follows it |
| 50 to 53 | Words on the world, closing scene |

The pictures before are from the state in which the familiar had no card on the party
screen yet; that card is not part of this change. Creatures walk about, so they
stand elsewhere in some pairs. Taken with

    godot --path . --script res://tests/tools/capture_lettering.gd -- <folder> 1280 720

The letters, their sizes and the reasons are in the Art section of
`docs/book/src/making/lettering.md`; `tests/test_lettering.gd` measures every text.
