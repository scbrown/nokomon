# The farms west of Brassleaf: the place

[Ground and scenery of the farms](farmland.md) says how the farms look, [Creatures of the farmland](farm-creatures.md)
who lives there. This page is about the place itself: where it lies, what can be found and
who speaks. **Everything here is a proposal** and the owner may change it.

![The farms, field sown and embankment closed](https://scbrown.github.io/nokomon/shown/farms-closed.png)

## Where it lies

40 x 25 tiles, `FarmsLayout` (`src/world/scenery/farms_layout.gd`), which is only data. The
farms lie truly west of the town, so the compass and every distance are right, but a little
apart from it: whoever walks out of Brassleaf along the path or the rails is on the road
there after a short dark. The gap keeps them clear of the night around the clinic's rooms.
`ExplorationWorld.is_at_farms(place)` tells whether a place is there, and
`FarmsLayout.at(place)` turns source pixels from its corner into a place of the world.

The road from town leads past the yard to the windmill. The railway runs through the
middle and can be crossed on planks in the east, so that everything is within reach while
the old path is still cut. From the arrival to the farthest corner is about half a minute.
The people stand where the table says by day. In the evening and in the rain they go under a
roof and answer there, see [the hours of the people](time-and-weather.md#the-hours-of-the-people).

| Place | In source pixels | What is there |
| --- | --- | --- |
| Road to Brassleaf | 1268 to 1280, 262 to 448 | the way back; a signpost at 1226, 262 |
| Farmyard | 748 to 1280, 100 to 346 | safe ground, the farmer, the farmhand, the hay |
| Plough | 576 to 704, 32 to 208 | Galewit's nest at 642, 128 |
| Windmill | 110, 268 | landmark |
| Old path | 436 to 536, from north to south | landmark at the stone, 534, 356; the gate at 488, 518 |
| Level crossing | 1040 to 1104, 390 to 440 | the way to the south; Levinback east of it |
| Loads for a lane | 128, 524 and 800, 784 | fallen wall, old cart; they mean something only to whoever heard of the lane |
| Orchard | 0 to 288, 512 to 800 | the orchard keeper, by the gap in the east wall |
| Slag heap and two waters | 660 to 800, 520 to 650 | Hodmadross, see [What the slag leaves behind](hodmadross.md); nothing points to it |
| Railway bank in the west | rods at 216, 355 and 284, 473; the birds at 344, 430 | the gliding lesson, and a short way over the bank for whoever has learned it |
| Sand pit | 1128 to 1280, 0 to 140 | a shelf that only a line leads to; the cart track goes out in the south |
| Hedge and split oak | 772 to 970, 540 to 640 | Sparchin; landmark at 822, 640 |
| Pasture | 1008 to 1264, 516 to 776 | Lambcap; Ringram and the ring, landmark at 1136, 664 |

## What there is to find

Four places have a fact of their own, a sound and something to tell, the first time more
than later: **the windmill**, from whose step one sees that the old path goes on behind the
line; **the old path** itself, where the newest antlers on the stone are three summers old;
**the split oak** with two honeyed seeds; and **the mushroom ring** with two pinches of
ghostcap spores. The stones of the old path can be read, too. On the path the compass of the
satchel swings north and south, and everywhere else it points to the spring as usual.

They show the conflict before anybody has to decide it. Nobody says who is right: the
farmer knew the path when they sowed, and says why; the orchard keeper still leaves the
last row of apples for the ones with antlers.

## A safe place to rest

The hay beside the barn is free, heals everybody and saves, like the clinic. So a visit does
not have to end with the way back to the doctor. Whoever loses a battle still wakes up in
the clinic.

## The two states

Two facts, both false until [the decision on the old path](old-path.md) sets them:
`farms_field_left` and `farms_underpass_built`. With `old_path_goes` they say what
`FarmsLayout.place()` lays out: also the stakes that lead around, and the lane with the
felled trees. `farms.gd` draws the farms anew when one of them changes.
`tests/test_farms.gd` walks all the states and holds that nobody is shut in and that a
grown creature of 48 pixels fits through the arch.

## Guide and save

The farms are open from the first minute, but they are no part of the story. The guide
speaks of them only once the story is over: first of the road, then of both sides of the old
path, of the herd at dusk and of the gate, then that something stands out which nobody has looked at yet, without saying what, and last of the birds on the bank and of the sand pit. A game saved at the
farms goes on there. One that was saved in the lane, which stood here before, goes on at the
road by the yard.
