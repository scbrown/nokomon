extends SceneTree
## Pictures of the caps in the Hollow in the running game, with a temporary save, into an
## existing folder: before anything is decided, and after each of the three answers, at the caps
## and by the clinic, where the gatherer stands. Each comes from its own start of the main scene.
##
##     godot --path . --script res://tests/tools/capture_hollow.gd -- <folder> [1280x720]
##
## The size of the window is 1280 x 720 unless another one is given, such as 390x800 for a phone.
## Writes caps-<answer>-<size>.png and town-<answer>-<size>.png, and sign-faded-<size>.png for an
## answer by its sleep that nobody kept up.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const Caps := preload("res://src/world/features/hollow_caps.gd")
const ANSWERS: Array[String] = ["", "light", "left", "sleep"]
## Where the player stands to look on, south of the caps and of the gatherer.
const AT_CAPS := Vector2(2532, 300)
const AT_TOWN := Vector2(564, 900)

var _folder: String
var _path: String
var _size := "1280x720"


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	var words := DrawSeldom.words()
	_folder = words[0]
	if words.size() > 1:
		_size = words[1]
	var parts := _size.split("x")
	root.size = Vector2i(int(parts[0]), int(parts[1]))
	var temporary := DirAccess.create_temp("nokomon_hollow_pictures")
	_path = temporary.get_current_dir().path_join("save.json")
	for goes in ANSWERS:
		var name := goes if not goes.is_empty() else "before"
		await _shoot(goes, AT_CAPS, "caps-%s-%s" % [name, _size], false)
		await _shoot(goes, AT_TOWN, "town-%s-%s" % [name, _size], false)
	await _shoot(HollowDecision.SLEEP, AT_TOWN, "sign-faded-%s" % _size, true)
	temporary = null
	quit()


func _shoot(goes: String, place: Vector2, picture: String, has_faded: bool) -> void:
	if not DrawSeldom.wants(picture):
		return
	var main: Main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	var facts := main.session.world_state
	facts.set_fact(&"familiar_name", "Wick")
	facts.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	for fact: StringName in [&"adaptation_glow", &"guardian_calmed", &"rival_beaten", &"adaptation_listen", HollowDecision.GATHERER_HEARD, HollowDecision.DOCTOR_HEARD, HollowDecision.CROWN_SEEN]:
		facts.set_fact(fact, true)
	main.session.clock.seconds = 200.0
	main.session.clock.day = 3
	if not goes.is_empty():
		HollowDecision.make(facts, goes, 3 - (HollowDecision.SIGN_DAYS + 1 if has_faded else 0))
	root.add_child(main)
	main.get_node("Interface/Hud").hide()
	main.world.place_player(place)
	main.world.player.face("up")
	for frame in 12:
		await process_frame
	await DrawSeldom.save(self, _folder.path_join(picture + ".png"))
	main.free()
