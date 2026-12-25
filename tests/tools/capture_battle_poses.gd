extends SceneTree
## Pictures of the poses and the weight of a battle in the running game, into an
## existing folder. Each picture is a sheet: a row for each creature or case, and from
## left to right the moments of what happens. Only the field is shown, without the cards.
## Give one or more of: blows_1, blows_2, blows_3, others_1, others_2, others_3, dressed,
## dressed_farmland, worn, weights, arrivals, drovewyrm, hodmadross, tarrier.
##
##     godot --path . --resolution 640x360 --fixed-fps 60 \
##         --script tests/tools/capture_battle_poses.gd -- /tmp/pictures blows_1 weights
##
## "film" plays one turn for --write-movie turn.avi --fixed-fps 30, and "motion" shows how
## six creatures stand ready and move between their poses.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const FIRST_HALF: Array[StringName] = [&"mossling", &"cindervole", &"gloamoth", &"brackenewt", &"ampust"]
const SECOND_HALF: Array[StringName] = [&"mossbarrow", &"kilnvole", &"mirewarden", &"antlermoth", &"srmimilghel"]
const FARMLAND: Array[StringName] = [&"sparchin", &"levinback", &"lambcap", &"ringram", &"galewit", &"frazel"]
## Both creatures and the ground between them, in pixels of the view.
const FIELD := Rect2i(96, 60, 464, 184)
const GAP := 4
## Moments: which event, and how many seconds after its beginning, or before its end
## when it is negative.
const BLOWS: Array[Array] = [[0, 0.3], [0, -0.04], [1, 0.03], [1, 0.2], [2, 0.3], [3, 0.06], [3, 0.2]]
const OTHERS: Array[Array] = [[0, 0.1], [1, 0.2], [2, 0.4], [2, -0.2]]
const WEIGHTS: Array[Array] = [[1, 0.0], [1, 0.05], [1, 0.12], [1, 0.18], [1, 0.25], [1, 0.4]]
const ARRIVALS: Array[Array] = [[0, 0.03], [0, 0.12], [0, 0.2], [0, 0.32], [0, 0.4], [0, 0.48], [0, 0.56], [0, 0.8]]

var _folder := ""
var _main: Main
var _screen: BattleScreen


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	var args := DrawSeldom.words()
	_folder = args[0]
	root.size = Vector2i(640, 360)
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_screen = _main.battle
	Settings.shaking_and_flashes = true
	await process_frame
	for part in args.slice(1):
		await call("_" + part)
	quit()


## Every creature strikes and is hit.
func _blows_1() -> void:
	await _blows("strikes-and-is-hit-1", FIRST_HALF)


func _blows_2() -> void:
	await _blows("strikes-and-is-hit-2", SECOND_HALF)


func _blows_3() -> void:
	await _blows("strikes-and-is-hit-3", FARMLAND)


## What a creature wears goes with it, on the two hand-drawn ones as well.
func _dressed() -> void:
	await _blows("dressed", [&"ampust", &"srmimilghel", &"brackenewt"], [&"bowler_hat", &"knitted_scarf"])


## Each creature against another one of its kind, so that both sides are seen dressed.
func _dressed_farmland() -> void:
	await _blows("dressed-on-both-sides", FARMLAND, [&"bowler_hat", &"knitted_scarf"], true)


## The two that are drawn by hand, in everything that can be worn, two and two.
func _worn() -> void:
	var rows: Array[Image] = []
	var items := AttachmentPoints.accessory_ids()
	for index in items.size():
		var item := StringName(items[index])
		await _begin(&"ampust", &"srmimilghel", BattleState.Kind.WILD, "forest", [item])
		_screen._close_menu()
		_screen.state.active(1).wear(item)
		_screen.actors[1].stand(_screen.state.active(1))
		await _seconds(0.5)
		if index % 2 == 0:
			rows.append(Image.create_empty(FIELD.size.x * 2 + GAP, FIELD.size.y, false, Image.FORMAT_RGB8))
		rows[-1].blit_rect(await _field(), Rect2i(Vector2i.ZERO, FIELD.size), Vector2i((FIELD.size.x + GAP) * (index % 2), 0))
		await _end()
	_save("worn", rows)


## The last in the row: how it strikes, how it is spent, and dressed on both sides.
func _drovewyrm() -> void:
	await _all_of(&"drovewyrm")


func _hodmadross() -> void:
	await _all_of(&"hodmadross")


func _all_of(id: StringName) -> void:
	var alone: Array[StringName] = [id]
	await _blows("%s-strikes-and-is-hit" % id, alone)
	await _others("%s-instinct-and-spent" % id, alone)
	await _blows("%s-dressed-on-both-sides" % id, alone, [&"bowler_hat", &"knitted_scarf"], true)


func _tarrier() -> void:
	await _all_of(&"tarrier")


func _blows(name: String, creatures: Array[StringName], worn: Array[StringName] = [], among_themselves := false) -> void:
	var rows: Array[Image] = []
	for id in creatures:
		await _begin(id, id if among_themselves else &"cindervole", BattleState.Kind.WILD, "forest", worn)
		if among_themselves:
			for item in worn:
				_screen.state.active(1).wear(item)
			_screen.actors[1].stand(_screen.state.active(1))
		var own := _screen.state.active(0).equipped_moves[0]
		rows.append(await _row([
			_move(0, own), _damage(1, own, 1.0, 12), _move(1, &"soot_kick"), _damage(0, &"soot_kick", 1.0, 9),
		], BLOWS))
		await _end()
	_save(name, rows)


## Every creature uses its Instinct and is spent.
func _others_1() -> void:
	await _others("instinct-and-spent-1", FIRST_HALF)


func _others_2() -> void:
	await _others("instinct-and-spent-2", SECOND_HALF)


func _others_3() -> void:
	await _others("instinct-and-spent-3", FARMLAND)


func _others(name: String, creatures: Array[StringName]) -> void:
	var rows: Array[Image] = []
	for id in creatures:
		await _begin(id, &"cindervole", BattleState.Kind.WILD, "forest")
		rows.append(await _row([
			BattleEvent.new(&"move", 0, {"move": &"dew_rest", "kind": OpponentChoice.RECOVER}),
			BattleEvent.new(&"heal", 0, {"amount": 6, "hp": 15, "cause": &"dew_rest"}),
			BattleEvent.new(&"fainted", 0),
		], OTHERS))
		await _end()
	_save(name, rows)


## A hit that works very well, a usual one, a weak one, and the first without shaking
## and flashes.
func _weights() -> void:
	var rows: Array[Image] = []
	for shown: Array in [[2.0, true], [1.0, true], [0.5, true], [2.0, false]]:
		Settings.shaking_and_flashes = shown[1]
		await _begin(&"brackenewt", &"cindervole", BattleState.Kind.WILD, "forest")
		rows.append(await _row([_move(0, &"brook_spout"), _damage(1, &"brook_spout", shown[0], 6)], WEIGHTS))
		await _end()
	Settings.shaking_and_flashes = true
	_save("strong-usual-weak-calm", rows)


## Called by a tag on each side, out of the wild, and the guardian.
func _arrivals() -> void:
	var rows: Array[Image] = []
	for shown: Array in [
		[0, BattleState.Kind.WILD, &"ampust", "town"], [1, BattleState.Kind.RIVAL, &"gloamoth", "town"],
		[1, BattleState.Kind.WILD, &"mossling", "forest"], [1, BattleState.Kind.GUARDIAN, &"antlermoth", "hollow"],
	]:
		var side: int = shown[0]
		await _begin(shown[2] if side == 0 else &"brackenewt", shown[2] if side == 1 else &"cindervole", shown[1], shown[3])
		_screen.actors[side].hide()
		rows.append(await _row([BattleEvent.new(&"entered", side, {"index": 0, "hp": 20, "status": &""})], ARRIVALS))
		await _end()
	_save("arrivals", rows)


## Two turns as they are played.
func _film() -> void:
	_main.session.party.assign([_creature(&"brackenewt"), _creature(&"ampust")])
	_main.world.place_player(Vector2(1360, 740))
	_main.world.battle([_creature(&"cindervole")] as Array[CreatureInstance], BattleState.Kind.WILD)
	for turn in 2:
		await _until_menu()
		await _seconds(0.6)
		if turn == 1:
			(_screen.menu.get_node("Switch") as BattleButton).pressed.emit()
			await _seconds(0.4)
			(_screen.menu.get_node("Party1") as BattleButton).pressed.emit()
			continue
		(_screen.menu.get_node("Techniques") as BattleButton).pressed.emit()
		await _seconds(0.4)
		(_screen.menu.get_child(0) as BattleButton).pressed.emit()
	await _until_menu()
	await _seconds(0.8)


## How they stand ready and move between their poses, for --write-movie motion.avi: each of
## the six stands, strikes, is hit, uses its Instinct, is hit once more and is spent.
func _motion() -> void:
	for id: StringName in [&"mossling", &"levinback", &"cindervole", &"galewit", &"ampust", &"srmimilghel"]:
		await _begin(id, id, BattleState.Kind.WILD, "forest", [&"bowler_hat", &"knitted_scarf"])
		await _seconds(1.6)
		var own := _screen.state.active(0).equipped_moves[0]
		_screen._close_menu()
		await _screen._play([
			_move(0, own), _damage(1, own, 1.0, 12), _move(1, own), _damage(0, own, 2.0, 9),
			BattleEvent.new(&"move", 0, {"move": &"dew_rest", "kind": OpponentChoice.RECOVER}),
			BattleEvent.new(&"heal", 0, {"amount": 6, "hp": 15, "cause": &"dew_rest"}),
			_damage(1, own, 1.0, 0), BattleEvent.new(&"fainted", 1),
		] as Array[BattleEvent], "")
		await _end()


## Plays the events and takes a picture of each moment.
func _row(events: Array[BattleEvent], moments: Array[Array]) -> Image:
	var at: Array[float] = []
	var lengths: Array[float] = []
	# As long as the battle will show each of them, which depends on what comes next.
	_screen._begin_telling()
	for index in events.size():
		var line := _screen._line_of(events[index], "")
		_screen._label_of(_screen._message).text = line
		lengths.append(_screen._seconds_of(events[index], line, events[index + 1] if index + 1 < events.size() else null))
	for moment in moments:
		at.append(moment[1] if moment[1] >= 0.0 else lengths[moment[0]] + moment[1])
	var result := Image.create_empty((FIELD.size.x + GAP) * moments.size() - GAP, FIELD.size.y, false, Image.FORMAT_RGB8)
	_screen._close_menu()
	var event_index := -1
	var tween: Tween
	_screen._play(events, "")
	for index in moments.size():
		while event_index < moments[index][0] or tween.get_total_elapsed_time() < at[index] - 0.001:
			if _screen._tween != tween:
				tween = _screen._tween
				event_index += 1
				continue
			await process_frame
		result.blit_rect(await _field(), Rect2i(Vector2i.ZERO, FIELD.size), Vector2i((FIELD.size.x + GAP) * index, 0))
	while _screen._message.visible:
		await process_frame
	return result


func _field() -> Image:
	# The picture is of this very moment.
	paused = true
	for frame in 2:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	paused = false
	return image.get_region(FIELD)


func _save(name: String, rows: Array[Image]) -> void:
	var sheet := Image.create_empty(rows[0].get_width(), (FIELD.size.y + GAP) * rows.size() - GAP, false, Image.FORMAT_RGB8)
	for index in rows.size():
		sheet.blit_rect(rows[index], Rect2i(Vector2i.ZERO, rows[index].get_size()), Vector2i(0, (FIELD.size.y + GAP) * index))
	DrawSeldom.keep(self, sheet, _folder.path_join(name + ".png"))


func _begin(id: StringName, opponent: StringName, kind: BattleState.Kind, place: String, worn: Array[StringName] = []) -> void:
	var first := _creature(id)
	for item in worn:
		first.wear(item)
	_main.session.party.assign([first, _creature(&"brackenewt")])
	_main.world.battle([_creature(opponent)] as Array[CreatureInstance], kind)
	_screen._backdrop.texture = BattleArt.texture("backdrop_" + place)
	await _until_menu()


func _end() -> void:
	_screen.state._finish(&"withdrawn")
	_screen._chosen.emit(BattleAction.withdraw())
	while _screen.visible:
		await process_frame
	await process_frame


func _move(side: int, id: StringName) -> BattleEvent:
	return BattleEvent.new(&"move", side, {"move": id, "kind": OpponentChoice.STRIKE})


func _damage(side: int, cause: StringName, effectiveness: float, hp: int) -> BattleEvent:
	return BattleEvent.new(&"damage", side, {"amount": 6, "hp": hp, "cause": cause, "effectiveness": effectiveness})


func _creature(id: StringName) -> CreatureInstance:
	return CreatureInstance.new(ContentCatalog.creature(id), 8)


func _until_menu() -> void:
	while _screen.visible and _screen.menu.get_child_count() == 0:
		await process_frame


func _seconds(seconds: float) -> void:
	await create_timer(seconds).timeout
