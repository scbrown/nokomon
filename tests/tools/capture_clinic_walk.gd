extends SceneTree
## Walks through the clinic in the main scene and saves a picture of each step:
##
##     godot --path . --resolution 1280x720 --script res://tests/tools/capture_clinic_walk.gd -- <folder>

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")

var _folder: String
var _main: Main


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	_folder = DrawSeldom.words()[0]
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	_main.session.world_state.set_fact(&"doctor_met", true)  # The letter was spoken of.
	root.add_child(_main)
	var session := _main.session
	session.party[0].receive_damage(9)
	var hurt := CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 5, "Soot")
	hurt.receive_damage(999)
	session.add_friend(hurt)
	for guest: Array in [
		[&"mossling", "Tuft", &"copper_goggles"], [&"brackenewt", "Reed", &"green_neckerchief"],
		[&"gloamoth", "Dusk", &""], [&"kilnvole", "Ember", &"knitted_scarf"],
	]:
		var friend := CreatureInstance.new(ContentCatalog.creature(guest[0]), 5, guest[1])
		if guest[2] != &"":
			friend.wear(guest[2])
		session.sanctuary.append(friend)
	session.friends_changed.emit()

	_main.world.place_player(ExplorationWorld.CLINIC_DOOR)
	await _physics(30)
	await _press(KEY_F)
	await create_timer(1.0).timeout
	await _walk("move_up", 14)
	await _save("1-room")
	await _walk("move_right", 36)
	await _press(KEY_F)
	await create_timer(0.5).timeout
	await _save("2-nests")
	await _press(KEY_F)
	await create_timer(0.5).timeout
	await _save("3-healed")
	await _press(KEY_F)

	_put(ClinicInside.BY_BACK_DOOR + Vector2(0, 6))
	await _physics(20)
	await _walk("move_up", 12)
	await create_timer(1.0).timeout
	await _walk("move_up", 30)
	await create_timer(1.5).timeout
	await _save("4-sanctuary")
	var guest := _main.world.get_node("Clinic").inside.guests[0] as ClinicGuest
	_main.world.player.position = guest.feet() + Vector2(60, 12)
	await _physics(4)
	await _press(KEY_F)
	await _save("5-friend")
	await _press(KEY_F)

	_main.world.place_player(Vector2(1670, 420))
	await _physics(4)
	_main._wake_at_clinic("Soot can no longer battle.")
	await create_timer(1.0).timeout
	await _save("6-wake")
	quit()


func _put(place: Vector2) -> void:
	_main.world.player.position = ClinicInside.at(place)


func _walk(action: String, frames: int) -> void:
	Input.action_press(action)
	await _physics(frames)
	Input.action_release(action)
	await _physics(20)


func _physics(frames: int) -> void:
	for frame in frames:
		await physics_frame


func _save(picture: String) -> void:
	await process_frame
	await process_frame
	await DrawSeldom.save(self, _folder.path_join(picture + ".png"))


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame
