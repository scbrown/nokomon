extends RefCounted
## Parties as a player could have them by the time somebody waits in the world: Ampust, whom
## every player has, and other species that can have been met, in any order, each at a level that
## players bring along by then (see test_route_balance.gd).

const LEVELS: Dictionary[StringName, Array] = {
	&"corin_vale": [5, 7], &"hollow_guardian": [7, 9],
	&"corin_through": [8, 10], &"corin_around": [8, 10], &"corin_lane": [8, 10],
}
const STARTER := &"ampust"
const OTHERS: Array[StringName] = [&"brackenewt", &"cindervole", &"gloamoth", &"mossling", &"srmimilghel", &"sparchin", &"lambcap", &"galewit", &"frazel"]


## For the battle `encounter`. `always` is in it, if it is not empty.
static func draw(
	random: RandomNumberGenerator, size: int, encounter: StringName, always := &""
) -> Array[CreatureInstance]:
	var species := OTHERS.duplicate()
	while species.size() > size - 1:
		species.remove_at(random.randi_range(0, species.size() - 1))
	if not always.is_empty():
		species[0] = always
	species.insert(random.randi_range(0, species.size()), STARTER)
	var party: Array[CreatureInstance] = []
	for id: StringName in species:
		party.append(CreatureInstance.new(ContentCatalog.creature(id), random.randi_range(LEVELS[encounter][0], LEVELS[encounter][1])))
	return party
