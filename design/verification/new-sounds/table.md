# Which event has which sound

Written by `tests/tools/measure_new_sounds.py`. Loudness is that of the loudest 50 ms, in dB
below full scale. "At 0.7" means played at that share of its pitch. The last column is the one
of all short sounds that is most like it, and how unlike that still is: the average difference in
dB over pitch and time, and 6 dB for each doubling of the length.

| Event | Sound before | Sound now | Seconds | Loudness dB | Most like |
| --- | --- | --- | --- | --- | --- |
| The dog gets up to come along, or to meet whoever came back for it | nothing | `world/dog_bark` | 0.24 | -22.0 | `strikes/sting`, 6.9 |
| The dog has its nose under something beside the player, or smells at their hand | nothing | `world/dog_sniff` | 0.58 | -27.0 | `world/leaves`, 7.9 |
| The dog lies down for the night | nothing | `world/dog_sigh` | 1.05 | -27.0 | `calls/gloamoth`, 7.1 |
| Somebody who once was begins to be seen | `world/herd` at 0.72, only the first time | `world/spirit_comes` | 1.25 | -25.0 | `world/old_asks`, 6.0 |
| They go away again | nothing | `world/spirit_goes` | 1.15 | -26.0 | `world/spirit_comes`, 6.5 |
| The moss comes up and carries | nothing | `world/moss_bears` | 0.90 | -24.0 | `world/moss_sinks`, 7.3 |
| The moss lets go | nothing | `world/moss_sinks` | 0.85 | -24.0 | `calls/srmimilghel`, 6.8 |
| The seventh stone is laid | `world/landmark` at 0.75 | `world/stone_laid` | 1.05 | -24.0 | `world/spirit_goes`, 7.3 |
| The boulder or the stone in the ditch rolls | `world/snag` at 0.7 | `world/push_moves` | 1.05 | -21.0 | `calls/srmimilghel`, 6.9 |
| Somebody pushes something heavy and it does not move | nothing | `world/push_holds` | 0.30 | -24.0 | `strikes/earth`, 7.9 |
| The dead tree falls | `world/snag` at 0.7 | `world/tree_falls` | 1.50 | -20.0 | `calls/antlermoth`, 7.2 |
| The log comes apart | `world/snag` at 0.7 | `world/log_breaks` | 0.65 | -23.0 | `world/snag`, 5.9 |
| Lesson: Antlermoth lowers its crown, stand still | nothing | `world/crown_down` | 0.75 | -26.0 | `world/crown_up`, 5.5 |
| Lesson: it lifts its crown, take a step | nothing | `world/crown_up` | 0.72 | -26.0 | `world/crown_down`, 5.5 |
| An old one asks and waits for a picture | nothing | `world/old_asks` | 1.30 | -22.0 | `world/spirit_comes`, 6.0 |
| An old one has understood the answer, the year or the row | nothing | `world/old_answers` | 1.40 | -22.0 | `calls/antlermoth`, 6.2 |
| The old row sets out behind the player | `calls/drovewyrm` | `world/row_comes` | 1.60 | -23.0 | `world/tree_falls`, 8.8 |
| The familiar jumps, and the wind has it | `strikes/air` at 1.3 | `world/glide_carries` | 0.72 | -23.0 | `calls/gloamoth`, 6.9 |
| The familiar jumps, and nothing carries | `strikes/air` at 1.3 | `world/glide_drops` | 0.58 | -23.0 | `world/dog_sniff`, 8.0 |
| The player steps on the line over a gap | nothing | `world/line_holds` | 0.66 | -23.0 | `world/door`, 6.7 |
