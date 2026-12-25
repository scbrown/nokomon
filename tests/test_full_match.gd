extends SceneTree
## Corin's full match after the three decisions: whom he brings, how many, at what level and
## when he asks. How often a fair party wins it is in test_full_match_balance.gd.

var failures := 0


func _init() -> void:
	_test_when_he_asks()
	_test_lineup()
	_test_numbers_and_level()
	_test_old_saves()
	print("full match: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _decided(water: String, path: String, hollow: String) -> WorldState:
	var world_state := WorldState.new()
	if not water.is_empty():
		world_state.set_fact(WaterDecision.FACT, water)
	if not path.is_empty():
		world_state.set_fact(PathDecision.FACT, path)
	if not hollow.is_empty():
		world_state.set_fact(HollowDecision.FACT, hollow)
	return world_state


func _test_when_he_asks() -> void:
	_expect(not FullMatch.is_open(_decided(WaterDecision.TOWN, PathDecision.LANE, "")), "not before the Hollow is decided")
	_expect(not FullMatch.is_open(_decided(WaterDecision.TOWN, "", HollowDecision.SLEEP)), "not before the old path is decided")
	_expect(not FullMatch.is_open(_decided("", PathDecision.LANE, HollowDecision.SLEEP)), "not before the water is given")
	var world_state := _decided(WaterDecision.POOL, PathDecision.THROUGH, HollowDecision.LEFT)
	_expect(FullMatch.is_open(world_state), "open after all three")
	_expect(FullMatch.asks_today(world_state, 7), "he asks on the first day")
	FullMatch.note_asked(world_state, 7)
	_expect(not FullMatch.asks_today(world_state, 7), "once in a day")
	_expect(FullMatch.asks_today(world_state, 8), "and again on another day")
	world_state.set_fact(FullMatch.WON, true)
	_expect(not FullMatch.asks_today(world_state, 9), "never again once it is won")
	var damaged := world_state.encode()
	damaged[String(FullMatch.ASKED_DAY)] = "a damaged save"
	damaged[String(FullMatch.WON)] = false
	_expect(FullMatch.asks_today(WorldState.decode(damaged), 9), "a damaged day counts as never asked")


func _test_lineup() -> void:
	var seen := {}
	for water: String in [WaterDecision.TOWN, WaterDecision.POOL]:
		for path: String in PathDecision.ANSWERS:
			for hollow: String in HollowDecision.ANSWERS:
				var lineup := FullMatch.lineup(_decided(water, path, hollow))
				var names := lineup.map(func(creature: EncounterCreature) -> String: return creature.given_name)
				_expect(lineup.size() == FullMatch.MOST, "%s/%s/%s: six" % [water, path, hollow])
				var path_three := ContentCatalog.encounter(StringName("corin_" + path)).creatures
				var first_three := lineup.slice(0, 3).map(func(creature: EncounterCreature) -> StringName: return creature.species)
				for creature in path_three:
					_expect(first_three.has(creature.species), "%s: the old path's three begin it" % path)
				_expect(lineup[2].species == path_three[0].species, "%s: whom it brought comes third" % path)
				_expect(names.has("Plumb") and names.has("Clinker"), "%s: both of his old friends come back" % water)
				for creature in lineup:
					_expect(ContentCatalog.creature(creature.species) != null, "%s is a species" % creature.species)
				var grown: StringName = lineup[4].species
				_expect(grown == (&"kilnvole" if water == WaterDecision.TOWN else &"mirewarden"), "%s: who grew with the water comes fifth" % water)
				var by_hollow: Array = FullMatch.BY_HOLLOW[hollow]
				_expect(lineup[5].species == by_hollow[0], "%s: whom the Hollow sent comes last" % hollow)
				seen[", ".join(names)] = true
				var line := FullMatch.valley_line(_decided(water, path, hollow))
				_expect(line.length() > 40 and line[0] == line[0].to_upper(), "a line about the valley: %s" % line)
	_expect(seen.size() == 18, "every way the story goes gives him another six: %d" % seen.size())
	# Where nobody picks in the Hollow, one who lives by it follows him.
	var left: StringName = FullMatch.BY_HOLLOW[HollowDecision.LEFT][0]
	var lives_by_it := false
	for spawn in ContentCatalog.spawns():
		if spawn.creature == left and spawn.home.end.x >= ExplorationWorld.HOLLOW_X - 60.0:
			lives_by_it = true
	_expect(lives_by_it, "%s lives by the Hollow" % left)
	_expect(FullMatch.lineup(_decided(WaterDecision.TOWN, PathDecision.LANE, "")).is_empty(), "nobody while it is not open")


func _test_numbers_and_level() -> void:
	var world_state := _decided(WaterDecision.TOWN, PathDecision.AROUND, HollowDecision.LIGHT)
	for fit: int in [1, 2, 3, 4, 5, 6]:
		var party: Array[CreatureInstance] = []
		for index in fit:
			party.append(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 13))
		# Fainted ones do not count.
		var tired := CreatureInstance.new(ContentCatalog.creature(&"ampust"), 30)
		tired.current_hp = 0
		party.append(tired)
		var match_encounter := FullMatch.encounter(world_state, party)
		_expect(match_encounter.creatures.size() == clampi(fit, 4, 6), "%d fit: he brings %d" % [fit, match_encounter.creatures.size()])
		for index in match_encounter.creatures.size():
			var level := 12 if FullMatch.is_newer(index) else 13
			_expect(match_encounter.creatures[index].level == level, "%d fit: the %d. at the level of the fit ones, one lower if newer: %d" % [fit, index + 1, match_encounter.creatures[index].level])
		_expect(match_encounter.kind == BattleState.Kind.RIVAL, "it is a rival's battle")
		_expect(match_encounter.create_party(fit).size() == match_encounter.creatures.size(), "nobody else joins")
	var weak: Array[CreatureInstance] = [CreatureInstance.new(ContentCatalog.creature(&"mossling"), 3)]
	_expect(FullMatch.encounter(world_state, weak).creatures.all(func(creature: EncounterCreature) -> bool: return creature.level == FullMatch.LOWEST_LEVEL), "he has travelled: none below his own level, the newer ones neither")
	var names := FullMatch.names(FullMatch.encounter(world_state, weak))
	_expect(names == "Lantern, Datum, Fathom and Plumb", "he names them: %s" % names)


## A save from before the full match has no facts for it, and loads as one in which he has not asked.
func _test_old_saves() -> void:
	var old := SaveData.new()
	old.region = ContentCatalog.REGIONS[0]
	old.party.append(CreatureInstance.new(ContentCatalog.creature(&"ampust"), 12))
	old.world.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	old.world.set_fact(PathDecision.FACT, PathDecision.LANE)
	old.world.set_fact(HollowDecision.FACT, HollowDecision.SLEEP)
	var read := SaveData.decode(JSON.parse_string(JSON.stringify(old.encode())))
	_expect(read.problem == SaveData.Problem.NONE, "an old save still loads: %s" % read.problem)
	var world_state := read.world
	_expect(FullMatch.asks_today(world_state, 1) and not FullMatch.is_won(world_state), "and he asks in it")


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
