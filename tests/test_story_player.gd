extends SceneTree
## The story player of tests/play/ in a small part of the story: it gets there
## with keys alone, and a step in which the keys do not arrive is reported as
## failed. The whole story is played by tests/play/play_story.py in the builds.

const BattleMind := preload("res://tests/play/battle_mind.gd")

const FAST := "fast"


## Keeps what the player reports. Without a display there are no pictures.
class QuietPlayer:
	extends "res://tests/play/player.gd"
	var told: Array[Dictionary] = []

	func report(what: Dictionary) -> void:
		told.append(what)

	func see() -> Image:
		await hands.frame()
		return Image.create(8, 8, false, Image.FORMAT_RGB8)

	func result_of(step: String) -> String:
		for what in told:
			if what.get("step") == step and what.has("result"):
				return what.result
		return "never tried"


var failures := 0
var _folder: DirAccess


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if not FAST in OS.get_cmdline_user_args():
		_start_again_fast()
		return
	var player := await _play({"part": "story", "until": "clinic_room"})
	_test_way_finder(player)
	await _test_cut_text(player)
	for step: String in ["menu", "familiar", "town_before", "mossling", "name_friend", "dress", "satchel", "journal", "two_fit", "heal", "clinic_room"]:
		_expect(player.result_of(step) == "done", "%s is done: %s" % [step, _last(player, step)])
	var main: Main = player.hands.main
	_expect(main.session.party.size() == 2, "Mossling has really joined")
	_expect(main.session.world_state.get_fact(&"familiar_name", "") == "Pip", "the familiar has its name")
	_end(player)

	player = await _play({"part": "story", "until": "name_friend", "broken": "mossling"})
	_expect(player.result_of("familiar") == "done", "the step before the broken one is done")
	_expect(player.result_of("mossling") == "failed", "a step without keys fails")
	_expect(player.result_of("name_friend") == "skipped", "what builds on it is skipped, not passed")
	_expect(player.hands.main.session.party.size() == 1, "nobody joins without keys")
	_end(player)

	_test_battle_mind()
	print("Story player tests finished with %d failure(s)." % failures)
	quit(1 if failures > 0 else 0)


## One game step for every frame, as fast as it goes. Only the command line can
## ask for that.
func _start_again_fast() -> void:
	var output := []
	var path: String = get_script().resource_path
	var status := OS.execute(OS.get_executable_path(), [
		"--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"), "--script", path, "--", FAST
	], output, true)
	print("".join(output))
	quit(status)


func _play(order: Dictionary) -> QuietPlayer:
	# The folder goes away with the variable.
	_folder = DirAccess.create_temp("nokomon_story_player")
	var path := _folder.get_current_dir().path_join("save.json")
	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(path)
	change_scene_to_node(menu)
	await scene_changed
	var player := QuietPlayer.new()
	player.order = order
	player.save_path = path
	root.add_child(player)
	await player.play_steps()
	return player


func _end(player: Node) -> void:
	player.free()
	current_scene.free()
	_folder = null


func _test_way_finder(player: QuietPlayer) -> void:
	var finder := player.hands.finder
	var world := player.hands.world
	finder.forget()
	finder.look()
	var from := world.player.position
	for goal: Vector2 in [Vector2(735, 336), Vector2(1662, 840), Vector2(1250, 1010)]:
		var way := finder.way(from, goal, 12.0)
		_expect(not way.is_empty() and way[-1].distance_to(goal) <= 12.0, "a way leads to %s" % goal)
		_expect(
			Array(way).all(func(place: Vector2) -> bool: return not finder.is_solid(place)), "the way to %s is free" % goal
		)
	_expect(finder.is_solid(Vector2(-50, 500)), "outside the world is solid")
	_expect(finder.way(from, Vector2(2600, 510), 12.0).is_empty(), "no way into the closed Hollow")


## Nothing has been cut off so far, and a line that is gets noticed.
func _test_cut_text(player: QuietPlayer) -> void:
	var is_finding := func(what: Dictionary) -> bool: return what.has("finding")
	_expect(not player.told.any(is_finding), "nothing is cut off: %s" % [player.told.filter(is_finding)])
	var label := Label.new()
	label.text = "Much too long for so small a place"
	label.clip_text = true
	label.size = Vector2(60, 30)
	player.hands.main.get_node("Interface").add_child(label)
	await player.look_for_cut_text()
	_expect(player.told.any(is_finding), "a cut off line is noticed")
	label.free()


func _test_battle_mind() -> void:
	var mossling := CreatureInstance.new(ContentCatalog.creature(&"mossling"), 4)
	var gloamoth := CreatureInstance.new(ContentCatalog.creature(&"gloamoth"), 4)
	_expect(BattleMind.would_eat(mossling), "Mossling eats at once")
	_expect(not BattleMind.would_eat(gloamoth), "Gloamoth wants to be calmed first")
	gloamoth.current_hp = 1
	_expect(BattleMind.would_eat(gloamoth), "and eats then")
	_expect(BattleMind.heal_part(ContentCatalog.move(&"dew_rest")) > 0.0, "Dew Rest heals")
	_expect(BattleMind.heal_part(ContentCatalog.move(&"leaf_flick")) == 0.0, "Leaf Flick does not")


func _last(player: QuietPlayer, step: String) -> String:
	for what in player.told:
		if what.get("step") == step and what.has("result"):
			return "%s, %s" % [what.result, what.note]
	return "never tried"


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
