class_name SaveMigrations
extends RefCounted
## Upgrades old save dictionaries one schema version at a time.
##
## When SaveData.VERSION goes from N to N + 1, add `N: _from_N` here. The step
## takes the version N dictionary and returns the version N + 1 dictionary; it
## does not need to set "version". The file may be damaged, so a step must cope
## with missing or wrong values. Never edit a step once it has shipped.

## Schema version -> Callable(Dictionary) -> Dictionary.
static var steps: Dictionary[int, Callable] = {1: _from_1, 2: _from_2}


## The dictionary at `target` version, or an empty one if a step is missing.
static func upgrade(data: Dictionary, from_version: int, target: int) -> Dictionary:
	var result := data.duplicate(true)
	for version in range(from_version, target):
		if not steps.has(version):
			return {}
		result = steps[version].call(result)
		result["version"] = version + 1
	return result


## Version 2 adds EXP, moves and status to creatures, the sanctuary and the world
## facts. A creature gets the moves its species has learned by its level.
static func _from_1(data: Dictionary) -> Dictionary:
	data["sanctuary"] = []
	data["world"] = {}
	var party = data.get("party")
	if not party is Array:
		return data
	for creature in party:
		if not creature is Dictionary:
			continue
		creature["experience"] = 0
		creature["status"] = ""
		var level = creature.get("level")
		var definition := ContentCatalog.creature(StringName(str(creature.get("species"))))
		if definition == null or not (level is float or level is int):
			continue
		var fresh := CreatureInstance.new(definition, int(level))
		creature["known_moves"] = fresh.known_moves.map(func(id: StringName) -> String: return String(id))
		creature["equipped_moves"] = fresh.equipped_moves.map(func(id: StringName) -> String: return String(id))
	return data


## Version 3 comes with a growth of its own for every species. Before it, every level gave two
## health, so a creature whose health was that much had all of it, and has all of it now; one
## that had less keeps what it had, as far as the new rule allows.
static func _from_2(data: Dictionary) -> Dictionary:
	for part: String in ["party", "sanctuary"]:
		var creatures = data.get(part)
		if not creatures is Array:
			continue
		for creature in creatures:
			if not creature is Dictionary:
				continue
			var level = creature.get("level")
			var hp = creature.get("hp")
			var definition := ContentCatalog.creature(StringName(str(creature.get("species"))))
			if definition == null or not (level is float or level is int) or not (hp is float or hp is int):
				continue
			var most := definition.max_hp_at(int(level))
			creature["hp"] = most if hp >= definition.base_max_hp + 2 * int(level) else mini(int(hp), most)
	return data
