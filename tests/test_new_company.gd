extends SceneTree
## Four things that three new players missed, see design/verification/new-company/: a new
## friend is seen for a moment, a heart never answers with a battle, the woods are not empty
## after a lost battle, and the goal at the top fits the place where the player stands.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const HandFeeding := preload("res://src/world/features/hand_feeding.gd")
const State := CreatureBehavior.State
const CLEARING := Vector2(1180, 470)
const PASTURE := Vector2(1100, 640)
## Nobody waits longer than this for a friend who has joined.
const PATIENCE := 5.0

var failures := 0
var _main: Main
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_company_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _test_friend_is_seen()
	await _test_nobody_is_held_up()
	await _test_friend_goes_to_the_sanctuary()
	await _test_heart_asks_first()
	await _test_too_strong()
	await _test_nobody_is_missing_after_a_defeat()
	await _test_goal_fits_the_place()
	await _test_stone_that_the_familiar_knows()
	_folder = null
	print("new company: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- A new friend stays a moment ----------------------------------------------


func _test_friend_is_seen() -> void:
	await _start()
	await _win_over_mossling()
	var guest := _guest()
	_expect(guest != null and guest.friend == _main.session.party[1], "the new friend is still there")
	if guest == null:
		_end()
		return
	_expect(_main.world.player.input_enabled, "while the player may walk")
	var stays := 0
	var frames := 0
	while _guest() != null and frames < 60 * PATIENCE:
		var is_beside := guest.feet().distance_to(_main.world.player.position) < 80.0
		stays += int(is_beside and guest.waits_for_player() and guest.modulate.a == 1.0)
		frames += 1
		await physics_frame
	_expect(stays >= 90, "it stands beside the player with a heart, for %d steps" % stays)
	_expect(_guest() == null, "and is out of sight after %.1f seconds" % (frames / 60.0))
	_end()


func _test_nobody_is_held_up() -> void:
	await _start()
	await _win_over_mossling()
	_expect(_guest() != null, "a new friend stands there")
	var from := _main.world.player.position
	# To the east nothing stands in the way.
	Input.action_press("move_right")
	await _physics(90)
	Input.action_release("move_right")
	var walked := _main.world.player.position.distance_to(from)
	_expect(walked > 300.0, "whoever walks on is not stopped: %d" % walked)
	_expect(_guest() == null, "and the friend has come along")
	_end()


func _test_friend_goes_to_the_sanctuary() -> void:
	await _start()
	while _main.session.party.size() < GameSession.MAX_PARTY_SIZE:
		_main.session.party.append(_creature(&"brackenewt", 6))
	_main.world.place_player(CLEARING)
	await _physics(2)
	var friend := _creature(&"mossling", 3)
	_expect(not _main.session.add_friend(friend), "the party is full")
	_expect(_guest() != null, "but the new friend is seen")
	if _guest() == null:
		_end()
		return
	_expect(not _main.world.creature_named("Mossling").visible, "and only once")
	var last := Vector2.ZERO
	for frame in 60 * int(PATIENCE):
		if _guest() == null:
			break
		last = _guest().feet()
		await physics_frame
	var clinic := ExplorationWorld.CLINIC_DOOR
	_expect(_guest() == null and last.distance_to(clinic) < CLEARING.distance_to(clinic) - 60.0, "it has gone ahead towards the clinic: %s" % last)
	_end()


# --- A heart is no battle -----------------------------------------------------


func _test_heart_asks_first() -> void:
	await _start()
	var ram := _main.world.creature_named("Ringram")
	# The ring it lives in is known. Before that, the ring is looked at first.
	for fact in FarmsLayout.LANDMARKS:
		_main.session.world_state.set_fact(fact, true)
	_main.world.place_player(ram.feet() + Vector2(0, 90))
	await _until(func() -> bool: return ram.waits_for_player() and ram.is_in_reach())
	await _key(KEY_F)
	_expect(not _main.battle.visible and _main.dialogue.visible, "the ram asks, and does not battle")
	_expect(_options() == [HandFeeding.LEAVE, HandFeeding.BATTLE], "it can be left: %s" % [_options()])
	_expect(_main.dialogue._message.text.contains("much too strong"), "and it is said how strong it is: %s" % _main.dialogue._message.text)
	await _key(KEY_F)
	_expect(_main.dialogue.visible, "one press too many answers nothing")
	await create_timer(HeldKeys.SETTLE_SECONDS).timeout
	await _key(KEY_F)
	_expect(not _main.battle.visible and _main.world.player.input_enabled, "and then the first answer leaves it")
	_expect(ram._sign.picture() != CreatureSign.PICTURES[State.WAIT], "nobody can win it over, so it shows no heart")

	# The same for everybody who comes over at any hour.
	for creature: VisibleCreature in _main.world._creatures:
		if not creature.spawn.roams:
			continue
		creature.behavior_rules._enter(State.WAIT)
		_main.world.meet(creature)
		await process_frame
		_expect(_main.dialogue.visible and not _main.battle.visible, "%s asks" % creature.name)
		_expect(_options().has(HandFeeding.LEAVE), "%s can be left" % creature.name)
		await _leave()
	_end()


## Whoever is much too strong is announced, also when it attacks. A fair match begins at once.
func _test_too_strong() -> void:
	await _start()
	var moth := _main.world.creature_named("Gloamoth")
	moth.level = 14
	_main.world.meet(moth, true)
	await process_frame
	_expect(_main.dialogue.visible and _main.dialogue._message.text.contains("much too strong"), "it is said before the battle")
	await _leave()
	_expect(not _main.battle.visible and _main.world._wild._safe_seconds > 5.0, "whoever leaves is let go")
	_main.world.meet(moth, true)
	await process_frame
	await create_timer(HeldKeys.SETTLE_SECONDS).timeout
	await _key(KEY_S)
	await _key(KEY_F)
	_expect(_main.battle.visible, "whoever wants to may battle")
	await _until(func() -> bool: return _main.battle.menu.get_child_count() > 0)
	(_main.battle.menu.get_node("Withdraw") as BattleButton).pressed.emit()
	await _until(func() -> bool: return not _main.battle.visible)
	await _physics(2)
	var vole := _main.world.creature_named("Cindervole")
	_main.world.meet(vole)
	await process_frame
	_expect(_main.battle.visible and not _main.dialogue.visible, "a fair match needs no question")
	_end()


# --- After a lost battle ------------------------------------------------------


func _test_nobody_is_missing_after_a_defeat() -> void:
	await _start()
	# One was battled just before, and one ran away.
	var moss := _main.world.creature_named("Mossling")
	moss.start_encounter()
	await _until(func() -> bool: return _main.battle.menu.get_child_count() > 0)
	(_main.battle.menu.get_node("Withdraw") as BattleButton).pressed.emit()
	await _until(func() -> bool: return not _main.battle.visible)
	var wide := _main.world.creature_named("Srmimilghel")
	wide.leave(WildCreatures.HIDE_SECONDS)
	var vole := _main.world.creature_named("Cindervole")
	vole.start_encounter()
	_main.battle.state.active(0).current_hp = 1
	_main.battle.state.active(1).definition = _main.battle.state.active(1).definition.duplicate()
	_main.battle.state.active(1).definition.speed = 200
	while _main.battle.visible:
		if _main.battle.menu.get_child_count() > 0 and not _main.battle.state.active(0).is_fainted():
			_main.battle.state.active(0).current_hp = 1
			_main.battle._chosen.emit(_main.battle.state.available_actions(0)[0])
		await process_frame
	while _main.dialogue.visible:
		await _key(KEY_F)
	_expect(ClinicInside.area_at(_main.world.player.position) == ClinicInside.Area.ROOM, "the battle was lost")
	# The first step out of the door.
	_main.world.place_player(ExplorationWorld.CLINIC_DOOR)
	await _physics(30)
	for creature: VisibleCreature in [moss, wide, vole]:
		_expect(not creature.is_away and creature.visible and creature.self_modulate.a == 1.0, "%s is to be seen" % creature.name)
	_expect(moss.is_tired() and vole.is_tired() and wide.can_battle(), "whoever has battled rests first")
	_expect(_main.world.creature_named("Gloamoth").can_battle(), "others can be met")
	_main.world.place_player(vole.feet() - Vector2(50, 0))
	await _physics(5)
	await _key(KEY_F)
	_expect(_main.dialogue.visible and _main.dialogue._message.text == HandFeeding.TIRED, "it says that it is tired: %s" % _main.dialogue._message.text)
	_end()


# --- The goal at the top ------------------------------------------------------


func _test_goal_fits_the_place() -> void:
	await _start()
	var notice := _main.notice
	_main.world.place_player(Vector2(500, 500))
	await _until(func() -> bool: return notice.text == StoryGuide.LINES[StoryGuide.FIRST_FRIEND])
	_main.world.place_player(FarmsLayout.at(PASTURE))
	await _physics(3)
	_expect(notice.text == StoryGuide.FRIEND_LINES[&"lambcap"], "at the farms the first friend is the one there: %s" % notice.text)
	_main.world.place_player(Vector2(500, 500))
	_main.session.party.append(_creature(&"mossling", 4))
	_main.session.world_state.set_fact(&"befriended_mossling", true)
	notice.text = ""
	await _until(func() -> bool: return notice.text == StoryGuide.LINES[StoryGuide.POOL])
	_main.world.place_player(FarmsLayout.at(PASTURE))
	# There may be news from the journal, but no goal.
	var goals := 0
	for step in 600:
		await physics_frame
		goals += int(notice.text == StoryGuide.LINES[StoryGuide.POOL] and step > 2)
	_expect(goals == 0, "nobody at the farms is sent to the pool: %d steps" % goals)
	notice.add("A note")
	await _until(func() -> bool: return notice.text == "A note")
	_main.pause.open()
	_expect(_main.pause._hint.text == StoryGuide.LINES[StoryGuide.POOL], "whoever asks is told the goal")
	_main.pause.hide()
	_main.world.set_player_input_enabled(true)
	_main.world.place_player(Vector2(500, 500))
	await _until(func() -> bool: return notice.text == StoryGuide.LINES[StoryGuide.POOL])
	_end()


# --- A stone that does more than speak ----------------------------------------


func _test_stone_that_the_familiar_knows() -> void:
	await _start()
	var stone := FarmsLayout.at(Vector2(446, 226))
	var companion: Node2D = _main.world.get_node("Familiar").companion
	_main.world.place_player(stone + Vector2(40, 20))
	await _physics(3)
	await _key(KEY_F)
	await _physics(60)
	_expect(companion.position.distance_to(stone) < 50.0 and companion.position.x < stone.x, "the familiar has run to the stone: %s" % (companion.position - stone))
	await _key(KEY_F)
	_expect(_main.dialogue.visible and _main.dialogue._message.text.contains("Wick"), "and finds its own paw there: %s" % _main.dialogue._message.text)
	await _key(KEY_F)
	await _physics(120)
	_expect(not _main.dialogue.visible and companion.position.distance_to(_main.world.player.position) < 100.0, "then it is back")
	_end()


# --- Help ---------------------------------------------------------------------


## By hand, as a player does, until all is said.
func _win_over_mossling() -> void:
	var moss := _main.world.creature_named("Mossling")
	_main.world.place_player(CLEARING)
	await _until(func() -> bool: return moss.waits_for_player() and moss.is_in_reach())
	await _key(KEY_F)
	await create_timer(HeldKeys.SETTLE_SECONDS).timeout
	await _key(KEY_F)
	for press in 60:
		await _physics(10)
		if _main.session.party.size() > 1 and _main.world.player.input_enabled and not _main.dialogue.visible:
			break
		if _main.dialogue._entry.visible:
			# A name is taken only after a pause, see HeldKeys.
			await create_timer(HeldKeys.SETTLE_SECONDS + 0.05).timeout
		await _key(KEY_ENTER if _main.dialogue._entry.visible else KEY_F)
	_expect(_main.session.party.size() == 2, "Mossling has joined")


func _guest() -> ClinicGuest:
	var feature := _main.world.get_node_or_null("NewFriend")
	return feature.get_node_or_null("Guest") if feature != null else null


func _leave() -> void:
	await create_timer(HeldKeys.SETTLE_SECONDS).timeout
	for index in _options().find(HandFeeding.LEAVE):
		await _key(KEY_S)
	await _key(KEY_F)


func _options() -> Array:
	return _main.dialogue._options.get_children().map(func(button: Button) -> String: return button.text)


func _creature(species: StringName, level: int) -> CreatureInstance:
	return CreatureInstance.new(ContentCatalog.creature(species), level)


func _start() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	_main.save_store = SaveStore.new(_path)
	root.add_child(_main)
	await process_frame
	await process_frame


func _end() -> void:
	_main.free()
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)


func _physics(frames: int) -> void:
	for frame in frames:
		await physics_frame


## Gives up after a while, so that a failure does not hang.
func _until(check: Callable) -> void:
	for frame in 3000:
		if check.call():
			return
		await process_frame
	_expect(false, "waited in vain")


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame
	await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
