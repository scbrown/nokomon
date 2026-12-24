# Time and weather

`WorldClock` (`src/game/world_clock.gd`, `session.clock`) holds the rules, without
nodes. Everything in this section is a **Proposal**; the reasons stand beside it.

- **A day** takes 13 minutes of walking: 6 of morning and daylight, 3 of evening, 4 of
  night. Time stands still in menus, talks and battles, so reading slowly costs
  nothing. A game of the first story sees about two days, and with them every light.
- **One shower each day**, for about two and a half minutes: in the evening, in the
  morning, at night, around noon, and then again. The weather follows from the day
  alone. So it is the same for everybody, needs no place in the save, and nobody can
  have bad luck with it.
- **The save** keeps two facts of the world, `clock_day` and `clock_seconds`. A save
  from before begins on the first morning; its version stays the same.
- **The story does not know the time.** Everybody who says or does something for it can
  be asked at every hour, if need be through a door, and says the same.
  `tests/test_people_day.gd` asks every person at hours all over four days, dry and wet,
  and `tests/test_time_and_weather.gd` the places that answer.
- **The people have a day**, see [The hours of the people](#the-hours-of-the-people).
- **Light:** `daylight.gd` multiplies Brassleaf, Fernwood and the farms by one color. The night is
  blue but never black: creatures and paths must be readable, and dark
  is what the Hollow is for. Over the heads of creatures the signs keep their colors.
- **Lamps:** two of the five lamps of Brassleaf burn from the evening until the morning.
  The town saves its oil while the mill stands still. When the water goes to the town
  all five burn, by day as well, as before. A window shines while somebody is at home
  behind it, see [The hours of the people](#the-hours-of-the-people). A familiar that glows lights the
  same circle as in the Hollow, at the farms, in the clearing in the thicket and in
  the sanctuary behind the clinic as well. From inside the clinic it does not shine out through the wall.
- **Rain:** drops that move in steps like the rest of the pictures, puddles on the paths
  that fill in twenty seconds and dry in fifty, and rings on both and on the pool, if it
  has water. The leaves keep the rain out of the Hollow. A shower begins and ends light
  and is strong in between (`WorldClock.downpour()`): then more drops fall, and it is louder.
- **Battles** have the light and the rain of the hour behind them, see [What a battle looks like](battle-look.md). What is heard of the rain and the night stands in [Sound](sound.md).
- **The bed in the clinic** whose blanket is turned back asks: not now, until the
  morning, or until the evening. The first answer changes nothing. Sleeping heals and
  saves. So whoever wants to see the night need not wait for it. A lost battle takes no
  time, because it is enough of a loss. A rest on the straw in the sanctuary or in
  the hay at the farms takes 45 seconds of the day.

| Creature | What the hour and the rain change |
| --- | --- |
| Mossling | sleeps at night. It can be woken, and meets the player as by day |
| Cindervole | sleeps at night. In the rain it sits under the trees and shivers, and does not run: rain is a good time to meet it |
| Gloamoth | hunts in its grove by day and in the evening. **At night it hunts nobody**: it comes over and stays with the player, for the night is its own time |
| Srmimilghel | nothing; it is always awake |
| Kilnvole | a wild one comes only at night, by the entrance of the Hollow |
| Mossbarrow | a wild one comes only in the rain, on the lower path south of the pool |
| Mirewarden | the old one of the ice pond takes small ones across **in the evening**, once the player has read the stone there |
| Those who were here before | the old wader from dusk until the morning, one before the cold engine in the first two minutes of the morning, one at the farms in the evening, and the first in the row on the fen from dusk until the morning, see [Who was here before](spirits.md) |
| Frazel | by day the open door of the icehouse makes it faint, at night it does not; in the rain warm air comes in half as far |
| Drovewyrm | sleeps at night, and does not get up for the first time then. On wet ground it is faster, and in the rain it casts its skin |
| Tarrier | works by day and goes under the eaves in the rain; **in the evening it waits by the rails**, in the rain as well; sleeps there at night |
| Hodmadross | shut by day, awake in the evening and at night. Rain wakes it, even by day, and it glides faster on wet ground |
| Sparchin | walks out to the railway for the night and sleeps on the cold rails, beside the crossing |
| Levinback | **in the rain it climbs the end of the railway bank** and stands there alone |
| Lambcap | lies down in the mushroom ring at dusk and sleeps there until the morning |
| Ringram | sleeps at night in the middle of its ring, beside whoever lies there |
| Galewit | in the rain it sits on its nest and leads nobody away. It can be won over before and after |

Kilnvole and Mossbarrow take no food and are named in no hint, so that nobody has to wait for the
night or the rain to go on, to fill the party or to win. The world has always somebody
else to battle. In `SpawnDefinition` these are `sleeps`, `rain_shelter`, `gentle` and
`comes`. `way_to_bed` holds the places on the way to where a creature sleeps, the bed last. A bed and
a shelter may lie outside its home; then it walks home afterwards. A shelter on something
solid, such as the bank, is climbed by whoever it belongs to and by nobody else.

## The hours of the people

`PeopleDay` (`src/game/people_day.gd`) says from the clock alone where each of them is;
`Folk` (`src/world/folk.gd`) draws them. All of it is a **Proposal**.

| Who | In the evening and at night | In the rain |
| --- | --- | --- |
| Elder | in the ochre house, the first to go | there, too |
| Child | in the red house by the clinic | there, too |
| Porter | in the cab of the cold locomotive, with a lantern | there, too |
| Mill keeper | in their house, the last to go; a note at the mill says so | in the mill |
| Farmer | in the farmhouse | there, too |
| Farmhand | in the open door of the barn, in sight | there, too |
| Orchard keeper | stays out: whoever waits for antlers does not go to bed | under an apple tree, in sight |
| Corin, the ice keeper, the milliner, the doctor | always where they are | always where they are |

- They set out one after another, from the first part of the evening on, and are all out again soon after
  dawn. A shower sends them in as well, and nobody comes out for less than a minute.
- **They walk**, along ways that are free, and open a door at the end. Nobody vanishes in
  sight. After a sleep they are simply where they are at that hour.
- **A knock is answered.** The mark hangs over the door, the key asks there, and after a
  word about the hour or the rain they say what they would say outside. Gifts, the biscuit,
  both sides of the old path, the farmhand's idea and the trees for the lane are all to be
  had at a door. So nobody waits for the morning to go on.
- On the way they can be spoken to. Time stands still meanwhile, and so do they.
- **A lit window means that somebody is at home**, by day in the rain as well. An empty
  house is dark: the red house by the clinic stays so until the child is in, and that of the
  mill keeper for good once the family has left.

**Shaking and Flashes** in the pause menu is also for players whom flicker and movement
in the world tire. When it is off, no drops fall, not in battles either, the rings change twice a second, nobody
shivers, a warning stands still instead of flashing, and the fireflies of the start menu
and of battles rest. All of it still tells the same: puddles and rings say that it rains, and signs keep
their shape.
