# Map

World size 2880 x 1088. Each feature stays inside its own area. The scenery keeps
these places free and the ways to them open; `tests/test_world_walks.gd` walks to
each of them.

| Area | Place (x, y) | Feature |
| --- | --- | --- |
| Habitats | small animals, plants and patches lie in the areas of others and are not solid; places in `features/habitats.gd` | habitats |
| Way to the farms | 0 to 15, 390 to 600; signpost at 162, 414 | farms |
| The farms | -5280 to -1440, -480 to 1920; places in [The farms](farms.md) | farms, farm folk, landmarks, old path, herd, nest watch, wild |
| Bread stall | 852, 846; baskets at 822, 876 and 930, 861 | bread stall |
| Clinic door | 634, 800 | clinic; the room and the sanctuary lie below the world |
| Fence by the path; trees in the south | 912, 447; 1250, 1010 | keepsakes to find |
| Start, familiar | 430, 500 | familiar |
| Cold locomotive | 153 to 369, 411 to 549 | familiar |
| The dog's coat | 84, 477, its bowl at 132, 501; its round from 117, 393 to 129, 531; it goes along as far as x = 740, and may live at 750, 540 | tarry |
| Mill and garden | 672 to 864, 81 to 441 | water decision, town side |
| Townspeople by day, lamps | elder 309, 408; child 576, 408; porter 840, 543; their ways home are in `PeopleDay`; lamps at 468, 942 and 777, 936 | water decision, town side |
| Milliner; their finds | 369, 879, the table at 423, 882; 404, 622; 1467, 712; 1860, 264; 2100, 630 | milliner |
| The burrow | 954, 705 | burrow, digging lesson |
| Moss that keeps every step | 1185 to 1305, 885 to 1053 | footprints, tracking lesson |
| Way through the south thicket | 1530, 936 | shelter; the clearing lies below the world |
| Kilnvole's way home | from 1860, 500 south past the pool, and west along the lower path to 1530, 945 | shelter |
| Way to the ice pond | 690 to 756, 1057 to 1088; sign at the end of the fence, 510, 1005 | pond; it lies below the world |
| Way to the old graves | 1695 to 1755, 0 to 51; stone at 1776, 102 | fen; it lies below the world |
| Those who were here before | 828, 303 at the mill, with a bowl at 867, 312, or 1605, 720 in the pool; 84, 555 on the rails; source pixels 1186, 206 of the farms | spirits |
| Old stump | 1335, 288; the way in at 1335, 309 | tunnel; the den lies below the world |
| Buried things | 900, 627; 1128, 339; 1593, 198; 1824, 378; 2250, 768 | buried |
| Path out of town | 1014, 500; beside it at 1014, 603 | rival, west of where the Mossling lives; he stands beside the path once he is beaten |
| The boulder and the glade | 1035, 297, rolling left to 927; the glade 975 to 1185, 54 to 250 | boulder, moving lesson |
| The log across the path | 1056 to 1278, 636 to 666 | nurse log |
| The dead tree | 2280, 930; it falls to 2208 to 2460, 894 to 933; five seedlings north of it at y 828 to 837 | dead tree |
| The stone in the ditch | source pixels 720, 726 of the farms, afterwards 750, 728; below the slag heap | ditch stone |
| Mossling clearing | 1180, 430 | wild |
| Srmimilghel clearing | 1376, 512 | wild |
| Cindervole clearing | 1360, 740 | wild |
| Second Mossling, later | 1130, 770 | wild |
| The old path in Fernwood | 1080 to 1830, 876 to 930; its stone at 993, 858; a skin after rain at 1560, 903; four stones at 1752, 897. The herd comes from 1860, 1236 along y 927 to 948, 1236; the old row walks along y 912 to the stone and leaves to the south | drove, drove herd, old row |
| Gloamoth grove | 1670, 330; it hunts in 1440 to 1880, 100 to 360, above the ferns | wild, glow lesson |
| Ferns to watch from | 1452 to 1860, 384 to 552; the lesson begins a step (24) from it, up to the tips of the tallest fern at 360 | familiar |
| Pool | 1518 to 1806, 537 to 825 | Brackenewt, water decision, wild side |
| Tracks at the pool | 1824 to 1920, 663 to 735 | water decision, wild side |
| Hollow entrance | 1920, 400 to 620 | dark until the familiar glows; trees close the rest of the edge, x 1920 to 2016 |
| The cleft and its ledge | 2175 to 2544, 0 to 201; rods at 2160, 150 and 2343, 90 | cleft gap; the ledge cannot be reached on foot |
| Guardian | 2450, 512; calmed at 2436, 351, and learning within 210 of it; the kept answer on a stone at 2304, 387 | guardian, listening |
| Trees and roots | 2544 to 2640, gap 400 to 610 | way to the sluice |
| Sluice | 2720, 512 | the decision |

**Ground and scenery** (`src/world/scenery/`): `SceneryLayout` holds only data, the
ground by the corners of its tiles and one line for each thing; `WorldScenery` draws
it. Houses, trees, fences, benches, crates, barrels and signposts are solid at their
base (`WorldScenery.BASES`), for creatures as well. A house is solid so far back that
whoever stands behind it looks out over the roof (**Proposal**). Shrubs and small
plants are soft. In two thickets, north and south, the trees stand too close to get
through (**Proposal**). Nothing solid stands in the home of a creature. A feature that
draws a solid thing uses `WorldScenery.base_of` in its `blocks`.

**The farms west of town** are drawn by `FarmGround` and `FarmScenery` from the data of
`FarmsLayout`, all in the same folder. How they look is in [Ground and scenery of the farms](farmland.md), what
is there in [The farms](farms.md) (**Proposal**).

Two paths leave the town. The upper one passes the rival and ends at the authored
floor of Fernwood. The lower one passes the clinic and goes around the pool to
the Hollow entrance. A third joins them at x = 1150.
