# The Field Journal

The journal of the satchel, opened, at 1280 x 720. Look at the pictures at 100 %.

| Pictures | What to look for |
| --- | --- |
| [empty-1](empty-1-first-page.png) to [empty-3](empty-3-decisions.png) | A new game: only the first friend is known. Everybody else is an outline, and nothing is decided. |
| [half-1](half-1-full-page.png) | A full page: a pressed leaf, and the names of the friends |
| [half-2](half-2-watched.png), [half-3](half-3-battled.png), [half-4](half-4-only-seen.png) | Only watched, only battled, only seen. Pencil hints tell how to learn the rest. |
| [travelled](travelled.png) | A full page without a single battle: a Mossling that was watched, befriended, and has walked along for three minutes |
| [half-5](half-5-unseen.png), [half-6](half-6-decisions.png) | Not seen yet, and one decision |
| [full-01](full-01-ampust.png) to [full-10](full-10-antlermoth.png) | Every species |
| [full-11](full-11-decisions.png) | Three decisions, for whom they were and what they cost |
| [writing](writing.png) | In the world: the notebook over the player's head while they stand still and watch |

Taken in the running game, without touching a save, with

    godot --path . --script res://tests/tools/capture_journal.gd -- <folder> 1280 720

The rules and the reasons are in "The Field Journal" in `docs/book/src/making/field-journal.md`;
`tests/test_field_journal.gd` plays and reads it with keys, a gamepad, the mouse and touch.
