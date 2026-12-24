extends SceneTree
## Plays a new game from a list of keys that somebody chose by looking at the pictures.
## by_eye.py starts it and says what may stand in the list. The list is played from the
## start each time: the game has no luck in it, so the same keys lead to the same place,
## and no game has to stay open while somebody thinks.
##
## What it does goes out as lines "eye: {json}", like in player.gd.

const Hands := preload("hands.gd")
const WALKS: Dictionary[String, Key] = {"W": KEY_W, "A": KEY_A, "S": KEY_S, "D": KEY_D}
## Letters that somebody who reads everything reads in a second: about 200 words a minute.
const LETTERS := 17.0
## Nobody finds the key again faster than this.
const REACTION := 0.35

var hands: Hands
## Where the picture was taken from which somebody points at a place.
var _view := Transform2D.IDENTITY
var _said: Dictionary[String, bool] = {}
var _was: StringName = &""


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_play.call_deferred()


func _play() -> void:
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	RenderingServer.render_loop_enabled = false
	OS.low_processor_usage_mode = false
	hands = Hands.new(self)
	hands.deadline = 1 << 40
	await hands.wait(0.5)
	var arguments := OS.get_cmdline_user_args()
	var pictures_from := int(arguments[1])
	var lines := FileAccess.get_file_as_string(arguments[0]).split("\n")
	for index in lines.size():
		var line := lines[index].get_slice("#", 0).strip_edges()
		if line.is_empty():
			continue
		var words := line.split(" ", false)
		_find_game()
		await _do(words, index + 1 >= pictures_from)
		hands.let_go()
		_find_game()
		_note(line, index + 1)
	_tell({"end": true, "seconds": _now()})
	quit()


## The world is another one after a new start, and there is none in the start menu.
func _find_game() -> void:
	var game := current_scene as Main
	if game != hands.main and (game == null or game.is_node_ready()):
		hands.enter(game)


func _do(words: PackedStringArray, is_new: bool) -> void:
	var what := words[1] if words.size() > 1 else ""
	match words[0]:
		"look", "peek":
			await _look(what, is_new)
			if words[0] == "look":
				_view = root.canvas_transform
		"tap":
			var key := OS.find_keycode_from_string(what)
			for time in int(words[2]) if words.size() > 2 else 1:
				await hands.press(key)
				await _wait(0.1)
		"type":
			await hands.type(what)
		"wait":
			await _wait(float(what))
		"hold":
			await _walk(what, float(words[2]))
		"to":
			await _go(_view.affine_inverse() * Vector2(float(what), float(words[2])), float(words[3]) if words.size() > 3 else 12.0)
		"read", "skip":
			await _talk(words[0] == "read", int(what) if not what.is_empty() else 1000)
		_:
			_tell({"unknown": " ".join(words)})


func _wait(seconds: float) -> void:
	for index in roundi(seconds * 60):
		_find_game()
		_listen()
		await hands.frame()


## Hold the keys down, and let go when something opens.
func _walk(keys: String, seconds: float) -> void:
	for letter in keys:
		hands._send(WALKS[letter], true)
	for index in roundi(seconds * 60):
		_listen()
		await hands.frame()
		if hands.main != null and not hands.is_free():
			break
	for letter in keys:
		hands._send(WALKS[letter], false)
	await _wait(0.1)


## Walk to a place in the last picture, round what stands in the way. Creatures
## stand in nobody's way: whoever knows nothing goes straight on.
func _go(place: Vector2, reach: float) -> void:
	var path: PackedVector2Array = []
	var last := Vector2.INF
	var stuck := 0
	for step in 60 * 60:
		_listen()
		var at: Vector2 = hands.world.player.position
		stuck = stuck + 1 if at == last else 0
		last = at
		if not hands.is_free() or at.distance_to(place) <= reach or stuck > 40:
			break
		if step % 60 == 0:
			hands.finder.look()
			hands.finder._grid.fill_weight_scale_region(hands.finder._grid.region, 1.0)
			path = hands.finder.way(at, place, 80.0)
		while path.size() > 1 and at.distance_to(path[0]) < 6.0:
			path.remove_at(0)
		if path.is_empty() or path.size() == 1 and at.distance_to(path[0]) < 4.0:
			break
		hands._hold(hands._direction(path[0] - at, 2.0 if stuck < 10 else 0.0))
		await hands.frame()
	hands.let_go()
	await _wait(0.1)


## Go on through lines of text until there is a choice, a name to give, or nothing more.
## Whoever reads takes the time that the letters need; whoever skips does not look.
func _talk(reads: bool, most: int) -> void:
	for time in most:
		var letters := 0
		for index in 20:
			_find_game()
			_listen()
			if hands.screen() in [&"line", &"progress"]:
				break
			if hands.screen() in [&"choice", &"asking", &"naming", &"battle"]:
				return
			await hands.frame()
		if not hands.screen() in [&"line", &"progress"]:
			return
		if hands.screen() == &"line":
			letters = hands.main.dialogue._message.text.length()
		await _wait(REACTION + (letters / LETTERS if reads else 0.0))
		await hands.press(KEY_F)


## A picture. It takes as long when nobody needs it, or the rest would be another game.
func _look(name: String, is_new: bool) -> void:
	RenderingServer.render_loop_enabled = is_new
	for index in 3:
		await hands.frame()
	if not is_new:
		return
	await RenderingServer.frame_post_draw
	var png := root.get_texture().get_image().save_png_to_buffer()
	RenderingServer.render_loop_enabled = false
	_tell({"picture": name, "seconds": _now(), "png": Marshalls.raw_to_base64(png)})


func _now() -> float:
	return snappedf(hands.frames * Hands.FRAME, 0.1)


## Every text that comes up, once, and every change between walking, talking and battle.
func _listen() -> void:
	var screen := hands.screen()
	if screen != _was:
		_was = screen
		_tell({"screen": screen, "seconds": _now()})
	elif hands.frames % 12 != 0:
		return  # Looking at every label takes far longer than a step of the game.
	for label: Label in root.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and label.text.length() > 3 and not _said.has(label.text):
			_said[label.text] = true
			_tell({"text": label.text, "seconds": _now()})


func _note(line: String, number: int) -> void:
	var place := str(hands.world.player.position.round()) if hands.world != null else ""
	_tell({"did": line, "line": number, "seconds": _now(), "at": place, "screen": hands.screen()})


func _tell(what: Dictionary) -> void:
	print("eye: ", JSON.stringify(what))
