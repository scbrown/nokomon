extends SceneTree
## EXP, moves and status of one creature, and the world facts.

var failures := 0


func _init() -> void:
	_test_new_creature()
	_test_learning_and_equipping()
	_test_experience_needed()
	_test_world_state()
	print("creature instance: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_new_creature() -> void:
	var mossling := CreatureInstance.new(ContentCatalog.creature(&"mossling"), 4, "Button")
	_expect(mossling.nickname == "Button" and mossling.current_hp == mossling.max_hp(), "name and HP as before")
	_expect(mossling.experience == 0 and mossling.status.is_empty(), "no EXP and no status")
	_expect(mossling.known_moves == [&"leaf_flick", &"burr_toss", &"stump_bump", &"dew_rest"], "it knows its first moves")
	_expect(mossling.equipped_moves == mossling.known_moves, "and has them equipped")
	mossling = CreatureInstance.new(mossling.definition, 7)
	_expect(mossling.known_moves.size() == 6, "a higher level knows more")
	_expect(
		mossling.equipped_moves == [&"burr_toss", &"stump_bump", &"ivy_snare", &"moss_poultice"],
		"the latest are equipped, the Instinct last: %s" % [mossling.equipped_moves]
	)
	_expect(CreatureInstance.new(CreatureDefinition.new(), 3).equipped_moves.is_empty(), "a definition without moves still works")


func _test_learning_and_equipping() -> void:
	var mossling := CreatureInstance.new(ContentCatalog.creature(&"mossling"), 4)
	var first := mossling.equipped_moves.duplicate()
	_expect(not mossling.learn(&"leaf_flick"), "a known move is not learned again")
	_expect(not mossling.learn(&"no_such_move"), "an unknown move is not learned")
	_expect(mossling.learn(&"ivy_snare") and mossling.known_moves.back() == &"ivy_snare", "a new move is known")
	_expect(mossling.equipped_moves == first, "but does not push out an equipped one")
	mossling.learn(&"moss_poultice")

	_expect(not mossling.equip([&"leaf_flick", &"burr_toss", &"stump_bump"]), "an Instinct is needed")
	_expect(not mossling.equip([&"leaf_flick", &"dew_rest", &"moss_poultice"]), "only one Instinct")
	_expect(not mossling.equip([&"leaf_flick", &"burr_toss", &"stump_bump", &"ivy_snare", &"dew_rest"]), "at most three techniques")
	_expect(not mossling.equip([&"leaf_flick", &"leaf_flick", &"dew_rest"]), "no move twice")
	_expect(not mossling.equip([&"ember_nip", &"dew_rest"]), "only known moves")
	_expect(not mossling.equip([&"dew_rest"]), "at least one technique")
	_expect(mossling.equipped_moves == first, "a refused change changes nothing")
	_expect(mossling.equip([&"moss_poultice", &"ivy_snare", &"leaf_flick"]), "a valid change")
	_expect(mossling.equipped_moves == [&"ivy_snare", &"leaf_flick", &"moss_poultice"], "the Instinct goes last")
	mossling.definition.moves_by(20)
	_expect(CreatureInstance.new(mossling.definition, 4).equipped_moves == first, "other creatures are not changed")


func _test_experience_needed() -> void:
	var definition := ContentCatalog.creature(&"mossling")
	_expect(CreatureInstance.new(definition, 1).experience_to_next_level() == 420, "the species value first")
	_expect(CreatureInstance.new(definition, 2).experience_to_next_level() == 670, "then 250 more")
	_expect(CreatureInstance.new(definition, 5).experience_to_next_level() == 1420, "each level")


func _test_world_state() -> void:
	var state := WorldState.new()
	var changes := []
	state.changed.connect(func(key: StringName) -> void: changes.append(key))
	_expect(state.get_fact(&"rival_beaten") == false and state.get_fact(&"pool_snags_cleared", 0) == 0, "defaults")
	state.set_fact(&"rival_beaten", true)
	state.set_fact(&"rival_beaten", true)
	state.set_fact(&"pool_snags_cleared", 2)
	state.set_fact(&"familiar_name", "Wick")
	_expect(changes == [&"rival_beaten", &"pool_snags_cleared", &"familiar_name"], "one signal for each change")
	var copy := WorldState.decode(JSON.parse_string(JSON.stringify(state.encode())))
	_expect(copy.encode() == state.encode(), "the same facts after a save")
	_expect(copy.get_fact(&"pool_snags_cleared") is int, "whole numbers stay whole")
	_expect(WorldState.decode({"a": [], "b": 1.5, "c": null}).encode().is_empty(), "other values are dropped")


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
