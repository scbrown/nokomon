extends SceneTree
## The creatures of the farmland in the running game, with a temporary save: where they
## live, how each is befriended, and that they fight, grow, dress and come back from a save.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const State := CreatureBehavior.State
const Nest := preload("res://src/world/features/nest_watch.gd")
const YARD := Vector2(1160, 300)
const HERE: Array[String] = ["Lambcap", "Sparchin", "Galewit", "Levinback", "Ringram"]
## Those who can become a friend at once; the others are their grown forms.
const FRIENDS: Array[String] = ["Lambcap", "Sparchin", "Galewit"]

var failures := 0
var main: Main
var wild: WildCreatures
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_farm_test")
	_path = _folder.get_current_dir().path_join("save.json")
	_test_decoy_rules()
	await _start()
	_test_places()
	await _test_lost_battle()
	await _test_lambcap()
	await _test_sparchin()
	await _test_galewit()
	await _test_all_grow_dress_and_are_saved()
	main.free()
	_folder = null
	print("farm creatures: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- Rules ---


## Without a world: it leads away from the nest, returns to stillness, and starts again.
func _test_decoy_rules() -> void:
	var nest := Vector2(500, 500)
	var home := Rect2(300, 400, 500, 240)
	var rules := DecoyBehavior.new(home, 1, nest, 6.0)
	var view := CreatureBehavior.PlayerView.new()
	view.place = Vector2(2000, 500)
	var place := nest
	for tick in 120:
		place += rules.step(0.1, place, view) * 0.1
	_expect(rules.state == State.WANDER, "nobody is near")

	view.place = nest + Vector2(200, 0)
	place = nest
	for tick in 20:
		place += rules.step(0.1, place, view) * 0.1
	_expect(rules.state == State.FLEE and place.x > view.place.x + 80, "it leads past the player, away from the nest: %s" % place)
	_expect(rules.can_be_met(), "whoever catches up meets it")
	view.still_seconds = 0.1
	for tick in 50:
		place += rules.step(0.1, place, view) * 0.1
	_expect(place.distance_to(nest) <= 1.0 and rules.state == State.SETTLED, "it goes back to one who stands still: %s" % place)
	view.still_seconds = 0.0
	rules.step(0.1, place, view)
	_expect(rules.state == State.FLEE and rules.calm == 0.0, "a step, and it begins again")
	view.still_seconds = 0.1
	for tick in 100:
		place += rules.step(0.1, place, view) * 0.1
	_expect(rules.state == State.WAIT, "in the end it trusts the player")

	rules.reset()
	view.place = nest + Vector2(30, 0)
	for tick in 200:
		place += rules.step(0.1, place, view) * 0.1
	_expect(rules.state == State.WATCH and rules.calm == 0.0, "nobody who stands on the nest is trusted")


# --- The farms ---


## Every home is at the farms, clear of the yard.
func _test_places() -> void:
	for id in HERE:
		var spawn := _creature(id).spawn
		_expect(FarmsLayout.AREA.grow(-ExplorationWorld.EDGE_MARGIN).encloses(spawn.home), "%s lives where the player can go" % id)
		_expect(not spawn.home.intersects(FarmsLayout.area(FarmsLayout.YARD)), "%s does not come into the yard" % id)
	_expect(_creature("Galewit").spawn.home.has_point(Nest.NEST), "the nest is in Galewit's home")
	_expect(FarmsLayout.area(FarmsLayout.PLOUGH).has_point(Nest.NEST), "and between the furrows")


## Whoever loses here wakes up in the clinic and leaves it into the town.
func _test_lost_battle() -> void:
	await _enter(FarmsLayout.at(YARD))
	main._wake_at_clinic("Nobody in your party could go on.")
	await _seconds(1.0)
	var player := main.world.player
	_expect(ClinicInside.area_at(player.position) == ClinicInside.Area.ROOM, "in the clinic")
	_expect(player.indoor_limits == main.world.get_node("Clinic").inside.limit_step, "with the clinic's walls")
	await _finish_talking()
	main.world.place_player(Vector2(700, 960))
	await _physics(3)
	_expect(not player.indoor_limits.is_valid() and main.world._camera.limit_right == ExplorationWorld.WORLD_SIZE.x, "and out of it into the town: %s, %s, %d" % [player.position, player.indoor_limits, main.world._camera.limit_right])
	main.session.heal_party()


# --- The creatures ---


func _test_lambcap() -> void:
	var lamb := _creature("Lambcap")
	await _enter(lamb.feet() + Vector2(-150, -60))
	await _until(func() -> bool: return lamb.behavior_rules.state == State.WAIT, 8.0, "Lambcap comes over")
	# The second of the three choices, see tests/test_hand_feeding.gd.
	await _press(KEY_F)
	await _seconds(HeldKeys.SETTLE_SECONDS)
	for key: Key in [KEY_S, KEY_F]:
		await _press(key)
	_expect(main.battle.visible and main.battle.state.active(1).definition.id == &"lambcap", "they meet")
	await _choose("Offer Food")
	await _after_joining(&"lambcap")


func _test_sparchin() -> void:
	var urchin := _creature("Sparchin")
	await _enter(urchin.feet() + Vector2(0, 250))
	_expect(urchin.behavior == "wary", "Sparchin is wary")
	main.world.start_encounter(urchin)
	await _choose("Offer Food")
	await _menu()
	_expect(main.battle.visible and main.session.party.size() == 2, "a fresh Sparchin refuses food")
	main.battle.state.active(1).current_hp = 5
	main.battle.state.active(0).current_hp = main.battle.state.active(0).max_hp()
	wild._met = urchin
	await _choose("Offer Food")
	await _after_joining(&"sparchin")


func _test_galewit() -> void:
	var bird := _creature("Galewit")
	var feature := main.world.get_node("NestWatch")
	_expect(bird.behavior_rules is DecoyBehavior, "Galewit has rules of its own")
	# Food does not win it.
	await _enter(FarmsLayout.at(YARD))
	main.world.start_encounter(bird)
	await _choose("Offer Food")
	await _menu()
	_expect(main.battle.visible, "it refuses food even when it could eat")
	_expect(ContentCatalog.creature(&"galewit").recruitment.hint.contains("stood quite still"), "and the hint says what to do")
	await _choose("Withdraw")
	await main.battle.hidden
	await _settle()
	bird.come_back()

	main.world.player.position = Nest.NEST + Vector2(300, 150)
	Input.action_press("move_left")
	await _until(func() -> bool: return bird.behavior_rules.state == State.FLEE, 3.0, "it leads away")
	await _physics(30)
	_expect(feature._words.visible and feature._words.text.contains("trails a wing"), "the player is told what it does")
	Input.action_release("move_left")
	await _until(func() -> bool: return bird.behavior_rules.state == State.APPROACH, 3.0, "it turns back")
	Input.action_press("move_left")
	await _physics(3)
	Input.action_release("move_left")
	await _physics(2)
	_expect(feature._words.text.begins_with("Too soon"), "a step is too soon: %s" % feature._words.text)
	await _until(func() -> bool: return main.dialogue.visible, 12.0, "it comes back and joins")
	_expect(bird.feet().distance_to(Nest.NEST) < 2.0, "at its nest")
	await _after_joining(&"galewit")


## The end of a meeting: summary, name, thanks. Then the friend is there and saved.
func _after_joining(id: StringName) -> void:
	for press in 60:
		await _settle()
		if main.world.player.input_enabled and not main.dialogue.visible and not main.progress.visible and not main.battle.visible:
			break
		# A name or a choice takes a key only after a pause, see HeldKeys.
		if main.dialogue._entry.visible or main.dialogue._options.get_child_count() > 0:
			await _physics(ceili(HeldKeys.SETTLE_SECONDS * 60) + 3)
		await _press(KEY_ENTER if main.dialogue.visible else KEY_F)
	_expect(main.world.player.input_enabled, "the player walks on after %s" % id)
	_expect(main.session.party.any(func(friend: CreatureInstance) -> bool: return friend.definition.id == id), "%s joins" % id)
	_expect(_creature(String(id).to_pascal_case()).is_away, "%s has left its place" % id)
	var saved := SaveStore.new(_path).load_save()
	_expect(saved.party.any(func(friend: CreatureInstance) -> bool: return friend.definition.id == id), "%s is saved" % id)
	_expect(saved.world.get_fact(StringName("befriended_%s" % id)) == true, "and so is that its place is empty")


## Both lines grow by the ordinary rules; all five wear everything and are read back.
func _test_all_grow_dress_and_are_saved() -> void:
	var grown := {&"sparchin": &"levinback", &"lambcap": &"ringram"}
	for friend in main.session.party:
		if not grown.has(friend.definition.id):
			continue
		var species := friend.definition
		friend.level = species.evolution_level
		var form := ProgressRules.next_form(friend)
		_expect(form != null and form.id == grown[species.id], "%s becomes %s" % [species.id, grown[species.id]])
		ProgressRules.evolve(friend, form)
	for id: StringName in [&"sparchin", &"lambcap"]:
		main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(id), 4))
	var worn := {}
	for friend in main.session.party + main.session.sanctuary:
		if friend.definition.id not in [&"sparchin", &"levinback", &"lambcap", &"ringram", &"galewit"]:
			continue
		friend.wear(&"bowler_hat")
		friend.wear(&"knitted_scarf")
		worn[friend.definition.id] = true
		_expect(friend.cosmetics.size() == 2, "%s wears a hat and a scarf" % friend.definition.id)
		var size := friend.definition.battle_texture.get_size()
		_expect(AttachmentPoints.cosmetic_rects(Rect2(Vector2.ZERO, size), size, friend.definition.id, &"idle", 1, friend.cosmetics).size() == 2, "and both are drawn on it")
		friend.cosmetics.clear()
	_expect(worn.size() == 5, "all five are here: %s" % [worn.keys()])
	# There is one of each, so the saved game has them on different friends.
	var outfits: Array[StringName] = [&"bowler_hat", &"knitted_scarf", &"straw_boater", &"brass_bell_collar", &"copper_goggles"]
	for friend in main.session.party + main.session.sanctuary:
		if worn.has(friend.definition.id):
			friend.wear(outfits.pop_back())
	main.session.save()
	var before := main.session.party.map(_describe) + main.session.sanctuary.map(_describe)
	main.free()
	await _start()
	var after := main.session.party.map(_describe) + main.session.sanctuary.map(_describe)
	_expect(after == before, "the same friends after a restart: %s, before %s" % [after, before])
	for id in FRIENDS:
		_expect(_creature(id).is_away, "%s is not at the farms any more" % id)


func _describe(friend: CreatureInstance) -> Array:
	return [friend.definition.id, friend.nickname, friend.level, friend.current_hp, friend.equipped_moves, friend.cosmetics]


# --- Helpers ---


func _start() -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	# No opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	await _settle()
	wild = main.world._wild


## Stand at this place of the world.
func _enter(place: Vector2) -> void:
	main.world.player.position = place
	await _physics(3)


func _creature(node_name: String) -> VisibleCreature:
	return wild.get_node(node_name)


func _until(done: Callable, seconds: float, label: String) -> void:
	for tick in ceili(seconds * 60):
		if done.call():
			return
		await _physics(1)
	_expect(done.call(), label)


func _seconds(seconds: float) -> void:
	await _physics(ceili(seconds * 60))


func _physics(ticks: int) -> void:
	for tick in ticks:
		await physics_frame


func _menu() -> void:
	while main.battle.visible and main.battle.menu.get_child_count() == 0:
		if main.battle._sign.text.contains("GO ON"):
			# A refusal waits until it has been read.
			await _press(KEY_F)
		await process_frame


func _choose(command: String) -> void:
	await _menu()
	(main.battle.menu.get_node(command) as Button).pressed.emit()
	await _settle()


func _finish_talking() -> void:
	for press in 20:
		if not main.dialogue.visible:
			return
		await _press(KEY_F)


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
