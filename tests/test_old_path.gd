extends SceneTree
## The old path at the farms, with a temporary save: who has to be heard and seen before
## anybody can decide, the herd on its way, the work for a lane, and for each answer what
## it changes at the farms, in Brassleaf, for the people, for Corin and in his next battle.
## All of it is still so after a restart.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Farms := preload("res://src/world/features/farms.gd")
const Folk := preload("res://src/world/features/farm_folk.gd")
const OldPath := preload("res://src/world/features/old_path.gd")
const Herd := preload("res://src/world/features/herd.gd")
const Stall := preload("res://src/world/features/bread_stall.gd")
const Rival := preload("res://src/world/features/rival.gd")
const Landmarks := preload("res://src/world/features/landmarks.gd")
const TOWN_PEOPLE: Array[String] = ["elder", "child", "porter"]
const BY_THE_BANK := Vector2(590, 330)

var failures := 0
var main: Main
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.size = Vector2i(1280, 720)
	_test_rules()
	_test_walk()
	_folder = DirAccess.create_temp("nokomon_old_path_test")
	_path = _folder.get_current_dir().path_join("save.json")
	var before := {}
	for goes: String in PathDecision.ANSWERS:
		if FileAccess.file_exists(_path):
			DirAccess.remove_absolute(_path)
		await _start()
		await _test_learning(goes)
		before = _what_is_said()
		await _test_nothing_by_habit()
		if goes == PathDecision.LANE:
			await _test_lane_work()
		await _test_answer(goes)
		_test_changes(goes, before)
		await _test_gifts(goes)
		await _test_corin(goes)
		await _test_restart(goes)
		main.free()
	_folder = null
	print("old path: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- Rules --------------------------------------------------------------------


func _test_rules() -> void:
	var facts := WorldState.new()
	_expect(PathDecision.made(facts) == PathDecision.UNDECIDED, "nothing is decided at first")
	for damaged: Variant in ["left", "", 3, true]:
		facts = WorldState.new()
		facts.set_fact(PathDecision.FACT, damaged)
		_expect(PathDecision.made(facts) == PathDecision.UNDECIDED, "a damaged save with %s is undecided" % damaged)
	facts = WorldState.new()
	var needed: Array[StringName] = [PathDecision.FARMER_HEARD, PathDecision.KEEPER_HEARD, PathDecision.HERD_SEEN]
	facts.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	for fact in needed:
		_expect(not PathDecision.is_open(facts), "not before %s" % fact)
		facts.set_fact(fact, true)
	_expect(PathDecision.is_open(facts), "whoever has heard and seen all can decide")
	facts.set_fact(WaterDecision.FACT, WaterDecision.UNDECIDED)
	_expect(not PathDecision.is_open(facts), "but not while the water is undecided")
	var states := {PathDecision.THROUGH: [true, true], PathDecision.AROUND: [false, false], PathDecision.LANE: [false, true]}
	for goes: String in PathDecision.ANSWERS:
		var after := WorldState.new()
		PathDecision.make(after, goes)
		var kept := WorldState.decode(after.encode())
		_expect(PathDecision.made(kept) == goes, "a save keeps '%s'" % goes)
		_expect([kept.get_fact(FarmsLayout.FIELD_LEFT), kept.get_fact(FarmsLayout.UNDERPASS_BUILT)] == states[goes], "field and bank after '%s'" % goes)


## Everybody has a way that is free of the bank, the barley and the hedge, and is gone in time.
func _test_walk() -> void:
	var clock := WorldClock.new()
	for goes: String in HerdWalk.WAYS:
		var facts := WorldState.new()
		if goes != PathDecision.UNDECIDED:
			PathDecision.make(facts, goes)
		var scenery := FarmScenery.new(FarmsLayout.place(goes), not facts.get_fact(FarmsLayout.FIELD_LEFT), facts.get_fact(FarmsLayout.UNDERPASS_BUILT))
		var blocked := {}
		var was_in_sight := false
		for index in HerdWalk.WHO[goes].size():
			var is_last_there := false
			for tick in int(HerdWalk.ROUND * 4):
				clock.seconds = 360.0 + tick / 4.0
				var step := HerdWalk.step_of(index, goes, clock)
				is_last_there = step.is_there
				if not step.is_there:
					continue
				if scenery.blocks(step.place * 3):
					blocked[step.place.round()] = true
				if index == 0 and step.place.distance_to(HerdWalk.SIGHT[goes]) < 5.0:
					was_in_sight = true
			_expect(not is_last_there, "'%s': number %d is gone before the next round" % [goes, index])
		_expect(blocked.is_empty(), "'%s': nobody walks through something solid: %s" % [goes, blocked.keys().slice(0, 4)])
		_expect(was_in_sight, "'%s': the first one comes to where it can be watched" % goes)
		clock.seconds = 360.0 + HerdWalk.seconds_to_sight(goes)
		_expect(HerdWalk.step_of(0, goes, clock).place.distance_to(HerdWalk.SIGHT[goes]) < 6.0, "'%s': and just then" % goes)
		clock.seconds = 100.0
		_expect(not HerdWalk.step_of(0, goes, clock).is_there, "'%s': nobody comes in the morning" % goes)
		scenery.free()
	_expect(HerdWalk.WHO[PathDecision.AROUND].size() < HerdWalk.WHO[PathDecision.UNDECIDED].size(), "the long way costs the herd something")
	_expect(not true in HerdWalk.WHO[PathDecision.AROUND], "the young one above all")
	_expect(HerdWalk.WHO[PathDecision.THROUGH].size() > HerdWalk.WHO[PathDecision.UNDECIDED].size(), "and more come where they can stay")


# --- Learning both sides --------------------------------------------------------


func _test_learning(goes: String) -> void:
	var facts := main.session.world_state
	await _use(OldPath.GATE - Vector2(0, 16))
	_expect(OldPath.NEEDS_FARMER in await _read_all(), "the gate asks for whoever sowed here")
	_expect(_guide() == StoryGuide.FARM_FOLK, "the guide leads to the people: %s" % _guide())
	await _use_person(&"farmer")
	await _finish_talking()
	_expect(facts.get_fact(PathDecision.FARMER_HEARD) and OldPath.what_is_missing(facts) == OldPath.NEEDS_KEEPER, "the farmer was heard")
	await _use_person(&"orchardist")
	await _finish_talking()
	_expect(facts.get_fact(PathDecision.KEEPER_HEARD) and OldPath.what_is_missing(facts) == OldPath.NEEDS_HERD, "and the orchard keeper")
	_expect(_guide() == StoryGuide.OLD_PATH, "then to the old path: %s" % _guide())
	# By day anybody may wait for the evening, tired or not.
	main.session.clock.seconds = 100.0
	main.session.heal_party()
	await _use(Farms.HAY + Vector2(0, 14))
	await _choose(Farms.HAY_WAIT)
	await _seconds(2.0)
	_expect(main.session.clock.part() == WorldClock.Part.EVENING, "the hay is good for waiting until dusk")
	await _finish_talking()
	if goes == PathDecision.THROUGH:
		await _test_shy()
	main.world.place_player(FarmsLayout.at(BY_THE_BANK))
	main.session.clock.seconds = 360.0 + 2 * HerdWalk.ROUND + HerdWalk.seconds_to_sight(PathDecision.UNDECIDED) - 1.0
	await _until(func() -> bool: return main.dialogue.visible, 6.0, "the herd comes to the bank")
	_expect(_text() == Herd.SEEN[PathDecision.UNDECIDED][0], "and is told of: %s" % _text())
	_expect(SaveStore.new(_path).load_save().world.get_fact(PathDecision.HERD_SEEN) == true, "and saved at once")
	await _finish_talking()
	_expect(_guide() == StoryGuide.GATE, "now the guide leads to the gate: %s" % _guide())


## Whoever comes too near makes them run, and they are back the next time.
func _test_shy() -> void:
	var herd := main.world.get_node("Herd")
	main.session.clock.seconds = 360.0 + 20.0
	main.world.place_player(FarmsLayout.at(Vector2(560, 320)))
	await _physics(2)
	_expect(herd._animals[0].visible and not herd.has_run(), "from here nobody minds the player")
	main.world.player.position = herd._animals[0].position + Vector2(90, 0)
	await _physics(2)
	_expect(herd.has_run(), "but not from so near")
	await _seconds(HerdAnimal.RUN_SECONDS + 0.2)
	_expect(not herd._animals.any(func(animal: Node2D) -> bool: return animal.visible), "all of them run")
	_expect(not main.dialogue.visible and not main.session.world_state.get_fact(PathDecision.HERD_SEEN), "nobody has watched them so")
	main.session.clock.seconds = 360.0 + HerdWalk.ROUND + 12.0
	main.world.place_player(FarmsLayout.at(BY_THE_BANK))
	await _physics(2)
	_expect(herd._animals[0].visible, "and they come again")


# --- Deciding -------------------------------------------------------------------


## Neither pressing on nor leaving it decides anything.
func _test_nothing_by_habit() -> void:
	var facts := main.session.world_state
	await _use(OldPath.GATE - Vector2(0, 16))
	var options := await _read_to_options()
	_expect(options == PackedStringArray([OldPath.OPTIONS[PathDecision.THROUGH], OldPath.OPTIONS[PathDecision.AROUND], OldPath.LEAVE]), "two answers at first, and a way out: %s" % [options])
	await _press(KEY_F)
	_expect(_options()[0] == "Not yet", "the careful answer comes first")
	await _press(KEY_F)
	await _physics(3)
	_expect(PathDecision.made(facts) == PathDecision.UNDECIDED and main.world.player.input_enabled, "pressing on decides nothing")
	await _use(OldPath.GATE - Vector2(0, 16))
	await _choose(OldPath.LEAVE)
	await _physics(3)
	_expect(PathDecision.made(facts) == PathDecision.UNDECIDED and main.world.player.input_enabled, "nor does leaving it")


func _test_lane_work() -> void:
	var facts := main.session.world_state
	var lines: PackedStringArray
	for part: StringName in OldPath.LOADS:
		await _use(_beside(OldPath.LOADS[part].place))
		_expect(not main.dialogue.visible, "%s means nothing without the idea" % OldPath.LOADS[part].name)
	await _use_person(&"farmhand")
	lines = await _read_all()
	# After what the farms had asked for at the sluice, see Proposals.
	_expect(lines.slice(-Folk.IDEA.size()) == Folk.IDEA and facts.get_fact(PathDecision.LANE_IDEA), "the farmhand has an idea: %s" % lines)
	await _use_person(&"orchardist")
	await _choose(Folk.PROPS_ANSWERS[0])
	_expect(not facts.get_fact(PathDecision.PROPS), "the trees may be left alone")
	await _use_person(&"orchardist")
	await _choose(Folk.PROPS_ANSWERS[1])
	await _finish_talking()
	_expect(facts.get_fact(PathDecision.PROPS), "or asked for")
	for part: StringName in OldPath.LOADS:
		_expect(not PathDecision.has_lane_parts(facts), "something is still missing")
		var hour := main.session.clock.seconds + main.session.clock.day * WorldClock.DAY_SECONDS
		await _use(_beside(OldPath.LOADS[part].place))
		await _choose(OldPath.LOADS[part].yes)
		await _seconds(2.0)
		_expect(OldPath.LOADS[part].done in await _read_all() and facts.get_fact(part), "%s is carried" % part)
		var later := main.session.clock.seconds + main.session.clock.day * WorldClock.DAY_SECONDS
		_expect(later >= hour + OldPath.WORK_SECONDS, "which is work and takes time")
	_expect(PathDecision.has_lane_parts(facts), "then all of it is there")
	_expect(_folk().lines_of("farmhand") == PackedStringArray([Folk.IDEA_READY]), "and the farmhand sees it")


func _test_answer(goes: String) -> void:
	var day := main.session.clock.day
	await _use(OldPath.GATE - Vector2(0, 16))
	await _choose(OldPath.OPTIONS[goes])
	await _choose(OldPath.CONFIRM[goes][1])
	await _seconds(1.0)
	_expect(PathDecision.made(main.session.world_state) == goes, "'%s' is decided" % goes)
	_expect(PathDecision.made(SaveStore.new(_path).load_save().world) == goes, "and saved")
	_expect(_text() == OldPath.WORK[goes], "days go by: %s" % _text())
	_expect(main.session.clock.day >= day + OldPath.DAYS[goes] - 1 and main.session.clock.part() == WorldClock.Part.EVENING, "and it is evening")
	_expect(not main.world._is_blocked(main.world.player.position), "the player stands on free ground")
	await _press(KEY_F)
	await _seconds(1.0)
	_expect(_text() == PathDecision.familiar_line(goes, "Wick"), "the familiar comes first: %s" % _text())
	await _press(KEY_F)
	_expect(main.dialogue._speaker.text == "Corin Vale", "then Corin has his say")
	await _finish_talking()
	_expect(main.world.player.input_enabled, "and the player walks on")
	_expect(_guide() == StoryGuide.LANDMARKS, "the guide goes on: %s" % _guide())
	await _until(func() -> bool: return main.dialogue.visible, 16.0, "the herd comes the way that it goes now")
	_expect(_text() == Herd.SEEN[goes][0], "and is told of: %s" % _text())
	await _finish_talking()
	_expect(main.session.world_state.get_fact(PathDecision.HERD_SEEN_AGAIN), "once")
	await _use(OldPath.GATE - Vector2(0, 16))
	_expect(_text() == OldPath.DECIDED[goes], "nobody is asked twice: %s" % _text())
	await _finish_talking()


# --- What has changed -------------------------------------------------------------


func _what_is_said() -> Dictionary:
	var told := {}
	for id in Folk.PEOPLE:
		told[id] = _folk().lines_of(id)
	for id in TOWN_PEOPLE:
		told[id] = main.world.get_node("TownWater").lines_of(id)
	told["corin"] = main.world.get_node("Rival")._later_lines()
	told["stall"] = main.world.get_node("BreadStall")._stall.texture
	told["journal"] = main.session.journal.decisions().size()
	return told


func _test_changes(goes: String, before: Dictionary) -> void:
	var after := _what_is_said()
	for what: String in before:
		_expect(after[what] != before[what], "'%s' changes: %s" % [goes, what])
	_expect(after.journal == before.journal + 1, "'%s' is one more page in the journal" % goes)
	var scenery: FarmScenery = main.world.get_node("Farms").scenery
	var is_open: bool = goes != PathDecision.AROUND
	_expect(_goes_straight(Vector2(484, 340), Vector2(484, 484)) == is_open, "'%s': the bank lets through: %s" % [goes, is_open])
	_expect(_goes_straight(Vector2(484, 484), Vector2(486, 780)) == is_open, "'%s': and so does the field" % goes)
	var barley := func(inside: Vector2) -> bool: return scenery.ground.letter_at(inside * 3) == FarmGround.SOWN
	_expect(barley.call(Vector2(370, 620)) == (goes != PathDecision.THROUGH), "'%s': barley beside the path" % goes)
	_expect(barley.call(Vector2(484, 620)) == (goes == PathDecision.AROUND), "'%s': and on it" % goes)
	var trees := FarmsLayout.place(goes).things(goes != PathDecision.THROUGH, is_open).filter(func(thing: Array) -> bool: return thing[2] == 738 and thing[0].begins_with("tree_") and thing[0] != "tree_stump")
	_expect(trees.size() == (0 if goes == PathDecision.LANE else 3), "'%s': the last row of the orchard: %d" % [goes, trees.size()])
	_expect(_folk().is_here("farmhand") == (goes != PathDecision.THROUGH), "'%s': the farmhand" % goes)
	_expect(_folk()._folk._people[&"farmhand"].visible == _folk().is_here("farmhand"), "who is seen only while there")
	for place in Landmarks.PLACES:
		if Landmarks.AFTER.has(place.fact):
			_expect(Landmarks.words_for(place, goes) != Landmarks.words_for(place, ""), "'%s': %s tells of it" % [goes, place.name])


## What a rest brings afterwards: bread from the full harvest, or spores from the field.
func _test_gifts(goes: String) -> void:
	var facts := main.session.world_state
	facts.set_fact(&"mill_treat_ready", false)
	main.session.heal_party()
	_expect(facts.get_fact(Stall.LOAF_READY) == (goes == PathDecision.AROUND), "'%s': a loaf is left over" % goes)
	_expect(facts.get_fact(OldPath.SPORES_READY) == (goes == PathDecision.THROUGH), "'%s': ghostcaps come up" % goes)
	_expect(facts.get_fact(&"mill_treat_ready") == (goes != PathDecision.THROUGH), "'%s': barley for biscuits" % goes)
	match goes:
		PathDecision.AROUND:
			var had := _count(Stall.LOAF)
			main.world.place_player(Stall.FEET + Vector2(0, 30))
			await _press(KEY_F)
			await _finish_talking()
			_expect(_count(Stall.LOAF) == had + 1 and not facts.get_fact(Stall.LOAF_READY), "the loaf is taken once")
		PathDecision.THROUGH:
			var had := _count(OldPath.SPORES)
			await _use(OldPath.SPORES_PLACE + Vector2(0, 12))
			await _finish_talking()
			_expect(_count(OldPath.SPORES) == had + 1 and not facts.get_fact(OldPath.SPORES_READY), "the spores are taken once")


## His later battle has somebody whom only this answer has brought.
func _test_corin(goes: String) -> void:
	var encounter := ContentCatalog.encounter(Rival.ENCOUNTERS_AGAIN[goes])
	var others := PathDecision.ANSWERS.filter(func(other: String) -> bool: return other != goes)
	var first := encounter.creatures[0].species
	for other: String in others:
		_expect(ContentCatalog.encounter(Rival.ENCOUNTERS_AGAIN[other]).creatures[0].species != first, "'%s' brings somebody else than '%s'" % [goes, other])
	main.session.party.append(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 12))
	main.world.place_player(Rival.ASIDE + Vector2(0, 45))
	await _press(KEY_F)
	_expect(_text() == PathDecision.rival_lines(goes)[0], "Corin speaks of it: %s" % _text())
	await _choose(Rival.ANSWERS[0])
	_expect(not main.battle.visible, "nobody has to battle him")
	await _finish_talking()
	await _moment()
	await _press(KEY_F)
	await _choose(Rival.ANSWERS[1])
	await _until(func() -> bool: return main.battle.visible, 3.0, "but whoever wants to can")
	_expect(main.battle.state.active(1).definition.id == first, "'%s': against %s" % [goes, first])


func _test_restart(goes: String) -> void:
	var said := _what_is_said()
	main.free()
	await _start()
	_expect(PathDecision.made(main.session.world_state) == goes, "'%s' is still so after a restart" % goes)
	var now := _what_is_said()
	for what: String in said:
		_expect(now[what] == said[what], "'%s' after a restart: %s" % [goes, what])


# --- Helpers ----------------------------------------------------------------------


func _start() -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	var facts := main.session.world_state
	# The story is over, without its last scene.
	facts.set_fact(&"familiar_name", "Wick")
	facts.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	for fact: StringName in [&"adaptation_glow", &"adaptation_burrow", &"den_found", &"adaptation_track", &"shelter_open", &"adaptation_swim", &"pond_stone_read", &"pond_ferry_seen", &"adaptation_move", &"adaptation_reveal", &"graves_stone_laid", &"spirit_seen_wader", &"fen_crossed", &"guardian_calmed", &"rival_beaten", FarmsLayout.FOUND]:
		facts.set_fact(fact, true)
	facts.set_fact(&"hollow_tree_fell", 1)
	root.add_child(main)
	await _settle()


func _folk() -> Node:
	return main.world.get_node("FarmFolk")


func _guide() -> StringName:
	return StoryGuide.step(main.session.party, main.session.world_state)


## Inside the orchard, or north of the cart.
func _beside(inside: Vector2) -> Vector2:
	return inside + Vector2(0, 8 if inside.x < 400 else -18)


## Stand at this place of the farms, in source pixels, and press the key.
## Wherever they are at this hour.
func _use_person(id: StringName) -> void:
	await _use((_folk().place_of(id) - FarmsLayout.CORNER) / 3 + Vector2(0, 12))


func _use(inside: Vector2) -> void:
	# Nobody else stands there and answers.
	for creature in main.world._creatures:
		creature.leave(1000.0)
	main.world.player.position = FarmsLayout.at(inside)
	await _physics(3)
	# Whoever was asked last at this place answers again only a moment later.
	if main.world._rests(main.world._talked_with, main.world._talked_mark):
		await _moment()
	var has_mark := main.world.mark_place() != WorldFeature.NOBODY
	await _press(KEY_F)
	_expect(has_mark == main.dialogue.visible, "a mark says whether anybody answers at %s" % inside)


func _options() -> PackedStringArray:
	var result: PackedStringArray = []
	for button: Button in main.dialogue._options.get_children():
		result.append(button.text)
	return result


## Read on until there is something to choose.
func _read_to_options() -> PackedStringArray:
	for press in 12:
		if not main.dialogue.visible or not _options().is_empty():
			break
		await _press(KEY_F)
	return _options()


func _choose(option: String) -> void:
	var options := await _read_to_options()
	var index := options.find(option)
	_expect(index >= 0, "'%s' is offered: %s" % [option, options])
	for step in maxi(index, 0):
		await _press(KEY_S)
	await _press(KEY_F)


func _read_all() -> PackedStringArray:
	var lines: PackedStringArray = []
	for press in 20:
		if not main.dialogue.visible:
			break
		lines.append(_text())
		await _press(KEY_F)
	return lines


func _finish_talking() -> void:
	await _read_all()


func _goes_straight(from: Vector2, to: Vector2) -> bool:
	for index in 201:
		if main.world._is_blocked(FarmsLayout.at(from.lerp(to, index / 200.0))):
			return false
	return true


func _count(item: StringName) -> int:
	var entry := main.session.inventory.find_entry(item)
	return entry.quantity if entry != null else 0


func _text() -> String:
	return main.dialogue._message.text if main.dialogue.visible else ""


func _until(check: Callable, seconds: float, label: String) -> void:
	for tick in ceili(seconds * 60):
		if check.call():
			return
		await _physics(1)
	_expect(false, label)


func _seconds(seconds: float) -> void:
	await _physics(ceili(seconds * 60))


func _physics(ticks: int) -> void:
	for tick in ticks:
		await physics_frame


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _settle() -> void:
	await process_frame
	await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)

## Whoever has just talked answers the same player again only a moment later.
func _moment() -> void:
	for frame in ceili(ExplorationWorld.TALKED_SECONDS * 60) + 1:
		await process_frame
