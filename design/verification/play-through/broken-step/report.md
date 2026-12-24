# A deliberately broken step

Written by `tests/play/play_story.py --break heal --until pool_before`: no key arrives
during "Get hurt and heal". The run exits with 1. Only one picture is kept here.

- **linux:** 8 steps done, 1 skipped, 1 failed; 1 battles; 4 minutes of play in 43 s; 0 engine errors and warnings
- **web:** 8 steps done, 1 skipped, 1 failed; 1 battles; 4 minutes of play in 44 s; 0 engine errors and warnings

## First playable prototype

| Line of the vision | linux | web |
| --- | --- | --- |
| One settlement with a working clinic | failed (heal) | failed (heal) |
| One nearby biome | skipped (glow) | skipped (glow) |
| Approximately six battle-capable creatures | skipped (six_species) | skipped (six_species) |
| A representative subset of the initial affinities | skipped (six_species) | skipped (six_species) |
| A party of up to six, with one active creature at a time | skipped (full_party) | skipped (full_party) |
| Four-move battles, including Instincts and creature-based healing | skipped (four_moves) | skipped (four_moves) |
| One meaningful non-battle recruitment encounter | skipped (brackenewt) | skipped (brackenewt) |
| The named familiar and one permanently unlocked adaptation | skipped (glow, hollow) | skipped (glow, hollow) |
| Creature naming and a small set of head or neck cosmetics | done (name_friend, dress) | done (name_friend, dress) |
| One rival battle and one guardian encounter | skipped (corin, antlermoth) | skipped (corin, antlermoth) |
| One decision that visibly affects both the settlement and its ecosystem | skipped (decide, town_after, pool_after, decide_other, town_other, pool_other) | skipped (decide, town_after, pool_after, decide_other, town_other, pool_other) |
| Desktop and browser builds | skipped (save, kept) | skipped (save, kept) |

## Steps in the linux build

| Step | Result | Time | Battles | Party after it | The game's hint after it | Pictures |
| --- | --- | --- | --- | --- | --- | --- |
| Begin a new game in the start menu | done | 0 s | 0 | Ampust (Ampust) 5 | Something stirs in the cold locomotive by the tracks. | |
| Find the familiar and name it | done | 13 s | 0 | Ampust (Ampust) 5 | Something small and green east of town is curious about you. | |
| Look at the dry town and hear what it needs | done | 14 s | 0 | Ampust (Ampust) 5 | Something small and green east of town is curious about you. | |
| Befriend Mossling with a treat | done | 15 s | 1 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |
| Give Mossling a name | done | 1 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |
| Dress it | done: wears copper_goggles, green_neckerchief | 4 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |
| Have two creatures fit to battle | done | 0 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |
| Get hurt and heal at the clinic | failed: nobody was hurt | 151 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |
| See the clinic and the sanctuary behind it | skipped: not tried, because 'heal' is not done | 0 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. |  |
| Free the pool from its snags | done | 22 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |

### Battles

| Step | Against | First, with HP | Last, with HP | Turns | Time | Result |
| --- | --- | --- | --- | --- | --- | --- |
| mossling | Mossling 4 | Ampust 5: 40/40 | Ampust 5: 40/40 | 1 | 4 s | befriended |

### Noticed by the player

Nothing.

### Engine errors and warnings

None.

## Steps in the web build

| Step | Result | Time | Battles | Party after it | The game's hint after it | Pictures |
| --- | --- | --- | --- | --- | --- | --- |
| Begin a new game in the start menu | done | 0 s | 0 | Ampust (Ampust) 5 | Something stirs in the cold locomotive by the tracks. | |
| Find the familiar and name it | done | 13 s | 0 | Ampust (Ampust) 5 | Something small and green east of town is curious about you. | |
| Look at the dry town and hear what it needs | done | 14 s | 0 | Ampust (Ampust) 5 | Something small and green east of town is curious about you. | |
| Befriend Mossling with a treat | done | 15 s | 1 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |
| Give Mossling a name | done | 1 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |
| Dress it | done: wears copper_goggles, green_neckerchief | 4 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |
| Have two creatures fit to battle | done | 0 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |
| Get hurt and heal at the clinic | failed: nobody was hurt | 151 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | [heal-failed](heal-failed.png) |
| See the clinic and the sanctuary behind it | skipped: not tried, because 'heal' is not done | 0 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. |  |
| Free the pool from its snags | done | 22 s | 0 | Ampust (Ampust) 5, Tuffet (Mossling) 4 | Two gold eyes watch from a choked pool in east Fernwood. | |

### Battles

| Step | Against | First, with HP | Last, with HP | Turns | Time | Result |
| --- | --- | --- | --- | --- | --- | --- |
| mossling | Mossling 4 | Ampust 5: 40/40 | Ampust 5: 40/40 | 1 | 4 s | befriended |

### Noticed by the player

Nothing.

### Engine errors and warnings

None.
