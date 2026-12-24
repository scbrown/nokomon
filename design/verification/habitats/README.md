# Habitats remember

From the running game, 1280 x 720. What follows from what, and for how long:
[mechanics.md](../../../docs/design/mechanics.md#habitats). Each picture is the same place
before and after one thing has happened, in the morning unless it says something else.

| Before | After | What to look for |
| --- | --- | --- |
| [Fernwood on a common day](fernwood-1-calm.png) | [after 15 battles there](fernwood-2-hunted.png) | no finches; trampled ground beside the player |
| | [the next morning](fernwood-3-next-morning.png) | the finches are back, and something green comes up |
| | [two days later](fernwood-4-two-days-later.png) | foxgloves stand on that ground |
| | [in the evening, with a friend in the sanctuary](fernwood-5-visitor.png) | Mossling visits the place where it comes from |
| [The choked pool](pool-1-choked.png) | [a day after it was freed](pool-2-freed.png) | kingcups and frogs at the edge |
| | [the spring runs into it](pool-3-full.png) | more of both |
| | [the spring runs into the town](pool-4-dry.png) | thistles in the dry bed, and finches on them |
| | [in the evening, with a friend in the sanctuary](pool-5-visitor.png) | Brackenewt is back at the pool for a while |
| [The field at the farms](farms-1-before.png) | [the path goes through it](farms-2-through.png), [a lane](farms-3-lane.png) | poppies, and more larks |
| [The ice pond](pond-1-before.png) | [when the pool is dry](pond-2-pool-is-dry.png) | the frogs live here now |
| [The icehouse with Frazel in it](icehouse-1-cold.png) | [Frazel has come along](icehouse-2-fetched.png), [and has visited](icehouse-3-frost.png) | a puddle, wagtails, something green; frost on the doorstep in the morning |
| [The stall](stall-1-before.png) | [with everything](stall-2-all.png), [after 15 battles in Fernwood](stall-3-hunted.png) | mushrooms, butter and cress; an empty basket |
| [The clinic](clinic-1-free.png) | [after 15 battles in Fernwood](clinic-2-wild-patient.png) | a wild creature in one of the nests |
| [The page of the places, new](journal-1-empty.png) | [later](journal-2-seen.png) | words, and only of what was seen |

```sh
godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_habitats.gd -- <folder>
```

`test_habitats.gd` checks the rules, and then plays them in the main scene: battles, a night,
the snags, the decision about the water, a friend's visit, and a restart. Looked at and put
right on the way: baskets hidden by a lamp and by the player, small animals behind bushes,
and a page of places that ran into its arrows.
