extends SceneTree
## Pictures of the farmland creatures from the running game, into an existing folder:
## godot --path . --resolution 1280x720 --script res://tests/tools/capture_farm_creatures.gd -- <folder>

const Lane := preload("res://src/world/features/west_lane.gd")
const Nest := preload("res://src/world/features/nest_watch.gd")
## Everybody at one scale: first forms above, grown ones and the guardian's height below.
const MIDDLES: Array[Array] = [
	[-516, -344, -172, 0, 172, 344, 516],
	[-565, -400, -230, -55, 120, 270, 480],
]
const ROWS: Array[Array] = [
	["mossling", "cindervole", "gloamoth", "brackenewt", "sparchin", "lambcap", "galewit"],
	["mossbarrow", "kilnvole", "mirewarden", "levinback", "ringram", "srmimilghel", "ampust"],
]

var _main: Main
var _folder: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	await _frames(4)
	_main.world._camera.position_smoothing_enabled = false
	_main.world.place_player(Vector2(90, 470))
	await _save("1-way-out-of-town")
	Input.action_press("move_left")
	while not ExplorationWorld.is_in_lane(_main.world.player.position):
		await process_frame
	Input.action_release("move_left")
	await _seconds(0.6)
	await _save("2-lane-by-the-plough")
	_place(Vector2(560, 420))
	await _seconds(1.6)
	await _save("3-pasture-and-hedge")
	await _nest()
	await _same_scale()
	await _battle(&"ringram", &"levinback", "7-grown-in-battle")
	await _soaked()
	await _dressed()
	quit()


func _nest() -> void:
	_main.world.player.position = Nest.NEST + Vector2(300, 60)
	Input.action_press("move_left")
	await _seconds(0.9)
	Input.action_release("move_left")
	await _save("4-leads-away")
	await _seconds(5.0)
	await _save("5-comes-back")


func _same_scale() -> void:
	_main.world.set_player_input_enabled(false)
	for creature in _main.world._creatures:
		creature.hide()
	_main.world.player.hide()
	_main.world.get_node("Familiar").hide()
	_main.get_node("Interface/Hud").hide()
	_main.world.get_node("NestWatch").hide()
	# The bird has settled by now and would speak up between the battles below.
	_main.world.get_node("NestWatch").set_physics_process(false)
	var stage := Node2D.new()
	stage.z_index = 5
	_main.world.add_child(stage)
	_place(Vector2(560, 420))
	await _frames(3)
	var middle := _main.world._camera.get_screen_center_position()
	for row in ROWS.size():
		for column in ROWS[row].size():
			var definition := ContentCatalog.creature(StringName(ROWS[row][column]))
			var creature := VisibleCreature.new()
			creature.creature_name = definition.species_name
			creature.creature_texture = definition.battle_texture
			creature.position = middle + Vector2(MIDDLES[row][column], -90 + row * 230)
			stage.add_child(creature)
	await _save("6-everybody-at-one-scale")
	stage.free()


## Brackenewt soaks the opponent, then Sparchin takes its place.
func _soaked() -> void:
	var opponent := CreatureInstance.new(ContentCatalog.creature(&"galewit"), 6)
	var sparchin := CreatureInstance.new(ContentCatalog.creature(&"sparchin"), 6, "Thistle")
	_main.session.party.assign([CreatureInstance.new(ContentCatalog.creature(&"brackenewt"), 6, "Puddle"), sparchin])
	_main.world.battle([opponent] as Array[CreatureInstance], BattleState.Kind.WILD)
	await _press("Techniques")
	await _press("Brook Spout")
	await _press("Switch")
	await _press("Party1")
	var give_up := Time.get_ticks_msec() + 30000
	var said := ""
	while not said.contains("Being Soaked"):
		if Time.get_ticks_msec() > give_up:
			push_error("Nobody said that Soaked makes it worse")
			break
		if _main.battle.menu.has_node("Techniques"):
			await _press("Techniques")
			await _press("Rail Spark")
		await process_frame
		var line := _main.battle._label_of(_main.battle._message).text
		if line != said:
			said = line
			print(said)
	await _save("8-soaked-and-electric")
	await _press("Withdraw")
	await _seconds(2.0)


func _battle(friend: StringName, foe: StringName, picture: String) -> void:
	var mine := CreatureInstance.new(ContentCatalog.creature(friend), 10)
	mine.wear(&"straw_boater")
	mine.wear(&"green_neckerchief")
	_main.session.party.assign([mine])
	_main.battle.fight(_main.session.party, [CreatureInstance.new(ContentCatalog.creature(foe), 10)], BattleState.Kind.WILD, _main.session.inventory, &"forest")
	await _until_menu()
	await _save(picture)
	await _press("Withdraw")
	await _seconds(2.0)
	_main.battle.hide()


func _dressed() -> void:
	var party: Array[CreatureInstance] = []
	for one: Array in [
		[&"sparchin", &"copper_goggles", &"green_neckerchief"], [&"levinback", &"bowler_hat"],
		[&"lambcap", &"straw_boater"], [&"ringram", &"brass_bell_collar"],
		[&"galewit", &"knitted_scarf"],
	]:
		var friend := CreatureInstance.new(ContentCatalog.creature(one[0]), 9)
		for accessory: StringName in one.slice(1):
			friend.wear(accessory)
		party.append(friend)
	_main.session.party.assign(party)
	_main.party_screen.open_party()
	await _save("9-dressed")


func _place(place: Vector2) -> void:
	_main.world.player.position = Lane.CORNER + place


func _press(id: String) -> void:
	await _until_menu()
	(_main.battle.menu.get_node(id) as Button).pressed.emit()
	await _frames(2)


func _until_menu() -> void:
	while _main.battle.menu.get_child_count() == 0:
		await process_frame


func _seconds(seconds: float) -> void:
	await create_timer(seconds).timeout


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _save(picture: String) -> void:
	await _frames(5)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))
