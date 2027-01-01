extends Node
## The link between a finished game and the workshop, see docs/book/src/making/live.md. It
## is no part of the game: add_to_build.py adds it to a build from outside, as the very first
## autoload.
##
## It says hello over a WebSocket, does what the workshop asks, answers each question within
## five seconds, and tries again after a break. The work itself is done by its parts, the
## other scripts in this folder.
##
## Code can be changed only where the game has read it as text, and a build holds none. So
## before the game loads its first script, live_sources.zip is laid over it. For that reason
## nothing in this file may name a class of the game, and the parts are loaded afterwards.
##
## What a person says or types is never printed: it goes to the workshop and nowhere else.

const SOURCES := "live_sources.zip"
const CLASSES := "live_classes.txt"
## What the page or the start of the game says, see add_to_build.py.
const SETTING := "live/%s"
## The code of the workshop and who writes the words down, kept for this device.
const KEPT := "user://live.cfg"
## Here every link has a folder of its own, see `work`.
const WORK := "user://live/"
## A game that was closed by force leaves its folder behind. Nobody can tell it from that of a game that still
## runs, so it goes only when nothing in it has changed for so long.
const LEFT_SECONDS := 30 * 24 * 60 * 60
const ANSWER_SECONDS := 4.5
## Between two tries. It grows, so that a workshop that is gone is not called all the time.
const FIRST_PAUSE := 0.5
const LONGEST_PAUSE := 8.0
## The workshop does not know the code.
const WRONG_CODE := 4001
## The code is that of another player, or the player is in another room now. The reason is the player's number.
const ANOTHER_PAGE := 4002
## So long the last save has to reach the storage of the browser.
const LAST_SECONDS := 1.5
## A picture of a large screen and half a minute of speech have room in it.
const BUFFER := 1 << 24
## The same trouble is told again only after so long.
const TROUBLE_AGAIN_MSEC := 10_000

## The parts.
var ears: Logger
var pictures: RefCounted
var scripts: RefCounted
var looks: RefCounted
var places: RefCounted
var hands: RefCounted
var sounds: Node
var speech: Node
var panel: Node

## Where everything lies that is laid over the files of the game. The engine reads it there again and again, so
## it is for this link alone: a player can have two games open that share all their other files.
var work := ""
var address := ""
var code := ""
## Whose game this is and in which room, as the workshop calls it. What another room has changed is not in here.
var room := ""
## Tests put another function here.
var begin_anew := _begin_anew
## Which certificates are good. Nothing means those that this computer trusts, and only for the name in the address.
var certificates: TLSOptions
## The paths that the workshop has changed since the start, in order.
var changed: Array[String] = []
## Why the game goes on with the scripts of the build, see _init().
var unknown_class := ""
## Whether there is a workshop at the other end.
var is_linked := false

var _socket: WebSocketPeer
var _pause := 0.0
var _next_pause := FIRST_PAUSE
var _report_number := 0
var _receipt := 0
var _said_hello := false
var _is_accepted := false
var _asks_for_code := false
## Questions that wait for their turn.
var _waiting: Array[Dictionary] = []
var _is_busy := false
## Answers the question that is being worked on. Once only, later answers go nowhere.
var _finish: Callable
## Text of a trouble -> when it was told.
var _told: Dictionary[String, int] = {}


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var sources := here(SOURCES)
	if not FileAccess.file_exists(sources):
		return
	unknown_class = _find_unknown_class(sources)
	if unknown_class.is_empty():
		ProjectSettings.load_resource_pack(sources, true)


## A class in there that this build has never heard of. The scripts that use it would not compile,
## and there would be no game at all. A build learns the names of classes only when it is made.
func _find_unknown_class(sources: String) -> String:
	var zip := ZIPReader.new()
	if zip.open(sources) != OK:
		return ""
	var known := ProjectSettings.get_global_class_list().map(func(entry: Dictionary) -> String: return entry["class"])
	for name in zip.read_file(CLASSES).get_string_from_utf8().split("\n", false):
		if not name in known:
			return name
	return ""


## A file beside this one.
func here(file: String) -> String:
	return (get_script() as Script).resource_path.get_base_dir().path_join(file)


func _enter_tree() -> void:
	_make_work()
	if not _private_entry():
		_bring_save()
	ears = load(here("live_ears.gd")).new()
	OS.add_logger(ears)
	pictures = load(here("live_pictures.gd")).new(self)
	scripts = load(here("live_scripts.gd")).new(self)
	looks = load(here("live_looks.gd")).new(self)
	places = load(here("live_places.gd")).new(self)
	hands = load(here("live_hands.gd")).new(self)
	sounds = load(here("live_sounds.gd")).new()
	add_child(sounds)
	speech = load(here("live_speech.gd")).new()
	speech.link = self
	add_child(speech)
	panel = load(here("talk_panel.gd")).new()
	panel.name = "TalkPanel"
	panel.link = self
	# Last of all, so that it hears of every key before the game does.
	get_parent().add_child.call_deferred(panel)


func _ready() -> void:
	if _setting("reports") == "true":  # Only if the workshop takes them. Else the form stays as it is in every game.
		var reports := get_node_or_null("/root/Reports")
		if reports != null:
			_offer_delivery(reports)
		else:
			get_tree().root.child_entered_tree.connect(_offer_delivery)
	address = _find_address()
	code = "" if _private_entry() else _find_code()
	room = _setting("room")
	# Only a game that was told the name of its workshop looks for it. On a page the workshop is the server of the page.
	var host := _setting("host").to_lower()
	if address.is_empty() and not host.is_empty() and not OS.has_feature("web") and not _private_entry():
		var finder: Variant = load(here("live_finder.gd"))
		add_child(finder.Switch.new(self, host))


func _exit_tree() -> void:
	OS.remove_logger(ears)
	if _socket != null:
		_socket.close()


## Not before: what leaves the game after the link may still read a file from there.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and not work.is_empty():
		_remove_work(work)


## Something the player says to the workshop, with what was on the screen: `moment` comes from
## live_looks.gd. False when nobody is there.
func tell(said: Dictionary, moment: Dictionary) -> bool:
	return send({"said": said, "png": moment.get("png", ""), "state": moment.get("state", {})})


func send(message: Dictionary) -> bool:
	if not is_linked:
		return false
	return _socket.send_text(JSON.stringify(message)) == OK


## In a build this autoload comes first. In a running game Reports is already there.
func _offer_delivery(node: Node) -> void:
	if node.name != "Reports":
		return
	if get_tree().root.child_entered_tree.is_connected(_offer_delivery):
		get_tree().root.child_entered_tree.disconnect(_offer_delivery)
	if "deliver" in node:
		node.set("deliver", _deliver_report)


## A receipt belongs to one send on one connection. Never resend on reconnect.
func _deliver_report(text: String) -> bool:
	_report_number += 1
	var number := _report_number
	var connection := _socket
	if not send({"report": text, "receipt": number}):
		return false
	var until := Time.get_ticks_msec() + 30000
	while connection == _socket and number == _report_number and Time.get_ticks_msec() < until:
		if absi(_receipt) == number:
			return _receipt == number
		await get_tree().process_frame
	return false


## The player has typed the code that the workshop shows.
func use_code(typed: String) -> void:
	code = typed
	_asks_for_code = false
	_pause = 0.0


## Whether it has a workshop, or goes on trying to reach one. Not while it waits for a code, and not
## when there is no way back.
func is_trying() -> bool:
	return not address.is_empty() and not _asks_for_code


func _process(delta: float) -> void:
	scripts.watch()
	_tell_trouble()
	if not is_trying():
		return
	if _socket == null:
		_pause -= delta
		if _pause <= 0.0:
			_connect()
		return
	_socket.poll()
	match _socket.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _said_hello:
				_say_hello()
			while _socket != null and _socket.get_available_packet_count() > 0:
				_take(_socket.get_packet().get_string_from_utf8())
		WebSocketPeer.STATE_CLOSED:
			_on_closed(_socket.get_close_code(), _socket.get_close_reason())


func _connect() -> void:
	_socket = WebSocketPeer.new()
	_socket.inbound_buffer_size = BUFFER
	_socket.outbound_buffer_size = BUFFER
	_said_hello = false
	if _socket.connect_to_url(address, certificates) != OK:
		_on_closed(-1)


func _say_hello() -> void:
	_said_hello = true
	_is_accepted = false
	is_linked = true
	var window := get_window().size
	send({"hello": {
		"code": code, "device": _name_of_device(), "room": room, "commit": _setting("commit"), "size": [window.x, window.y],
		"touch": DisplayServer.is_touchscreen_available(),
		# Whether scripts can be changed, and whether every error in them is noticed.
		"sources": scripts.has_sources(), "debug": OS.is_debug_build(),
	}})


func _on_closed(reason: int, words := "") -> void:
	var was_linked := is_linked
	is_linked = false
	_socket = null
	_waiting.clear()
	if _private_entry():
		address = ""
		panel.note("Private session closed. Start again from the private entry page.")
		return
	if reason == WRONG_CODE:
		_asks_for_code = true
		panel.ask_for_code()
		return
	if reason == ANOTHER_PAGE:
		# There is no way back from here: the next connection is that of the new beginning.
		address = ""
		panel.note("One moment, the game begins anew.")
		begin_anew.call(words.to_int())
		return
	_pause = _next_pause
	_next_pause = minf(_next_pause * 2.0, LONGEST_PAUSE)
	if was_linked:
		panel.note("The workshop is gone. The game looks for it again.")


## Another player has another save, and another room other changes. Only a new beginning is without the old ones.
func _begin_anew(player: int) -> void:
	await get_tree().create_timer(LAST_SECONDS, true, false, true).timeout
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""(() => {
			const place = new URL(location.href);
			place.searchParams.set("player", "%d");
			const code = %s;
			place.hash = code && "code=" + encodeURIComponent(code);
			history.replaceState(null, "", place);
			location.reload();
		})()""" % [player, JSON.stringify(code)], true)
		return
	OS.set_restart_on_exit(true, Array(OS.get_cmdline_args()) + ["--", "--code=" + code])
	get_tree().quit()


func _take(text: String) -> void:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return
	# Whoever sends something has accepted the code.
	if not _is_accepted:
		_is_accepted = true
		keep("code", code)
	_next_pause = FIRST_PAUSE
	if json.data.has("receipt"):
		_receipt = int(json.data.receipt)
		return
	if json.data.has("id"):
		_waiting.append(json.data)
		_work()


## One after the other: a picture is taken after the change before it has been made.
func _work() -> void:
	if _is_busy or _waiting.is_empty():
		return
	_is_busy = true
	var message: Dictionary = _waiting.pop_front()
	var id: Variant = message.id
	if id is float and id == floorf(id):
		id = int(id)
	var is_answered := [false]
	_finish = func(answer: Dictionary) -> void:
		if not is_answered[0]:
			is_answered[0] = true
			answer["id"] = id
			send(answer)
	get_tree().create_timer(ANSWER_SECONDS, true, false, true).timeout.connect(func() -> void:
		if not is_answered[0]:
			_finish.call(yes({"late": true}) if message.get("do") == "go" else no("It took too long."))
	)
	if message.get("do") == "go" and places.is_first_time() and places.problem(message).is_empty():
		await answer_early()
	var answer: Variant = await carry_out(message)
	# In a release build a mistake in here ends in null and not in an error.
	_finish.call(answer if answer is Dictionary else no("The game could not do that."))
	_is_busy = false
	_work.call_deferred()


## Nothing else happens while the game reads its world or many scripts, not even a timer. So
## answer before it begins. The next question waits until it is done.
func answer_early() -> void:
	_finish.call(yes({"late": true}))
	await get_tree().process_frame
	await get_tree().process_frame


## Do what a message asks, and return the answer to it.
func carry_out(message: Dictionary) -> Dictionary:
	var path := String(message.get("path", ""))
	if message.has("path"):
		if not path.begins_with("res://") or ".." in path:
			return no("The path has to begin with res://")
		if not path in changed and message.get("do") != "sound":
			changed.append(path)
	match message.get("do"):
		"picture":
			return pictures.show_picture(path, Marshalls.base64_to_raw(String(message.get("png", ""))))
		"set":
			return looks.set_value(path, String(message.get("property", "")), message.get("value"))
		"code":
			return await scripts.change(path, String(message.get("source", "")), message.get("stated", {}))
		"sound":
			return sounds.replace(path, Marshalls.base64_to_raw(String(message.get("bytes", ""))))
		"see":
			return await looks.see(String(message.get("of", "")))
		"state":
			return yes({"state": looks.state()})
		"go":
			return await places.go(message)
		"walk":
			return await hands.walk(String(message.get("way", "")), float(message.get("seconds", 0.0)))
		"value":
			return hands.value(String(message.get("of", "")))
		"visible":
			return yes({"paths": hands.visible_pictures()})
		"say":
			return _hear_workshop(message)
		"room":
			room = String(message.get("room", ""))
			return yes()
		"choose":
			return _choose(message)
		"compare":
			return await _compare(message.get("changes", []))
		"leaf":
			return await _leaf(message.get("versions", []))
	return no("This game does not know '%s'." % message.get("do"))


static func yes(more := {}) -> Dictionary:
	return {"ok": true}.merged(more)


static func no(why: String) -> Dictionary:
	return {"ok": false, "why": why}


func _hear_workshop(message: Dictionary) -> Dictionary:
	var words := String(message.get("words", ""))
	if message.get("of", "") == "you":
		# What the recogniser has understood.
		speech.got_words()
		panel.show_heard(words)
		return yes()
	panel.show_answer(words)
	var sound := Marshalls.base64_to_raw(String(message.get("ogg", "")))
	sounds.speak(words, sound)
	return yes()


## Two buttons. Each choice is [what stands on it, what the player says with it].
func _choose(message: Dictionary) -> Dictionary:
	var choices: Variant = message.get("choices")
	if not choices is Array or choices.size() != 2 or not choices.all(func(one: Variant) -> bool: return one is Array and one.size() == 2):
		return no("There have to be two choices.")
	panel.choose(String(message.get("words", "")), choices)
	return yes()


## The player sees the old and the new in turn. It ends with the new.
func _compare(changes: Variant) -> Dictionary:
	if not changes is Array or changes.is_empty():
		return no("There is nothing to compare.")
	for change: Variant in changes:
		if not change is Dictionary or not change.get("before") is Dictionary or not change.get("after") is Dictionary:
			return no("Each change needs a message for 'before' and one for 'after'.")
	var show_side := func(side: String) -> Dictionary:
		var last := yes()
		for change: Dictionary in changes:
			var answer := await carry_out(change[side])
			if not answer.ok:
				last = answer
		return last
	var first: Dictionary = await show_side.call("before")
	if not first.ok:
		await show_side.call("after")
		return first
	panel.compare(show_side)
	return yes()


## The player leafs through several versions: the first is how it is now, and each says all in which
## any of them differs. Whoever takes one asks the workshop for it, as in the chat.
func _leaf(versions: Variant) -> Dictionary:
	if not versions is Array or versions.size() < 2:
		return no("There is nothing to leaf through.")
	var names: PackedStringArray = []
	for version: Variant in versions:
		if not version is Dictionary or not version.get("changes") is Array or not version.changes.all(func(change: Variant) -> bool: return change is Dictionary):
			return no("Each version needs a name and its changes.")
		names.append(String(version.get("name", "")))
	var show_version := func(index: int) -> Dictionary:
		var last := yes()
		for change: Dictionary in versions[index].changes:
			var answer := await carry_out(change)
			if not answer.ok:
				last = answer
		return last
	var first: Dictionary = await show_version.call(1)
	if not first.ok:
		await show_version.call(0)
		return first
	panel.leaf(names, show_version, func(name: String) -> void: tell({"words": "/bring " + name}, {}))
	return yes()


## Errors of the engine and of scripts, since the last frame.
func _tell_trouble() -> void:
	for trouble: Dictionary in ears.take():
		scripts.note_trouble(trouble)
		var now := Time.get_ticks_msec()
		if now - _told.get(trouble.text, -TROUBLE_AGAIN_MSEC) >= TROUBLE_AGAIN_MSEC and is_linked:
			_told[trouble.text] = now
			send({"trouble": trouble})


func _setting(name: String) -> String:
	return str(ProjectSettings.get_setting(SETTING % name, ""))


func _private_entry() -> bool:
	return _setting("room").contains(".private-")


## On a page without an address it is the page's own server.
func _find_address() -> String:
	var given := _setting("address")
	if given.is_empty() and OS.has_feature("web"):
		if _private_entry():
			return JavaScriptBridge.eval("location.protocol.replace('http', 'ws') + '//' + location.host + location.pathname + 'live'", true)
		return JavaScriptBridge.eval("location.protocol.replace('http', 'ws') + '//' + location.host + '/live'", true)
	return given


## By this name a workshop that asks for no code knows the game again. On a page the browser says who it is, with a cookie.
func _name_of_device() -> String:
	if _private_entry() or OS.has_feature("web"):
		return ""
	var name := str(kept("device", ""))
	if name.is_empty():
		name = Crypto.new().generate_random_bytes(16).hex_encode()
		keep("device", name)
	return name


## From the address of the page (#code=1234), from the start (-- --code=1234), from the settings, or as
## it was used the last time.
func _find_code() -> String:
	var found := ""
	if OS.has_feature("web"):
		found = JavaScriptBridge.eval("(/[#?&]code=(\\w+)/.exec(location.href) || ['', ''])[1]", true)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--code="):
			found = argument.trim_prefix("--code=")
	if found.is_empty():
		found = _setting("code")
	return str(kept("code", "")) if found.is_empty() else found


## Something that this device remembers.
func kept(name: String, otherwise: Variant) -> Variant:
	var file := ConfigFile.new()
	if not FileAccess.file_exists(KEPT) or file.load(KEPT) != OK:
		return otherwise
	return file.get_value("live", name, otherwise)


func keep(name: String, value: Variant) -> void:
	var file := ConfigFile.new()
	if FileAccess.file_exists(KEPT):
		file.load(KEPT)
	file.set_value("live", name, value)
	file.save(KEPT)


func _make_work() -> void:
	DirAccess.make_dir_recursive_absolute(WORK)
	_remove_left_work()
	work = WORK + "%d_%s/" % [_now(), Crypto.new().generate_random_bytes(8).hex_encode()]
	DirAccess.make_dir_absolute(work)


## Each page has its own copy of the storage of the browser, so there everything was left behind.
func _remove_left_work() -> void:
	var is_page := OS.has_feature("web")
	var is_left := func(path: String) -> bool: return is_page or FileAccess.get_modified_time(path) < _now() - LEFT_SECONDS
	# Older builds had no folders in here.
	for file in DirAccess.get_files_at(WORK):
		if is_left.call(WORK + file):
			DirAccess.remove_absolute(WORK + file)
	for name in DirAccess.get_directories_at(WORK):
		var folder := WORK + name + "/"
		# An empty one has only the time in its name.
		var is_new := name.get_slice("_", 0).to_int() >= _now() - LEFT_SECONDS
		if is_page or not is_new and Array(DirAccess.get_files_at(folder)).all(func(file: String) -> bool: return is_left.call(folder + file)):
			_remove_work(folder)


## Windows keeps the files that are still open. They go at a later start.
func _remove_work(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder + file)
	DirAccess.remove_absolute(folder)


func _now() -> int:
	return int(Time.get_unix_time_from_system())


## This game has a save of its own. The first time it begins with a copy of the other one.
func _bring_save() -> void:
	if not ProjectSettings.get_setting("application/config/use_custom_user_dir", false) or FileAccess.file_exists("user://save.json"):
		return
	var own := OS.get_user_data_dir()
	var other := own.get_base_dir().path_join("godot/app_userdata").path_join(ProjectSettings.get_setting("application/config/name"))
	if not DirAccess.dir_exists_absolute(other):
		return
	for file in DirAccess.get_files_at(other):
		# Older saves that were set aside stay where they are.
		if file == "save.json" or not file.begins_with("save.") and file.get_extension() in ["cfg", "json"]:
			DirAccess.copy_absolute(other.path_join(file), own.path_join(file))


## Lay files over those of the game: path -> content. From now on whoever reads one gets it.
func lay_over(files: Dictionary[String, PackedByteArray]) -> bool:
	var number := DirAccess.get_files_at(work).size()
	while FileAccess.file_exists(work + "%d.zip" % number):
		number += 1
	# It stays open for reading, so each change is a file of its own.
	var place := work + "%d.zip" % number
	var zip := ZIPPacker.new()
	if zip.open(place) != OK:
		return false
	for path in files:
		var inside := path.trim_prefix("res://")
		var parts := {inside: files[path]}
		if FileAccess.file_exists(path + ".remap"):
			# The build has converted it, and leads whoever asks for it to that.
			parts[inside + ".remap"] = ('[remap]\n\npath="%s"\n' % path).to_utf8_buffer()
		for part: String in parts:
			zip.start_file(part)
			zip.write_file(parts[part])
			zip.close_file()
	return zip.close() == OK and ProjectSettings.load_resource_pack(place, true)
