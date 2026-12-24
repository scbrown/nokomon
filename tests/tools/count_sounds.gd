extends SceneTree
## Plays the story where the hints lead, with keys, and counts what begins to sound: how
## often in ten minutes of play, and which line of the storyteller comes more than once.
##
##     godot --headless --path . --script res://tests/tools/count_sounds.gd -- <file.md> [step]
##
## `step` is the last step to play, see tests/play/story.gd. The lines are short tones, for a
## recording takes its time by the clock on the wall, and the steps here go faster than that.
## Uses a temporary save only.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Tones := preload("res://tests/fixtures/tone_pack.gd")
const TEN_MINUTES := 600.0


class QuietPlayer:
	extends "res://tests/play/player.gd"

	func report(what: Dictionary) -> void:
		if what.has("result") or what.has("finding"):
			print("%s %s %s" % [what.get("step"), what.get("result", ""), what.get("note", what.get("finding", ""))])

	func see() -> Image:
		await hands.frame()
		return Image.create(8, 8, false, Image.FORMAT_RGB8)


var _counts: Dictionary[String, int] = {}
## Second and name of every line.
var _lines: Array[Array] = []
var _seconds := 0.0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var arguments := Array(OS.get_cmdline_user_args()).filter(func(argument: String) -> bool: return argument != SteadyClock.STEADY)
	var folder := DirAccess.create_temp("nokomon_count_sounds")
	var all := {}
	for line in Narration.lines():
		all[String(line)] = 0.05
	Tones.write(folder.get_current_dir().path_join("pack"), all)
	Sound.use_pack(SoundPack.open(folder.get_current_dir().path_join("pack")))
	Sound._node.began.connect(_note)
	process_frame.connect(func() -> void:
		_seconds += 1.0 / 60.0
		# Two steps of a walk are closer together here than an echo.
		Sound._node._last_played.clear()
	)

	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(folder.get_current_dir().path_join("save.json"))
	change_scene_to_node(menu)
	await scene_changed
	var player := QuietPlayer.new()
	player.order = {"part": "story", "way": "hints"}
	if arguments.size() > 1:
		player.order.until = arguments[1]
	player.save_path = menu.store.path
	root.add_child(player)
	await player.play_steps()

	var out: PackedStringArray = [
		"# How often each sound begins", "",
		"Written by `tests/tools/count_sounds.gd` while the story was played for %.1f minutes where the hints lead." % (_seconds / 60.0),
		"", "| Sound | Times | In ten minutes |", "| --- | --- | --- |",
	]
	var names := _counts.keys()
	names.sort_custom(func(one: String, other: String) -> bool: return _counts[one] > _counts[other])
	for sound: String in names:
		if not sound.begins_with(Narration.FOLDER):
			out.append("| %s | %d | %.0f |" % [sound, _counts[sound], _counts[sound] * TEN_MINUTES / _seconds])
	out.append_array(["", "## The storyteller", "", "| Second | Line | Time |", "| --- | --- | --- |"])
	var times := {}
	for line in _lines:
		times[line[1]] = times.get(line[1], 0) + 1
		out.append("| %.0f | %s | %d. |" % [line[0], line[1], times[line[1]]])
	var file := FileAccess.open(arguments[0], FileAccess.WRITE)
	file.store_string("\n".join(out) + "\n")
	file.close()
	Sound.fall_silent()
	quit()


func _note(sound: String) -> void:
	_counts[sound] = _counts.get(sound, 0) + 1
	if sound.begins_with(Narration.FOLDER):
		_lines.append([_seconds, sound.trim_prefix(Narration.FOLDER)])
