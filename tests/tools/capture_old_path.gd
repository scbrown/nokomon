extends SceneTree
## Pictures of the old path in the running game, with a temporary save, into an existing
## folder. Each answer comes from its own start of the main scene.
##
##     godot --path . --resolution 1280x720 --script res://tests/tools/capture_old_path.gd -- <folder> [talk]
##
## In each of route, field, orchard, farmyard and stall: before, then after "open it",
## "lead them around" and "cut a lane". herd-*.png shows the whole window at dusk or at
## night, and map-*.png the whole of the farms. With "talk" it takes the way through the
## questions instead, and Corin's later battle.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const OldPath := preload("res://src/world/features/old_path.gd")
const Rival := preload("res://src/world/features/rival.gd")
const Stall := preload("res://src/world/features/bread_stall.gd")
const ANSWERS: Array[String] = ["", "through", "around", "lane"]
## What is seen, in the world, and where the player stands meanwhile.
const VIEWS := {
	"route": [Rect2(396, 270, 200, 200), Vector2(566, 340)],
	"field": [Rect2(376, 486, 220, 230), Vector2(566, 494)],
	"orchard": [Rect2(10, 610, 280, 180), Vector2(236, 752)],
	"farmyard": [Rect2(940, 140, 200, 140), Vector2(960, 262)],
}
const STALL := Rect2i(700, 690, 300, 210)
## Where the player looks on, and at what time of the round.
const LOOKOUT := {"": Vector2(566, 320), "through": Vector2(590, 566), "around": Vector2(396, 312), "lane": Vector2(566, 492)}
const GAP := 12

var _folder: String
var _path: String


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	_folder = DrawSeldom.words()[0]
	root.size = Vector2i(1280, 720)
	var temporary := DirAccess.create_temp("nokomon_old_path_pictures")
	_path = temporary.get_current_dir().path_join("save.json")
	if DrawSeldom.words().size() > 1:
		for goes: String in PathDecision.ANSWERS:
			await _talk(goes)
	else:
		await _places()
	temporary = null
	quit()


func _places() -> void:
	var parts := {}
	for goes in ANSWERS:
		await _herd(goes)
		if not (VIEWS.keys() + ["stall"]).any(DrawSeldom.wants):
			continue
		var main := _start(goes)
		main.get_node("Interface/Hud").hide()
		main.session.clock.seconds = 200.0
		for view: String in VIEWS:
			var area := FarmsLayout.area(VIEWS[view][0])
			parts.get_or_add(view, []).append(await _shoot(main, Rect2i(area), FarmsLayout.at(VIEWS[view][1])))
		parts.get_or_add("stall", []).append(await _shoot(main, STALL, Vector2(560, 880)))
		main.free()
	for view: String in parts:
		DrawSeldom.keep(self, _grid(parts[view]), _folder.path_join(view + ".png"))
	await _maps()


## The herd in the whole window, at dusk and at night.
func _herd(goes: String) -> void:
	for hour: String in ["dusk", "night"]:
		var picture := "herd-%s-%s" % [goes if not goes.is_empty() else "before", hour]
		if not DrawSeldom.wants(picture):
			continue
		var main := _start(goes)
		main.session.world_state.set_fact(PathDecision.HERD_SEEN, true)
		main.session.world_state.set_fact(PathDecision.HERD_SEEN_AGAIN, true)
		main.session.clock.day = 2
		var rounds := 1 if hour == "dusk" else 4
		main.session.clock.seconds = 360.0 + rounds * HerdWalk.ROUND + HerdWalk.seconds_to_sight(goes) + 4.0
		main.world.place_player(FarmsLayout.at(LOOKOUT[goes]))
		main.world.player.face("left")
		await create_timer(0.5).timeout
		await _save(picture)
		main.free()


func _maps() -> void:
	var size := Vector2i(FarmsLayout.SIZE) / ExplorationWorld.PIXEL
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = size
	for goes in ANSWERS:
		var scenery := FarmScenery.new(FarmsLayout.place(goes), goes != "through", goes in ["through", "lane"])
		var frame := Node2D.new()
		frame.scale = Vector2.ONE / ExplorationWorld.PIXEL
		frame.add_child(scenery)
		root.add_child(frame)
		await _save("map-" + (goes if not goes.is_empty() else "before"))
		frame.free()


## The way through the questions, as the player sees it.
func _talk(goes: String) -> void:
	var main := _start("")
	var facts := main.session.world_state
	for fact: StringName in [PathDecision.FARMER_HEARD, PathDecision.KEEPER_HEARD, PathDecision.HERD_SEEN]:
		facts.set_fact(fact, true)
	if goes == PathDecision.LANE:
		for fact in PathDecision.LANE_PARTS:
			facts.set_fact(fact, true)
	main.world.place_player(FarmsLayout.at(OldPath.GATE - Vector2(0, 16)))
	main.world.player.face("down")
	await _press(KEY_F)
	await _choose(main, OldPath.OPTIONS[goes], "talk-%s-1-choose" % goes)
	await _choose(main, OldPath.CONFIRM[goes][1], "talk-%s-2-confirm" % goes)
	await create_timer(1.0).timeout
	await _save("talk-%s-3-work" % goes)
	await _press(KEY_F)
	await create_timer(1.0).timeout
	await _save("talk-%s-4-familiar" % goes)
	await _press(KEY_F)
	await _save("talk-%s-5-corin" % goes)
	while not facts.get_fact(PathDecision.HERD_SEEN_AGAIN):
		await _press(KEY_F)
	await _save("talk-%s-6-herd" % goes)
	while main.dialogue.visible:
		await _press(KEY_F)
	main.session.party.append(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 9))
	main.session.clock.seconds = 200.0
	main.world.place_player(Rival.ASIDE + Vector2(0, 45))
	await _press(KEY_F)
	await _choose(main, Rival.ANSWERS[1], "talk-%s-7-corin-again" % goes)
	while main.battle.menu.get_child_count() == 0 or not main.battle.visible:
		await process_frame
	await _save("talk-%s-8-battle" % goes)
	main.free()


func _choose(main: Main, option: String, picture: String) -> void:
	while main.dialogue._options.get_child_count() == 0:
		await _press(KEY_F)
	await _save(picture)
	for button: Button in main.dialogue._options.get_children():
		if button.text == option:
			break
		await _press(KEY_S)
	await _press(KEY_F)


func _start(goes: String) -> Main:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	var main: Main = load("res://src/main/main.tscn").instantiate()
	var facts := main.session.world_state
	# No opening scene, and the story is over.
	facts.set_fact(&"familiar_name", "Wick")
	facts.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	for fact: StringName in [&"adaptation_glow", &"adaptation_burrow", &"den_found", &"adaptation_track", &"shelter_open", &"guardian_calmed", &"rival_beaten", FarmsLayout.FOUND]:
		facts.set_fact(fact, true)
	if not goes.is_empty():
		PathDecision.make(facts, goes)
		facts.set_fact(OldPath.SPORES_READY, goes == PathDecision.THROUGH)
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	main.world._camera.position_smoothing_enabled = false
	return main


func _shoot(main: Main, view: Rect2i, player_at: Vector2) -> Image:
	main.world.place_player(player_at)
	await create_timer(0.3).timeout
	var camera := main.world._camera
	camera.top_level = true
	camera.position = Vector2(view.get_center())
	await _frames()
	var picture := root.get_texture().get_image()
	var corner := Vector2i((main.world.get_global_transform_with_canvas() * Vector2(view.position)).round())
	camera.top_level = false
	camera.position = Vector2.ZERO
	return picture.get_region(Rect2i(corner, view.size))


## Two by two.
func _grid(parts: Array) -> Image:
	var size: Vector2i = parts[0].get_size()
	var sheet := Image.create_empty(size.x * 2 + GAP, size.y * 2 + GAP, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#172422"))
	for index in parts.size():
		var part: Image = parts[index]
		part.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(part, Rect2i(Vector2i.ZERO, size), (size + Vector2i.ONE * GAP) * Vector2i(index % 2, index / 2))
	return sheet


func _save(picture: String) -> void:
	for frame in 4:
		await process_frame
	await DrawSeldom.save(self, _folder.path_join(picture + ".png"))


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame


func _frames() -> void:
	for frame in 4:
		await process_frame
	await RenderingServer.frame_post_draw
