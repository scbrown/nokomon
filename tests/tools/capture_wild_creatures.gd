extends SceneTree
## Plays the main scene with a scripted player and saves every third step of
## each behavior as a picture, twenty for each second.
##
##     godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_wild_creatures.gd -- <folder> [scene]
##
## Each scene has its own folder there: flee, stand-still, approach, charge.
## Name one to record only that.

const State := CreatureBehavior.State
const STEPS_PER_PICTURE := 3

var _main: Main
var _folder: String
var _scene: String
var _step := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	var folder := arguments[0]
	var vole := Vector2(1360, 764)
	for scene: Array in [
		["flee", vole - Vector2(330, 0), "Cindervole"],
		["stand-still", vole - Vector2(330, 0), "Cindervole"],
		["approach", Vector2(1080, 620), "Mossling"],
		["charge", Vector2(1540, 470), "Gloamoth"],
	]:
		_scene = scene[0]
		if arguments.size() > 1 and arguments[1] != _scene:
			continue
		_folder = folder.path_join(_scene)
		DirAccess.make_dir_recursive_absolute(_folder)
		_step = 0
		_main = load("res://src/main/main.tscn").instantiate()
		_main.session.world_state.set_fact(&"familiar_name", "Wick")  # No opening scene.
		root.add_child(_main)
		_main.world.place_player(scene[1])
		await _play(_main.world.creature_named(scene[2]))
		_main.free()
	quit()


func _play(creature: VisibleCreature) -> void:
	var rules := creature.behavior_rules
	match _scene:
		"flee":
			await _steps(30)
			Input.action_press("move_right")
			await _until(func() -> bool: return creature.is_away)
			Input.action_release("move_right")
			await _steps(30)
			Input.action_press("move_left")
			await _until(func() -> bool: return _main.world.player.position.x < creature.spawn.position.x - 310)
			Input.action_release("move_left")
			await _until(func() -> bool: return not creature.is_away)
			await _steps(60)
		"stand-still":
			await _steps(20)
			Input.action_press("move_right")
			await _until(func() -> bool: return creature.feet().distance_to(_main.world.player.position) < 210)
			Input.action_release("move_right")
			await _until(func() -> bool: return rules.state == State.SETTLED)
			await _steps(30)
			Input.action_press("move_right")
			await _until(func() -> bool: return creature.feet().distance_to(_main.world.player.position) < 80)
			Input.action_release("move_right")
			await _steps(60)
		"approach":
			await _until(func() -> bool: return rules.state == State.WAIT)
			await _steps(40)
			Input.action_press("move_right")
			await _steps(50)
			Input.action_release("move_right")
			await _until(func() -> bool: return rules.state == State.WAIT)
			await _steps(60)
		"charge":
			Input.action_press("move_right")
			await _steps(50)
			Input.action_release("move_right")
			await _until(func() -> bool: return _main.battle.visible)
			await _steps(50)


func _until(done: Callable) -> void:
	for step in 900:
		if done.call():
			return
		await _steps(1)
	push_error("%s does not get on" % _scene)


func _steps(count: int) -> void:
	for step in count:
		await physics_frame
		_step += 1
		if _step % STEPS_PER_PICTURE == 0:
			await RenderingServer.frame_post_draw
			var picture := root.get_texture().get_image()
			picture.save_jpg(_folder.path_join("%04d.jpg" % (_step / STEPS_PER_PICTURE)), 0.95)
