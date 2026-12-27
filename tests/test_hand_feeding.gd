extends SceneTree
## Walks up to a wild creature that waits with a heart and offers it food by hand: no
## battle, a friend with a name, EXP and a save. The battle stays possible, leaving
## costs nothing, and whoever is not ready for food is met as before.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

const State := CreatureBehavior.State
## The Mossling's clearing.
const CLEARING := Vector2(1180, 470)

var failures := 0
var _main: Main
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_hand_test")
	_path = _folder.get_current_dir().path_join("save.json")
	_test_same_rules()
	await _test_a_friend()
	await _test_battle_and_leaving()
	await _test_without_food()
	await _test_not_ready()
	_folder = null
	print("hand feeding: %d failure(s)" % failures)
	quit(1 if failures else 0)


## From the hand a treat counts exactly as in a battle.
func _test_same_rules() -> void:
	for spawn in ContentCatalog.spawns():
		var species := ContentCatalog.creature(spawn.creature)
		if species.recruitment == null:
			continue
		for hp: float in [1.0, 0.7, 0.4, 0.1]:
			var wild := CreatureInstance.new(species, 5)
			wild.current_hp = maxi(1, int(wild.max_hp() * hp))
			var by_hand := species.recruitment.accepts_treat(wild)
			var party: Array[CreatureInstance] = [CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5)]
			var state := BattleState.create(party, [wild] as Array[CreatureInstance], BattleState.Kind.WILD)
			state.submit(BattleAction.offer())
			_expect(by_hand == (state.result() == &"befriended"), "%s at %d %% of its HP" % [species.id, hp * 100])


func _test_a_friend() -> void:
	await _start()
	var moss := await _meet_mossling()
	_expect(_main.dialogue.visible and not _main.battle.visible, "a question and no battle")
	_expect(_options() == ["Offer a Moss Biscuit", "Battle it", "Leave it be"], "what one can do: %s" % [_options()])
	var treats := _treats()
	var leader := _main.session.party[0]
	await _key(KEY_F)
	_expect(not _main.dialogue.visible and not _main.world.player.input_enabled, "it eats, and the player waits")
	# Another key while it eats begins nothing.
	await _key(KEY_F)
	_expect(not _main.dialogue.visible and not _main.battle.visible, "nothing else happens meanwhile")
	await _until(func() -> bool: return _main.dialogue.visible)
	var place := _main.world.player.position
	var familiar: Node2D = _main.world.get_node("Familiar").companion
	_expect(is_equal_approx(moss.feet().y, place.y) and absf(moss.feet().x - place.x) > 50.0, "it eats beside the player: %s" % [moss.feet() - place])
	_expect(moss.feet().distance_to(familiar.position) > 50.0, "and the familiar does not hide it")
	_expect(_treats() == treats, "nothing is lost if the game is closed now")
	await _until_asked()
	await _key(KEY_BACKSPACE)
	await _type("Fern")
	await _key(KEY_ENTER)
	_expect(_treats() == treats - 1, "one treat is eaten")
	_expect(_main.session.party.size() == 2 and _main.session.party[1].nickname == "Fern", "Fern has joined")
	_expect(_main.session.party[1].level == moss.level, "at its own level")
	_expect(_main.progress.visible and leader.experience == ProgressRules.EXP_PER_LEVEL * moss.level, "whoever leads gets the EXP: %d" % leader.experience)
	_expect(not _main.battle.visible and moss.is_away, "without a battle, and it is gone from the clearing")
	while _main.progress.visible:
		await _key(KEY_F)
	_expect(_main.dialogue._message.text.contains("joins your party"), "and says so: %s" % _main.dialogue._message.text)
	await _key(KEY_F)
	_expect(_main.dialogue.visible and _main.dialogue._message.text.contains("look at your party"), "the first friend: what to do with a party")
	while _main.dialogue.visible:
		await _key(KEY_F)
	_expect(_main.world.player.input_enabled, "then the world goes on")
	var journal := _main.session.journal
	_expect(journal.has_befriended(&"mossling") and journal.how(&"mossling").contains("came up to you"), "the journal knows how: %s" % journal.how(&"mossling"))
	_expect(not journal.has_battled(&"mossling"), "and that there was no battle")
	_main.free()
	var saved := SaveStore.new(_path).load_save()
	_expect(saved.party.size() == 2 and saved.party[1].nickname == "Fern", "all of it is saved")
	_expect(saved.world.get_fact(&"befriended_mossling"), "also that it lives there no more")
	DirAccess.remove_absolute(_path)


func _test_battle_and_leaving() -> void:
	await _start()
	var moss := await _meet_mossling()
	var treats := _treats()
	await _key(KEY_S)
	await _key(KEY_S)
	await _key(KEY_F)
	_expect(not _main.dialogue.visible and not _main.battle.visible and _main.world.player.input_enabled, "leaving it changes nothing")
	_expect(not moss.is_away and moss.waits_for_player() and _treats() == treats, "it still waits")
	await _moment()
	await _key(KEY_F)
	await create_timer(HeldKeys.SETTLE_SECONDS).timeout
	await _key(KEY_S)
	await _key(KEY_F)
	_expect(_main.battle.visible and _main.battle.state.active(1).definition.id == &"mossling", "a battle, if the player wants one")
	await _until(func() -> bool: return _main.battle.menu.get_child_count() > 0)
	(_main.battle.menu.get_node("Withdraw") as BattleButton).pressed.emit()
	await _until(func() -> bool: return not _main.battle.visible)
	_expect(_main.session.party.size() == 1, "and nobody has joined")
	_end()


func _test_without_food() -> void:
	await _start()
	for entry in _main.session.inventory.entries_for_category(InventoryItemDefinition.Category.TREATS):
		_main.session.inventory.remove_item(entry.definition.id, entry.quantity)
	await _meet_mossling()
	_expect(_options() == ["Leave it be", "Battle it"], "without food the first choice is harmless: %s" % [_options()])
	_expect(_main.dialogue._message.text.contains("no food"), "and the reason is given")
	await _key(KEY_F)
	_expect(_main.world.player.input_enabled and not _main.battle.visible, "it is left alone")
	_end()


## A wary creature has no heart: it is met as before, and food waits for the battle.
func _test_not_ready() -> void:
	await _start()
	var vole := _main.world.creature_named("Cindervole")
	_main.world.place_player(vole.feet() - Vector2(0, 40))
	await _until(func() -> bool: return vole.behavior_rules.state == State.SETTLED)
	await _key(KEY_F)
	_expect(_main.battle.visible and not _main.dialogue.visible, "Cindervole is met in a battle")
	_end()


## Stand still in the clearing until it has come, and press the key.
func _meet_mossling() -> VisibleCreature:
	var moss := _main.world.creature_named("Mossling")
	_main.world.place_player(CLEARING)
	await _until(func() -> bool: return moss.waits_for_player() and moss.is_in_reach())
	await _key(KEY_F)
	# Pressed twice in a hurry.
	await _key(KEY_F)
	_expect(_main.dialogue.visible and not _options().is_empty(), "one press too many chooses nothing")
	await create_timer(HeldKeys.SETTLE_SECONDS).timeout
	return moss


func _until_asked() -> void:
	while not _main.dialogue._entry.visible:
		await _key(KEY_F)
	await create_timer(1.0).timeout


func _type(text: String) -> void:
	for letter in text:
		await _key(OS.find_keycode_from_string(letter.to_upper()), letter.unicode_at(0))


func _treats() -> int:
	var count := 0
	for entry in _main.session.inventory.entries_for_category(InventoryItemDefinition.Category.TREATS):
		count += entry.quantity
	return count


func _options() -> Array:
	return _main.dialogue._options.get_children().map(func(button: Button) -> String: return button.text)


func _start() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	_main.save_store = SaveStore.new(_path)
	root.add_child(_main)
	await process_frame
	await process_frame


func _end() -> void:
	_main.free()
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)


## Gives up after a while, so that a failure does not hang.
func _until(check: Callable) -> void:
	for frame in 3000:
		if check.call():
			return
		await process_frame
	_expect(false, "waited in vain")


func _key(code: Key, letter := 0) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.unicode = letter if pressed else 0
		event.pressed = pressed
		Input.parse_input_event(event)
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
