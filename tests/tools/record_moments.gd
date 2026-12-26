extends SceneTree
## The moving pictures of the README and the book: single frames of the running game, with a
## temporary save, fifteen for each second.
##
##     godot --path . --resolution 640x360 --fixed-fps 60 --script res://tests/tools/record_moments.gd -- <folder> <moment>
##
## The moments are those in _film(). scripts/shown.py makes them all and puts the frames
## together.

const Drove := preload("res://src/world/features/drove.gd")
const Guardian := preload("res://src/world/features/guardian.gd")
const Pond := preload("res://src/world/features/pond.gd")
const Fen := preload("res://src/world/features/fen.gd")
const State := CreatureBehavior.State
const WALKS: Array[String] = ["move_left", "move_right", "move_up", "move_down"]
const FRAME_EVERY := 4
const TOWN := Vector2(560, 560)
const CLEARING := Vector2(1180, 470)
## So long the whole day takes in the picture.
const DAY_SECONDS := 9.0

var _folder: String
var _main: Main
var _temporary: DirAccess
var _records := false
var _frame := 0
var _taken := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(640, 360)
	# Only what is kept is drawn, so that it is quick without a graphics card.
	RenderingServer.render_loop_enabled = false
	process_frame.connect(_record)
	await _film(OS.get_cmdline_user_args()[1])
	_records = false
	_main.free()
	_temporary = null
	quit()


func _film(moment: String) -> void:
	match moment:
		"day":
			await _day()
		"friend":
			await _friend()
		"battle":
			await _battle()
		"feed":
			await _feed()
		"charge":
			await _charge()
		"track":
			await _track()
		"meadow":
			await _meadow()
		"befriend":
			await _befriend()
		"raft":
			await _raft()
		"cleft":
			await _cleft()
		"along":
			await _along()
		"crown":
			await _crown()
		"herd":
			await _herd()
		"fen":
			await _fen()
		"asks":
			await _asks()


func _day() -> void:
	await _start(2, 0, TOWN)
	_main.world._wild.set_physics_process(false)
	var clock := _main.session.clock
	_records = true
	var steps := int(DAY_SECONDS * 60.0)
	for step in steps:
		clock.seconds = WorldClock.DAY_SECONDS * float(step) / steps
		clock.turned.emit()
		await process_frame


## A Mossling comes over, takes a treat from the hand and gets a name. Then Corin introduces himself.
func _friend() -> void:
	await _start(2, 40, CLEARING)
	var moss := _main.world.creature_named("Mossling")
	_main.world.place_player(moss.position + Vector2(-70, 0))
	_records = true
	while not (moss.waits_for_player() and moss.is_in_reach()):
		await process_frame
	await _wait(0.8)
	await _key(KEY_F)
	await _wait(1.4)
	await _key(KEY_F)
	while not _main.dialogue.visible:
		await process_frame
	# What it says about this is cut, and the numbers after it as well.
	_records = false
	await _wait(1.0)
	await _key(KEY_F)
	await _wait(1.6)
	await _key(KEY_F)
	await _wait(0.6)
	_records = true
	await _wait(0.4)
	for letter in "Fern":
		await _key(OS.find_keycode_from_string(letter.to_upper()), letter.unicode_at(0))
		await _wait(0.15)
	await _wait(0.6)
	await _key(KEY_ENTER)
	_records = false
	await _wait(1.0)
	while _main.progress.visible:
		await _key(KEY_F)
		await _wait(0.8)
	await _wait(1.0)
	_records = true
	await _wait(1.6)
	await _key(KEY_F)
	_records = false
	while _main.dialogue.visible:
		await _wait(1.0)
		await _key(KEY_F)
	var corin: Vector2 = _main.world.get_node("Rival")._corin.position
	_main.world.place_player(corin + Vector2(110, 6))
	await _wait(0.5)
	_records = true
	Input.action_press("move_left")
	while _main.world.player.position.x > corin.x + 42.0:
		await process_frame
	Input.action_release("move_left")
	await _wait(0.3)
	await _key(KEY_F)
	await _wait(3.0)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _key(code: Key, letter := 0) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.unicode = letter if pressed else 0
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


## Puddle against two of Corin's, as in capture_switching.gd.
func _battle() -> void:
	await _start(2, 200, TOWN)
	var screen := _main.battle
	var newt := CreatureInstance.new(ContentCatalog.creature(&"brackenewt"), 8, "Puddle")
	newt.equip([&"undertow", &"pond_slap", &"still_pool"])
	var friends: Array[CreatureInstance] = [newt, CreatureInstance.new(ContentCatalog.creature(&"mossling"), 8, "Button")]
	var rivals: Array[CreatureInstance] = [
		CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 9, "Clinker"),
		CreatureInstance.new(ContentCatalog.creature(&"gloamoth"), 7, "Lantern"),
	]
	screen.fight(friends, rivals, BattleState.Kind.RIVAL, _main.session.inventory)
	await _until_asked(screen)
	_records = true
	await create_timer(0.8).timeout
	for move: StringName in [&"pond_slap", &"undertow"]:
		screen._chosen.emit(BattleAction.use_move(move))
		await process_frame
		await _until_asked(screen)
	await create_timer(0.6).timeout


## A curious Mossling comes over, and eats out of the hand.
func _feed() -> void:
	await _start(2, 60, Vector2(1180, 470))
	var moss := _main.world.creature_named("Mossling")
	await _until(func() -> bool: return moss.waits_for_player() and moss.is_in_reach())
	_records = true
	await _wait(1.0)
	await _key(KEY_F)
	await _wait(1.6)
	await _key(KEY_F)
	await _until(func() -> bool: return _main.dialogue.visible)
	await _wait(2.0)


## Gloamoth follows behind the player's back, stops, shivers and charges. They step aside.
func _charge() -> void:
	await _start(2, 60, Vector2(1650, 300))
	var player := _main.world.player
	var moth := _main.world.creature_named("Gloamoth")
	var rules := moth.behavior_rules
	_main.world._wild._safe_seconds = 0.0
	await _until(func() -> bool: return rules.state == State.STALK and rules.seconds > 0.8)
	_records = true
	await _until(func() -> bool: return rules.state == State.CHARGE)
	var way := moth.feet() - player.position
	var aside := "move_down" if absf(way.x) > absf(way.y) else "move_right"
	Input.action_press(aside)
	await _wait(0.8)
	Input.action_release(aside)
	await _until(func() -> bool: return rules.state == State.REST)
	await _wait(2.0)


## The familiar has its nose on prints from the night before, and is followed for a part of the way.
func _track() -> void:
	await _start(3, 6, Vector2(1836, 800), {Familiar.TRACK_FACT: true})
	await _hold("move_up", 0.2)
	await _wait(0.5)
	_records = true
	await _until(func() -> bool: return _main.world.get_node("Tracking").is_following())
	for step in int(2.6 * 60):
		_go_towards(_main.world.get_node("Familiar").companion.position, 75.0)
		await physics_frame
	_let_go()


## Friends for whom the party has no room walk about behind the clinic. One is greeted.
func _meadow() -> void:
	await _start(2, 60, TOWN)
	for guest: Array in [
		[&"mossling", "Tuft", &"straw_boater"], [&"brackenewt", "Reed", &"green_neckerchief"],
		[&"lambcap", "Dusk", &""], [&"kilnvole", "Ember", &"knitted_scarf"], [&"sparchin", "Flint", &""],
	]:
		var friend := CreatureInstance.new(ContentCatalog.creature(guest[0]), 5, guest[1])
		if guest[2] != &"":
			friend.wear(guest[2])
		_main.session.sanctuary.append(friend)
	_main.session.friends_changed.emit()
	var clinic := _main.world.get_node("Clinic")
	clinic._put_player(ClinicInside.at(ClinicInside.BY_BACK_STEP + Vector2(-90, 0)), "up")
	await _wait(3.0)
	_records = true
	await _wait(0.5)
	await _hold("move_up", 0.7)
	await _wait(1.5)
	await _hold("move_left", 0.7)
	await _wait(3.5)


## A Cindervole that is tired already takes a treat in the middle of a battle.
func _befriend() -> void:
	await _start(2, 200, Vector2(1360, 740))
	_main.session.party.assign([
		CreatureInstance.new(ContentCatalog.creature(&"brackenewt"), 8, "Puddle"),
		CreatureInstance.new(ContentCatalog.creature(&"mossling"), 8, "Button"),
	])
	var foe := CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 7)
	foe.current_hp = ceili(foe.max_hp() * 0.6)
	_main.world.battle([foe] as Array[CreatureInstance], BattleState.Kind.WILD)
	var screen := _main.battle
	await _until_asked(screen)
	_records = true
	await _wait(1.6)
	(screen.menu.get_node("Offer Food") as Button).pressed.emit()
	await _until(func() -> bool: return screen._label_of(screen._message).text.contains("wants to travel"))
	await _wait(2.0)


## The familiar swims a line across the ice pond, and the raft follows it.
func _raft() -> void:
	await _start(1, 200, PondInside.DOOR, {Pond.FOUND: true, Familiar.SWIM_FACT: true})
	var pond := _main.world.get_node("Pond")
	Input.action_press("move_down")
	await _until(func() -> bool: return pond._is_inside)
	await _wait(1.9)
	Input.action_release("move_down")
	await _wait(0.4)
	await _key(KEY_F)
	_records = true
	await _wait(3.2)
	_records = false
	await _until(func() -> bool: return pond._pond.is_line_fast)
	await _wait(0.6)
	Input.action_press("move_down")
	await _until(func() -> bool: return pond._pond.raft > 6.0)
	_records = true
	await _until(func() -> bool: return pond._pond.raft == PondInside.WAY_ACROSS)
	await _wait(0.4)
	Input.action_release("move_down")


## A line over the cleft in the Hollow, while the air rises.
func _cleft() -> void:
	await _start(2, 420, TOWN, {FarmsLayout.FOUND: true, Familiar.GLOW_FACT: true, Familiar.GLIDE_FACT: true})
	var gap: GapFeature = _main.world.get_node("CleftGap")
	_main.world.place_player(gap.stands[0])
	_main.world.player.face("right")
	await _wait(1.0)
	_records = true
	await _wait(0.5)
	await _key(KEY_F)
	await _until(func() -> bool: return gap.is_ready() or _main.dialogue.visible)
	await _wait(0.4)


## Drovewyrm behind the player, on the lower path.
func _along() -> void:
	var facts := {&"burrow_stones_cleared": 2, Familiar.BURROW_FACT: true}
	for fact in Drove.SIGNS:
		facts[fact] = true
	await _start(2, 60, Vector2(1482, 906), facts)
	var drove := _main.world.get_node("Drove")
	for creature in _main.world._wild.creatures:
		if creature != drove._wyrm:
			creature.leave(INF)
	_main.world.player.face("right")
	await _until(func() -> bool: return drove._up > 4.0)
	Input.action_press("move_left")
	await _until(func() -> bool: return _main.world.player.position.x <= 1300.0)
	Input.action_release("move_left")
	await _wait(1.0)
	_records = true
	for part in 2:
		await _hold("move_left", 0.5)
		await _wait(2.2)
	await _hold("move_left", 0.4)
	await _wait(1.0)


## What becomes of a blow while Antlermoth holds its crown low.
func _crown() -> void:
	await _start(2, 200, Vector2(2350, 512), {&"adaptation_glow": true})
	var guardian := CreatureInstance.new(ContentCatalog.creature(&"antlermoth"), 13)
	guardian.current_hp = int(guardian.max_hp() * 0.45)
	var newt := CreatureInstance.new(ContentCatalog.creature(&"brackenewt"), 12, "Puddle")
	newt.equip([&"undertow", &"pond_slap", &"still_pool"])
	_main.session.party.assign([
		newt,
		CreatureInstance.new(ContentCatalog.creature(&"mossling"), 12, "Button"),
	])
	_main.world.battle([guardian] as Array[CreatureInstance], BattleState.Kind.GUARDIAN)
	var screen := _main.battle
	await _until_asked(screen)
	_records = true
	await _wait(0.8)
	screen._chosen.emit(BattleAction.use_move(&"pond_slap"))
	await process_frame
	await _until_asked(screen)
	await _wait(0.6)


## The herd comes through the arch in the railway bank at dusk.
func _herd() -> void:
	await _start(2, 200, FarmsLayout.at(Vector2(566, 492)), {
		FarmsLayout.FOUND: true, WaterDecision.FACT: WaterDecision.TOWN,
		PathDecision.HERD_SEEN: true, PathDecision.HERD_SEEN_AGAIN: true,
	}, PathDecision.THROUGH)
	_main.world.player.face("up")
	var to_arch := (380.0 - HerdWalk.NORTH.y) / HerdWalk.speed_of(PathDecision.THROUGH)
	_main.session.clock.seconds = WorldClock.start_of(WorldClock.Part.EVENING) + HerdWalk.ROUND + to_arch + 2.0
	await _wait(1.0)
	_records = true
	await _wait(8.5)


## Behind the first in the row, over the fen at night. It ends before they are on the other bank.
func _fen() -> void:
	await _start(1, 610, FenInside.DOOR + Vector2(0, 12), {
		Fen.FOUND: true, Familiar.REVEAL_FACT: true, &"spirit_seen_young": true, Fen.STONE_LAID: true, Familiar.GLOW_FACT: true,
	})
	var fen := _main.world.get_node("Fen")
	Input.action_press("move_up")
	await _until(func() -> bool: return fen._is_inside)
	Input.action_release("move_up")
	await _walk_to(FenInside.at(Vector2(300, 366)))
	await _until(func() -> bool: return _main.dialogue.visible)
	while _main.dialogue.visible:
		await _key(KEY_F)
	var walk: FenWalk = fen._fen.walk
	await _follow(walk, func() -> bool: return walk.walked >= 300.0)
	_records = true
	var ends := Engine.get_physics_frames() + int(4.2 * 60)
	await _follow(walk, func() -> bool: return Engine.get_physics_frames() >= ends)


## Antlermoth shows its pictures, and asks.
func _asks() -> void:
	await _start(3, 200, TOWN, {
		Guardian.CALMED: true, Familiar.GLOW_FACT: true, Familiar.LISTEN_FACT: true, WaterDecision.FACT: WaterDecision.POOL,
	})
	_main.world.place_player(Vector2(2436, 440))
	_main.world.player.face("up")
	await _wait(1.0)
	var listening := _main.world.get_node("Listening")
	_main.world.try_interact()
	await _wait(0.5)
	_main.dialogue._answered.emit(1)
	await _wait(0.8)
	_records = true
	for picture in 4:
		await _wait(1.4)
		listening._box._answered.emit(-1)
	await _wait(1.8)


## Where it has just walked the moss bears.
func _follow(walk: FenWalk, is_over: Callable) -> void:
	for step in 3600:
		if is_over.call() or not walk.is_under_way:
			break
		var on_way := FenWalk.nearest(FenInside.inside(_main.world.player.position))
		_go_towards(FenInside.at(FenWalk.place_at(on_way + 14.0)), 4.0)
		await physics_frame
	_let_go()


func _walk_to(place: Vector2) -> void:
	for step in 900:
		if place.distance_to(_main.world.player.position) < 8.0:
			break
		_go_towards(place, 4.0)
		await physics_frame
	_let_go()


## Hold the keys that lead there, or none within `near`.
func _go_towards(place: Vector2, near: float) -> void:
	var way := place - _main.world.player.position
	_let_go()
	if way.length() <= near:
		return
	if absf(way.x) > 5.0:
		Input.action_press("move_right" if way.x > 0.0 else "move_left")
	if absf(way.y) > 5.0:
		Input.action_press("move_down" if way.y > 0.0 else "move_up")


func _let_go() -> void:
	for way in WALKS:
		Input.action_release(way)


func _hold(way: String, seconds: float) -> void:
	Input.action_press(way)
	await _wait(seconds)
	Input.action_release(way)


func _until(reached: Callable) -> void:
	for step in 3600:
		if reached.call():
			return
		await physics_frame
	push_error("this never came: %s" % reached)
	quit(1)


func _until_asked(screen: BattleScreen) -> void:
	while screen.menu.get_child_count() == 0 or screen._settling > 0.0:
		await process_frame


func _start(day: int, seconds: float, place: Vector2, facts := {}, old_path := "") -> void:
	_temporary = DirAccess.create_temp("nokomon_moments")
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_temporary.get_current_dir().path_join("save.json"))
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	for fact: StringName in facts:
		_main.session.world_state.set_fact(fact, facts[fact])
	if not old_path.is_empty():
		PathDecision.make(_main.session.world_state, old_path)
	_main.session.clock.day = day
	_main.session.clock.seconds = seconds
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	_main.world.place_player(place)
	_main.world._wild._safe_seconds = 100.0
	# What the town says when somebody arrives is over.
	for frame in 420:
		await process_frame


func _record() -> void:
	if not _records:
		return
	_frame += 1
	if _frame % FRAME_EVERY:
		return
	RenderingServer.force_draw(false)
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	if picture.save_png(_folder.path_join("%04d.png" % _taken)) != OK:
		push_error("Cannot save a frame in " + _folder)
	_taken += 1
