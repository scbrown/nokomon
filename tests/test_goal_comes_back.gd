extends SceneTree
## The goal at the top comes back for whoever has not seen it for a while, and after a line
## that pushed it out before it could be read. It never nags: once a minute at most, and
## never while a talk, the satchel or a battle covers the world.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

## In the town, where nothing answers the key.
const QUIET := Vector2(760, 640)

var failures := 0
var _folder: DirAccess
var _path: String
var _main: Main
## Whether the goal has been shown since this was set to false.
var _seen_goal := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_goal_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _start(true)
	var goal := StoryGuide.LINES[StoryGuide.FIRST_FRIEND]
	_expect(_main.notice.text == goal, "a new game shows the goal")

	# Pushed out at once, it comes back after the line that pushed it out.
	await _seconds(1.0)
	_main._open_inventory()
	_main._close_inventory()
	_expect(_main.notice.text == "Satchel closed.", "the satchel says it is closed")
	await _seconds(NoticeLine.SECONDS + 1.0)
	_expect(_main.notice.text == goal, "and the goal comes back after it: '%s'" % _main.notice.text)
	await _seconds(1.0)
	_press_interact()
	_expect(_main.notice.text == Main.NOTHING_NEAR, "nothing is near")
	await _seconds(NoticeLine.SECONDS + 1.0)
	_expect(_main.notice.text == goal, "the goal comes back after that too: '%s'" % _main.notice.text)

	# Read to its end, it is gone, and comes back once after a minute without a new line.
	await _seconds(NoticeLine.SECONDS + 1.0)
	_expect(_main.notice.text.is_empty(), "read to the end, the goal goes")
	var seen := _watch(goal)
	await _seconds(NoticeLine.REMIND_SECONDS - NoticeLine.SECONDS - 4.0)
	_expect(seen[0] == 0, "not before a minute: %d" % seen[0])
	await _seconds(8.0)
	_expect(seen[0] == 1, "after about a minute it comes back: %d" % seen[0])
	await _seconds(NoticeLine.REMIND_SECONDS - 10.0)
	_expect(seen[0] == 1, "only once a minute: %d" % seen[0])

	# A new line is a new beginning of the minute.
	_main.notice.text = "You have won the battle."
	await _seconds(NoticeLine.REMIND_SECONDS - 5.0)
	_expect(seen[0] == 1, "a new line puts the goal off: %d" % seen[0])
	await _seconds(10.0)
	_expect(seen[0] == 2, "for a minute: %d" % seen[0])

	# Time stands still for it in a talk, and nothing is shown there.
	await _seconds(NoticeLine.SECONDS + 1.0)
	_main.dialogue.say("Corin Vale", ["A long talk."])
	await _seconds(NoticeLine.REMIND_SECONDS + 10.0)
	_expect(seen[0] == 2, "not in a talk: %d" % seen[0])
	_main.dialogue._answered.emit(-1)
	await _seconds(1.0)
	_main.free()

	# A game that goes on says welcome back, and then the goal.
	await _start(false)
	_expect(_main.notice.text.begins_with("Welcome back"), "welcome back")
	await _seconds(NoticeLine.SECONDS + 1.0)
	_expect(_main.notice.text == goal, "after Continue the goal comes: '%s'" % _main.notice.text)
	_main.free()

	# Also when the player walks into the satchel at once.
	await _start(false)
	await _seconds(0.5)
	_main._open_inventory()
	await _seconds(3.0)
	_seen_goal = false
	_main._close_inventory()
	await _seconds(NoticeLine.SECONDS * 2.0 + 1.0)
	_expect(_seen_goal, "after Continue and the satchel the goal comes")
	_main.free()

	_folder = null
	print("goal comes back: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Counts how often the goal begins to show.
func _watch(goal: String) -> Array[int]:
	var seen: Array[int] = [0]
	var was := [_main.notice.text]
	var count := func() -> void:
		if is_instance_valid(_main) and _main.notice.text != was[0]:
			was[0] = _main.notice.text
			if _main.notice.text == goal:
				seen[0] += 1
	process_frame.connect(count)
	return seen


func _start(is_new: bool) -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_path)
	if is_new:
		_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_main.world.place_player(QUIET)
	_seen_goal = false
	process_frame.connect(func() -> void:
		if is_instance_valid(_main) and _main.notice.text == StoryGuide.LINES[StoryGuide.FIRST_FRIEND]:
			_seen_goal = true
	)
	await physics_frame
	await physics_frame
	if is_new:
		_main.session.save()


func _press_interact() -> void:
	var press := InputEventAction.new()
	press.action = &"interact"
	press.pressed = true
	root.push_input(press)
	var release := InputEventAction.new()
	release.action = &"interact"
	root.push_input(release)


func _seconds(seconds: float) -> void:
	for frame in roundi(seconds * 60.0):
		await physics_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
