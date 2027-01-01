extends SceneTree
## How an installed game finds the workshop in the house, tools/live/game/live_finder.gd: what it
## takes from an answer and what not, and what the player is asked. Everything stays on this
## computer: the stand-in for the network listens on 127.0.0.1, and no name is looked up.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Finger := preload("res://tests/fixtures/finger.gd")
const Finder := preload("res://tools/live/game/live_finder.gd")
const LINK := "res://tools/live/game/live_link.gd"
const LOCAL := "127.0.0.1"
const ID := 0x1234
## An address as it stands in an answer.
const IN_THE_HOUSE: Array[int] = [172, 20, 0, 5]
const WAIT_MSEC := 15_000
## A phone held sideways and upright. Their points are as large as the pixels of the window.
const PHONES: Array[Vector2i] = [Vector2i(844, 390), Vector2i(390, 844)]
const WIDE := Vector2i(1280, 720)
## So far beside what it aims at a finger can come down, in points.
const ASTRAY := 11.0
const ATTIC := {"name": "Attic", "host": "attic.example.home", "port": 443}
## Another one on the same computer.
const BARN := {"name": "Barn 2", "host": "attic.example.home", "port": 8443}
const NEVER := "No, do not ask again"
## The way back from there, in the settings.
const LINE: StringName = Finder.Switch.LINE
## Nothing is wrong with its announcement, and it could have a good certificate for its name. It is only not ours.
const STRANGER := {"name": "Attic", "host": "attic.example.com", "port": 443}

var failures := 0
var _network := PacketPeerUDP.new()
var _link: Node
## What was answered to the question of _ask().
var _given: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_check_read()
	_check_broken()
	_check_wrong_words()
	_check_foreign_names()
	_check_addresses()

	_expect(_network.bind(0, LOCAL) == OK, "the stand-in listens")
	Finder.group = LOCAL
	Finder.port = _network.get_local_port()
	Finder.asks_from = PackedStringArray([LOCAL])
	change_scene_to_file("res://src/main/main.tscn")
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	ProjectSettings.set_setting("live/host", ATTIC.host)
	await _check_given_address()
	await _check_no_name()
	await _check_not_found()
	await _check_only_nonsense()
	await _check_stranger()
	await _check_no()
	await _check_yes()
	await _check_stopped_for_good()
	await _check_never()
	await _check_way_back()
	await _check_room()
	for size in PHONES:
		await _check_fingers(size)
		await _check_large_letters(size)
	await _check_order()
	await _check_held_keys()
	await _check_held_stick()
	# Upright the chat ends above the answers.
	for size: Vector2i in [WIDE, PHONES[0]]:
		await _check_above_chat(size)
	await _check_chat_afterwards()
	await _check_two()
	await _check_outside()
	await _check_certificate()

	for file: String in ["live.cfg", "look.json"]:
		DirAccess.remove_absolute("user://" + file)
	print("live finder: %d failure(s)" % failures)
	quit(mini(failures, 1))


# What is taken from an answer.


func _check_read() -> void:
	_expect(_read(_answer([ATTIC])) == [ATTIC], "one workshop: %s" % [_read(_answer([ATTIC]))])
	_expect(_read(_answer([ATTIC, BARN])) == [ATTIC, BARN], "two in one answer")
	_expect(_read(_answer([ATTIC.merged({"more": ["code=4711", "token=abc", "address=wss://elsewhere.example.com"]})])) == [ATTIC], "nothing else is taken from it, and no code")
	_expect(Finder.address_of(ATTIC) == "wss://attic.example.home/live", "always encrypted")
	_expect(Finder.address_of(BARN) == "wss://attic.example.home:8443/live", "with another port")
	_expect(Finder.read(_answer([ATTIC]), ID + 1, ATTIC.host).is_empty(), "an answer to another question")
	var question: PackedByteArray = Finder._question(ID)
	_expect(question.slice(12) == _name("_nokomon-live._tcp.local") + PackedByteArray([0, 12, 0, 1]), "it asks for the service")
	_expect(_read(question).is_empty(), "a question is no answer")


func _check_broken() -> void:
	var whole := _answer([ATTIC, BARN])
	for length in whole.size():
		_expect(_read(whole.slice(0, length)).is_empty(), "cut after %d bytes" % length)
	var padded := whole.duplicate()
	padded.resize(Finder.MOST_BYTES + 1)
	_expect(_read(padded).is_empty(), "too large")
	var many := whole.duplicate()
	many[7] = Finder.MOST_RECORDS + 1
	_expect(_read(many).is_empty(), "too many records")

	# A name that leads to itself, two that lead to each other, one that leads forward, and one that leads outside.
	var head := PackedByteArray([ID >> 8, ID & 0xFF, 0x84, 0, 0, 0, 0, 1, 0, 0, 0, 0])
	var rest := PackedByteArray([0, 12, 0, 1, 0, 0, 0, 9, 0, 0])
	for loop: Array in [[0xC0, 12], [0xC0, 14, 0xC0, 12], [1, 65, 0xC0, 12], [0xC0, 20], [0xFF, 0xFF], [0xC0], [0x80, 0], [63]]:
		_expect(_read(head + PackedByteArray(loop) + rest).is_empty(), "the name %s" % [loop])
	var long := PackedByteArray()
	for index in 5:
		long.append(60)
		for letter in 60:
			long.append(65)
	_expect(_read(head + long + PackedByteArray([0]) + rest).is_empty(), "a name of 300 letters")

	# Nonsense: whatever comes out of it is still short, plain and in order.
	var random := RandomNumberGenerator.new()
	random.seed = 7
	for round in 3000:
		var bytes := whole.duplicate()
		for change in random.randi_range(1, 6):
			bytes[random.randi_range(2, bytes.size() - 1)] = random.randi_range(0, 255)
		for one: Dictionary in _read(bytes):
			_expect(one.size() == 3 and Finder._is_name(one.name) and Finder._is_host(one.host) and one.port > 0 and one.port < 65536, "nonsense: %s" % [one])
	for round in 500:
		var bytes := PackedByteArray([ID >> 8, ID & 0xFF, 0x84, 0, 0, 0, 0, 3, 0, 0, 0, 0])
		for index in random.randi_range(0, 200):
			bytes.append(random.randi_range(0, 255))
		_expect(_read(bytes).is_empty(), "only nonsense")


func _check_wrong_words() -> void:
	for wrong: Dictionary in [
		{"name": "A".repeat(25)}, {"name": ""}, {"name": " Attic"}, {"name": "At\ntic"}, {"name": "Attic\u202e"}, {"name": "<b>Attic"}, {"name": "At.tic"},
		{"host": ""}, {"host": "attic"}, {"host": "203.0.113.9"}, {"host": "attic.example.home/x"}, {"host": "attic.example.home:1"}, {"host": "me@attic.example.home"},
		{"host": "a".repeat(30) + ".example.home"}, {"host": "attic..home"}, {"host": "-attic.home"},
		{"version": "2"}, {"version": ""}, {"version": "1".repeat(200)}, {"port": 0},
		{"at": []}, {"at": [[203, 0, 113, 9]]}, {"at": [IN_THE_HOUSE, [203, 0, 113, 9]]}, {"at": [[127, 0, 0, 1]]},
	]:
		_expect(_read(_answer([ATTIC.merged(wrong, true)])).is_empty(), "%s is refused" % [wrong])
	_expect(_read(_answer([ATTIC.merged({"host": "ATTIC.example.home"}, true)])) == [ATTIC], "a name is the same in large letters")


## Each of them is a workshop for a game that knows it by this name, and none for any other game.
func _check_foreign_names() -> void:
	for foreign: String in [STRANGER.host, "barn.example.home", "example.home", "attic.example.home.example.com", "an.attic.example.home",
			"attic.example.hom", "attic.example.homes", "attic-example.home", "att1c.example.home"]:
		var workshop := ATTIC.merged({"host": foreign}, true)
		_expect(Finder.read(_answer([workshop]), ID, foreign) == [workshop], "%s is well announced" % foreign)
		_expect(_read(_answer([workshop])).is_empty(), "%s is not ours" % foreign)
		var other := workshop.merged({"name": "Shed"}, true)
		_expect(_read(_answer([other, ATTIC])) == [ATTIC] and _read(_answer([ATTIC, other])) == [ATTIC], "only ours beside %s" % foreign)
	_expect(Finder.read(_answer([ATTIC]), ID, "").is_empty(), "without a name nobody is ours")


func _check_addresses() -> void:
	# The networks at home, by their first two numbers.
	for network: Array in [[10, 0], [10, 255], [172, 16], [172, 31], [192, 168]]:
		_expect(Finder.is_private("%d.%d.0.1" % network), "%s is in the house" % [network])
	for address: String in ["fd12:3456::1", "fc00::1"]:
		_expect(Finder.is_private(address), "%s is in the house" % address)
	for address: String in ["", "x", "8.8.8.8", "172.15.0.1", "172.32.0.1", "192.169.0.1", "169.254.1.1", "127.0.0.1", "0.0.0.0", "224.0.0.251", "::1", "fe80::1", "2001:db8::1", "fc::1", "1.10.0.1"]:
		_expect(not Finder.is_private(address), "%s is not" % address)


# What the player is asked.


func _check_given_address() -> void:
	ProjectSettings.set_setting("live/address", "ws://127.0.0.1:1/live")
	await _begin()
	await _expect_no_line("a game that was given an address")
	_expect(_finder() == null and _link.address == "ws://127.0.0.1:1/live", "a game that was given an address does not look")
	await _end()
	ProjectSettings.set_setting("live/address", "")


func _expect_no_line(which: String) -> void:
	var list: MenuList = (await _open_settings())._list
	_expect(list._buttons.keys() == [MenuList.SOUND, StartMenu.PACKS, MenuList.SHAKING, StartMenu.CREDITS, StartMenu.BACK], "%s has no line in the settings: %s" % [which, list._buttons.keys()])
	change_scene_to_file("res://src/main/main.tscn")
	await _settle()


func _check_no_name() -> void:
	ProjectSettings.set_setting("live/host", "")
	await _begin()
	_expect(_finder() == null, "a game that was told no name does not look")
	await create_timer(0.3, true, false, true).timeout
	_expect(_network.get_available_packet_count() == 0 and _link.address.is_empty(), "and asks nobody")
	await _expect_no_line("a game that was told no name")
	await _end()
	# As it stands in a certificate, in whatever letters.
	ProjectSettings.set_setting("live/host", "Attic.example.home")


func _check_not_found() -> void:
	await _begin()
	var start := Time.get_ticks_msec()
	_expect(not (await _asked()).is_empty(), "it asks the network")
	while _finder() != null and _question() == null and Time.get_ticks_msec() - start < WAIT_MSEC:
		await process_frame
	var took := Time.get_ticks_msec() - start
	_expect(took > 2500 and took < 5000, "it listens for three seconds: %d" % took)
	_expect(_question() == null and _link.address.is_empty() and _link.panel._lines.get_child_count() == 0, "nothing is shown, and the game goes on as always")
	_expect(_network.get_available_packet_count() == 0, "it has asked once")
	await _end()


func _check_only_nonsense() -> void:
	await _begin()
	var id := await _asked()
	for bytes: PackedByteArray in ["hello".to_utf8_buffer(), id, id + PackedByteArray([0x84, 0]), id + _answer([ATTIC.merged({"at": [[203, 0, 113, 9]]})]).slice(2)]:
		_network.put_packet(bytes)
	for index in 100:
		_network.put_packet(id)
	var start := Time.get_ticks_msec()
	while _finder() != null and _question() == null and Time.get_ticks_msec() - start < WAIT_MSEC:
		await process_frame
	_expect(_finder() == null and _question() == null and _link.address.is_empty(), "nonsense is as nobody, and nothing is shown")
	await _end()


## More of them than are ever offered, and they come first.
func _check_stranger() -> void:
	await _begin()
	var id := await _asked()
	var strangers := range(Finder.MOST_WORKSHOPS + 1).map(func(index: int) -> Dictionary: return STRANGER.merged({"port": 443 + index}, true))
	for stranger: Dictionary in strangers:
		_network.put_packet(id + _answer([stranger]).slice(2))
	var start := Time.get_ticks_msec()
	while _finder() != null and _question() == null and Time.get_ticks_msec() - start < WAIT_MSEC:
		await process_frame
	_expect(_finder() == null and _question() == null and _link.address.is_empty(), "a stranger is never offered")
	await _end()

	await _begin()
	id = await _asked()
	for workshop: Dictionary in strangers + [ATTIC]:
		_network.put_packet(id + _answer([workshop]).slice(2))
	var question := await _wait_for_question()
	_expect(_words(question) == ["Workshop found. Connect?", "No", NEVER, "Yes, Attic\nattic.example.home"], "strangers do not hide ours: %s" % [_words(question)])
	await _wait_until_it_hears(question)
	await _press(KEY_ESCAPE)
	await _end()


func _check_no() -> void:
	await _begin()
	await _tell([ATTIC])
	var question := await _wait_for_question()
	_expect(_words(question) == ["Workshop found. Connect?", "No", NEVER, "Yes, Attic\nattic.example.home"], "the question: %s" % [_words(question)])
	_expect(_link.address.is_empty(), "nothing happens before a yes")
	# Somebody was pressing keys already.
	await create_timer(0.2, true, false, true).timeout
	await _press(KEY_ENTER)
	_expect(_question() != null, "a key that was meant for the menu is no answer")
	await _wait_until_it_hears(question)
	await _press(KEY_ENTER)
	_expect(_question() == null and _link.address.is_empty(), "the first thing to press says no")
	await process_frame
	_expect(_finder() == null, "and it does not ask again")
	await _end()

	await _begin()
	await _tell([ATTIC])
	question = await _wait_for_question()
	await _wait_until_it_hears(question)
	await _press(KEY_DOWN)
	await _press(KEY_ESCAPE)
	_expect(_question() == null and _link.address.is_empty(), "Escape says no")
	await _end()


func _check_yes() -> void:
	await _begin()
	var looked_up: Array[String] = []
	_finder().resolve = func(host: String) -> PackedStringArray:
		looked_up.append(host)
		return PackedStringArray(["fd00::5"])
	_finder().patience = 0.2
	await _tell([ATTIC])
	var question := await _wait_for_question()
	_expect(looked_up.is_empty(), "no name is looked up before a yes")
	await _wait_until_it_hears(question)
	for time in 2:
		await _press_button(JOY_BUTTON_DPAD_DOWN)
	await _press_button(JOY_BUTTON_A)
	_expect(_question() == null and looked_up == ["attic.example.home"] and _link.address == "wss://attic.example.home/live", "a yes with the gamepad: %s" % _link.address)
	while _finder() != null:
		await process_frame
	_expect("does not answer" in _link.panel._toast_words.text, "the player hears that nobody is there")
	await _end()


## After a yes the workshop can close the door for good. Then the game does not go on trying, and does not say so.
func _check_stopped_for_good() -> void:
	# The code is missing: the panel asks for it, and that stays what the player reads.
	await _say_yes()
	_link._on_closed(4001, "wrong code")
	await _wait_until_it_has_ended()
	_expect(_link._asks_for_code and "asks for its code" in _link.panel._toast_words.text, "the workshop wants a code: %s" % _link.panel._toast_words.text)
	await _end()

	# The chat is open already.
	await _say_yes()
	_link.panel.open(false)
	_link._on_closed(4001, "wrong code")
	await _wait_until_it_has_ended()
	_expect(_notes() == ["Which code does the workshop show? Type it here."], "nor in the open chat: %s" % [_notes()])
	await _end()

	# The code is that of another player.
	await _say_yes()
	var begun: Array[int] = []
	_link.begin_anew = func(player: int) -> void: begun.append(player)
	_link._on_closed(4002, "2")
	await _wait_until_it_has_ended()
	_expect(begun == [2] and _link.panel._toast_words.text.is_empty() and _notes() == ["One moment, the game begins anew."], "the game begins anew: %s" % [_notes()])
	await _end()

	# These do go on trying: the line was cut, and the player has typed the code but nobody is there any more.
	await _say_yes()
	_link._on_closed(1006)
	await _wait_until_it_has_ended()
	_expect("goes on trying" in _link.panel._toast_words.text, "a line that was cut is tried again")
	await _end()
	await _say_yes()
	_link._on_closed(4001, "wrong code")
	_link.use_code("4711")
	await _wait_until_it_has_ended()
	_expect("goes on trying" in _link.panel._toast_words.text, "with a new code it is tried again")
	await _end()


func _check_never() -> void:
	await _begin()
	await _tell([ATTIC, BARN])
	var question := await _wait_for_question()
	_expect(question._list.selected_option() == &"no", "the plain no is chosen at first")
	await _wait_until_it_hears(question)
	await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	_expect(_question() == null and _link.address.is_empty(), "no for good is a no")
	_expect("Settings" in _link.panel._toast_words.text, "the player hears where the way back is: %s" % _link.panel._toast_words.text)
	await _end()

	await _expect_silence("the next start")
	# It counts for this name alone, in whatever letters.
	ProjectSettings.set_setting("live/host", "ATTIC.EXAMPLE.HOME")
	await _expect_silence("the same name in large letters")
	ProjectSettings.set_setting("live/host", "barn.example.home")
	await _begin()
	_expect(not (await _asked()).is_empty(), "a game with another name looks for it")
	await _end()
	ProjectSettings.set_setting("live/host", ATTIC.host)

	# Whatever else is remembered is still there, and nonsense in the file counts as never asked.
	await _begin()
	_link.keep("code", "4711")
	await _end()
	await _expect_silence("another thing is kept beside it")
	_expect(_link_kept("code") == "4711", "and that one is there, too")
	for nonsense: Variant in ["attic.example.home", 7, {"attic.example.home": true}, [7, null]]:
		_keep(Finder.Switch.KEPT, nonsense)
		await _begin()
		_expect(not (await _asked()).is_empty(), "nonsense in the file: %s" % [nonsense])
		await _end()
	_keep(Finder.Switch.KEPT, [ATTIC.host])


## One line in the settings of the start menu, in a game that was told a name, and in no other.
func _check_way_back() -> void:
	await _begin()
	var menu := await _open_settings()
	var list: MenuList = menu._list
	_expect(list._buttons.keys() == [MenuList.SOUND, StartMenu.PACKS, MenuList.SHAKING, StartMenu.CREDITS, LINE, StartMenu.BACK], "one line more: %s" % [list._buttons.keys()])
	_expect(list.option_text(LINE) == "Find the Workshop: Off", "it says how it is: %s" % list.option_text(LINE))
	# Said with a sound pack, and it has to stay readable.
	menu._for_adults.show()
	await process_frame
	var frame: Rect2 = (list.get_parent().get_parent() as Control).get_global_rect()
	_expect(not frame.intersects(menu._for_adults.get_global_rect()) and is_equal_approx(frame.size.x, StartMenu.WIDTH), "it has room: %s, %s" % [frame, menu._for_adults.get_global_rect()])
	_expect(list.selected_option() == MenuList.SOUND, "and the first line is still the chosen one")
	# It is there again after the other pages that the same list shows.
	await _press(KEY_ENTER)
	_expect(list.has_option(MenuList.SOUND_BACK) and not list.has_option(LINE), "not among the sounds")
	await _press(KEY_ESCAPE)
	_expect(list.has_option(LINE) and list._buttons.size() == 6, "once only after the sounds")
	menu._on_picked(StartMenu.PACKS)
	await process_frame
	_expect(not list.has_option(LINE), "not among the packs")
	await _press(KEY_ESCAPE)
	_expect(list.has_option(LINE) and list.selected_option() == StartMenu.PACKS, "and the player is where they were")

	list.focus(LINE)
	_network_is_empty()
	await _press(KEY_ENTER)
	_expect(list.option_text(LINE) == "Find the Workshop: On" and list.selected_option() == LINE, "the way back")
	await _tell([ATTIC])
	var question := await _wait_for_question()
	_expect(_words(question)[0] == "Workshop found. Connect?" and _link.address.is_empty(), "it looks at once, and asks")
	await _wait_until_it_hears(question)
	await _press(KEY_ENTER)
	_expect(_question() == null and list.selected_option() == LINE, "and then the player is back at the line")
	await _press(KEY_ESCAPE)
	_expect(not list.has_option(LINE) and list.has_option(StartMenu.NEW_GAME), "not on the first page")
	await _end()

	await _begin()
	_expect(not (await _asked()).is_empty(), "it looks at the next start, too")
	# The player says so before anybody has answered.
	menu = await _open_settings()
	(menu._list._buttons[LINE] as Button).pressed.emit()
	await process_frame
	_expect(_finder() == null and menu._list.option_text(LINE) == "Find the Workshop: Off", "and off in the middle of it")
	await _end()
	await _expect_silence("off in the settings")
	_keep(Finder.Switch.KEPT, [])

	# Connected already: nobody is looked for.
	await _begin()
	await _asked()
	_link.address = "wss://attic.example.home/live"
	menu = await _open_settings()
	for time in 2:
		(menu._list._buttons[LINE] as Button).pressed.emit()
	await process_frame
	_expect(_finder() == null and menu._list.option_text(LINE) == "Find the Workshop: On", "it does not look while it has a workshop")
	await _end()
	change_scene_to_file("res://src/main/main.tscn")
	await _settle()


## The most that are ever offered, in the lowest window there is. What has no room is scrolled to.
func _check_room() -> void:
	await _begin()
	for size in [WIDE] + PHONES:
		root.size = size
		var question := await _ask(Finder.MOST_WORKSHOPS)
		_expect_in_window(question, "%s, the most workshops" % size)
		await _list_hears(question)
		for index in _answers(question).size():
			await process_frame
			var button: Button = _answers(question)[index]
			_expect(button.has_focus(), "%s: the keys go from the top to the bottom" % size)
			_expect(_scroll(question).get_global_rect().grow(1).encloses(button.get_global_rect()), "%s: answer %d comes into view" % [size, index])
			await _press(KEY_DOWN)
		question._end(Finder.Question.NO)
		await process_frame
	root.size = WIDE
	await _end()


## Yes lets a workshop change the game. Whoever aims at a no must not get it, even before the game
## has noticed that it is played by touch.
func _check_fingers(size: Vector2i) -> void:
	await _begin()
	root.size = size
	for count: int in [1, 2]:
		var which := "%s, %d of them" % [size, count]
		Prompts.device = Prompts.Device.KEYS
		var question := await _ask(count)
		_expect_in_window(question, which)
		var points := root.get_final_transform().get_scale().y
		var places := _answers(question).map(func(button: Button) -> Rect2: return button.get_global_rect())
		for place: Rect2 in places:
			_expect(place.size.y * points >= FingerSize.POINTS, "%s: %.1f points high" % [which, place.size.y * points])
		var between_no: float = (places[1].position.y - places[0].end.y) * points
		var above_yes: float = (places[2].position.y - places[1].end.y) * points
		_expect(above_yes >= 2 * ASTRAY and above_yes >= 3 * between_no, "%s: %.1f points above yes, %.1f between the two no" % [which, above_yes, between_no])
		await _touch(question, places[2].get_center(), places[2].get_center())
		_expect(_given == [0], "%s: a finger on yes: %s" % [which, _given])

		# All along the edges of each no, on them and a little astray.
		for index in 2:
			var expected := [Finder.Question.NO, Finder.Question.NEVER][index] as int
			for across: float in [0.02, 0.5, 0.98]:
				for astray: float in [-ASTRAY, -1.0, 1.0, ASTRAY]:
					for from_below: bool in [false, true]:
						question = await _ask(count)
						var place := _answers(question)[index].get_global_rect() as Rect2
						var edge := place.end.y + astray / points if from_below else place.position.y - astray / points
						var at := Vector2(place.position.x + place.size.x * across, edge)
						await _touch(question, at, at)
						_expect(_given.all(func(answer: int) -> bool: return answer < 0), "%s: at %s, beside %s, it says yes: %s" % [which, at, place, _given])
						_expect(astray > 0 or _given == [expected], "%s: at %s, on %s, it says %s" % [which, at, place, _given])
						_close(question)
			# Nor does a finger that slips from there to the yes.
			question = await _ask(count)
			await _touch(question, _answers(question)[index].get_global_rect().get_center(), _answers(question)[2].get_global_rect().get_center())
			_expect(not 0 in _given, "%s: a finger that slips does not say yes: %s" % [which, _given])
			_close(question)
	# The phone is turned while the question is there.
	var turned := await _ask(1)
	root.size = Vector2i(size.y, size.x)
	await _wait_for_places()
	_expect_in_window(turned, "%s, turned" % size)
	for button: Button in _answers(turned):
		_expect(button.size.y * root.get_final_transform().get_scale().y >= FingerSize.POINTS, "%s, turned: %s" % [size, button.size])
	_close(turned)
	root.size = WIDE
	await _end()


## As large as the words of a talk are on a phone, with the longest names.
func _check_large_letters(size: Vector2i) -> void:
	await _begin()
	root.size = size
	var question := await _ask(2, {"name": "W".repeat(Finder.LONGEST_NAME), "host": "m".repeat(Finder.LONGEST_HOST - 5) + ".home"}, LargeLetters.LARGER)
	_expect_in_window(question, "%s, large letters" % size)
	var shown := _scroll(question).get_global_rect()
	_expect(shown.grow(1).encloses(_answers(question)[0].get_global_rect()), "%s, large letters: no is there at once: %s in %s" % [size, _answers(question)[0].get_global_rect(), shown])
	# A finger pulls the rest into view, and says nothing with it.
	var last: Button = _answers(question)[3]
	_expect(not shown.encloses(last.get_global_rect()), "%s, large letters: there is something to pull" % size)
	await _list_hears(question)
	var finger := Finger.new(self)
	# This computer may have no touchscreen, and then the engine lets no finger pull a list.
	Input.emulate_touch_from_mouse = true
	for time in 12:
		if shown.grow(1).encloses(last.get_global_rect()):
			break
		await finger.swipe(shown.get_center(), Vector2(0, -150))
	_expect(shown.grow(1).encloses(last.get_global_rect()), "%s, large letters: the last one comes into view: %s in %s" % [size, last.get_global_rect(), shown])
	_expect(_given.is_empty(), "%s, large letters: pulling is no answer: %s" % [size, _given])
	await _touch(question, last.get_global_rect().get_center(), last.get_global_rect().get_center())
	Input.emulate_touch_from_mouse = false
	_expect(_given == [1], "%s, large letters: and there it can be chosen: %s" % [size, _given])
	root.size = WIDE
	await _end()


## Keys and gamepad go in the order in which the answers stand, and begin at the plain no.
func _check_order() -> void:
	await _begin()
	var presses: Array[Callable] = [_press.bind(KEY_DOWN), _press_button.bind(JOY_BUTTON_DPAD_DOWN)]
	for press in presses:
		var question := await _ask(2)
		await _list_hears(question)
		var order: Array[StringName] = []
		for answer in 4:
			order.append(question._list.selected_option())
			await press.call()
		_expect(order == [&"no", &"never", &"0", &"1"], "one after the other: %s" % [order])
		question._end(Finder.Question.NO)
		await process_frame
	await _end()


## Somebody still walks when the question comes, or begins to before it hears. What repeats itself from then
## moves nothing, so the next F does not say yes.
func _check_held_keys() -> void:
	await _begin()
	for key: Key in [KEY_S, KEY_DOWN, KEY_W, KEY_UP]:
		for is_before: bool in [true, false]:
			var which := "%s, held since %s" % [OS.get_keycode_string(key), "before the question" if is_before else "it came"]
			if is_before:
				await _key(key, true)
			var question := await _ask(1)
			if not is_before:
				await _key(key, true)
			await _wait_until_it_hears(question)
			# So many that they would end on the yes.
			for time in 8 if key in [KEY_S, KEY_DOWN] else 7:
				await _key(key, true, true)
				_expect(question._list.selected_option() == &"no", "%s: after %d repeats %s is chosen" % [which, time + 1, question._list.selected_option()])
			await _press(KEY_F)
			_expect(_given == [Finder.Question.NO], "%s: F says no: %s" % [which, _given])
			_close(question)
			await _key(key, false)

	# Two are held, and only one is let go.
	for key: Key in [KEY_S, KEY_DOWN]:
		await _key(key, true)
	var question := await _ask(1)
	await _wait_until_it_hears(question)
	await _key(KEY_S, false)
	await _key(KEY_DOWN, true, true)
	_expect(question._list.selected_option() == &"no", "the other one is still held")
	await _key(KEY_DOWN, false)
	# From here on a key works as in the menus, and repeats itself.
	await _key(KEY_S, true)
	_expect(question._list.selected_option() == &"never", "a new press moves the choice")
	await _key(KEY_S, true, true)
	_expect(question._list.selected_option() == &"0", "and so does holding it")
	await _key(KEY_S, false)
	_close(question)

	# Nobody has to let go to say no.
	await _key(KEY_S, true)
	question = await _ask(1)
	await _wait_until_it_hears(question)
	await _press(KEY_ESCAPE)
	_expect(_given == [Finder.Question.NO], "Escape says no while another key is held: %s" % [_given])
	_close(question)
	await _key(KEY_S, false)
	await _end()


## A stick that is held never stands quite still, so it goes on telling where it is.
func _check_held_stick() -> void:
	await _begin()
	for pad: int in [0, 1]:
		for way: float in [1.0, -1.0]:
			for is_before: bool in [true, false]:
				var which := "stick %d at %d, held since %s" % [pad, way, "before the question" if is_before else "it came"]
				if is_before:
					await _push(pad, way)
				var question := await _ask(1)
				if not is_before:
					await _push(pad, way)
				await _wait_until_it_hears(question)
				# The last ones are on their way back, and around the place where a push begins.
				for value: float in [0.97, 1.0, 0.96, 0.45, 0.55, 0.45, 0.55]:
					await _push(pad, way * value)
					_expect(question._list.selected_option() == &"no", "%s: at %.2f %s is chosen" % [which, value, question._list.selected_option()])
				await _press_button(JOY_BUTTON_A)
				_expect(_given == [Finder.Question.NO], "%s: the button says no: %s" % [which, _given])
				_close(question)
				await _push(pad, 0.0)

	# Let go before the question hears, or after: the next push moves the choice once.
	for is_early: bool in [true, false]:
		await _push(0, 1.0)
		var question := await _ask(1)
		if is_early:
			await _push(0, 0.0)
		await _wait_until_it_hears(question)
		await _push(0, 0.0)
		for value: float in [1.0, 0.97]:
			await _push(0, value)
			_expect(question._list.selected_option() == &"never", "let go %s: a new push moves the choice once: %s" % ["early" if is_early else "late", question._list.selected_option()])
		await _push(0, 0.0)
		_close(question)
	await _end()


## The question lies above the open chat, for the mouse and for a finger as for the eye.
func _check_above_chat(size: Vector2i) -> void:
	await _begin()
	root.size = size
	_link.panel.open(false)
	for index in 2:
		var expected := [Finder.Question.NO, Finder.Question.NEVER][index] as int
		for press: Callable in [_click, _tap]:
			for across: float in [0.1, 0.5, 0.9]:
				var question := await _ask(1)
				await _list_hears(question)
				var both: Rect2 = _answers(question)[index].get_global_rect().intersection(_link.panel._panel.get_global_rect())
				_expect(both.has_area(), "%s: the chat lies under no %d" % [size, index])
				await press.call(both.position + both.size * Vector2(across, 0.5))
				_expect(_given == [expected], "%s: %s on no %d, above the chat: %s" % [size, press.get_method(), index, _given])
				_close(question)
	root.size = WIDE
	await _end()


func _check_chat_afterwards() -> void:
	await _begin()
	var panel: CanvasLayer = _link.panel
	panel.open(false)
	await _wait_for_places()
	# Somebody pulls at the chat just then, and lets go while the question is there.
	var inside: Vector2 = panel._scroll.get_global_rect().get_center()
	await _mouse(inside, true)
	_expect(panel._dragging == panel.MOUSE, "the mouse has the chat")
	var question := await _ask(1)
	await _list_hears(question)
	await _mouse(inside, false)
	_expect(panel._dragging == panel.NO_FINGER, "and has let go of it")
	var close: Vector2 = panel._close.get_global_rect().get_center()
	_expect(not question._frame.get_global_rect().has_point(close), "the cross of the chat is beside the question")
	await _click(close)
	_expect(panel.is_open and _given.is_empty(), "the chat hears nothing while the question is there")
	_close(question)
	await process_frame
	await _click(close)
	_expect(not panel.is_open, "and hears again after it")
	await _end()


func _expect_silence(when: String) -> void:
	await _begin()
	_expect(_finder() == null, "%s: no search" % when)
	await create_timer(0.3, true, false, true).timeout
	_expect(_network.get_available_packet_count() == 0 and _question() == null and _link.address.is_empty(), "%s: no question" % when)
	await _end()


## A yes, for a workshop that the link then goes to.
func _say_yes() -> void:
	await _begin()
	_finder().resolve = func(_host: String) -> PackedStringArray: return PackedStringArray(["fd00::5"])
	_finder().patience = 0.2
	await _tell([ATTIC])
	var question := await _wait_for_question()
	await _wait_until_it_hears(question)
	for time in 2:
		await _press(KEY_DOWN)
	await _press(KEY_ENTER)
	_expect(not _link.address.is_empty(), "the link has an address")


func _wait_until_it_has_ended() -> void:
	while _finder() != null:
		await process_frame


func _notes() -> Array:
	return _link.panel._lines.get_children().map(func(line: Label) -> String: return line.text)


func _check_two() -> void:
	await _begin()
	_finder().resolve = func(_host: String) -> PackedStringArray: return PackedStringArray(["fd00::7", "fd00::8"])
	var id := await _asked()
	# One of them in two networks.
	for workshop: Dictionary in [ATTIC, BARN, ATTIC]:
		_network.put_packet(id + _answer([workshop]).slice(2))
	var question := await _wait_for_question()
	_expect(_words(question) == ["2 workshops found. Connect to one?", "No", NEVER, "Attic\nattic.example.home", "Barn 2\nattic.example.home"], "both can be chosen: %s" % [_words(question)])
	await _wait_until_it_hears(question)
	await _tap(Vector2(4, 4))
	_expect(_question() != null, "a finger beside it does nothing")
	await _tap(_answers(question)[3].get_global_rect().get_center())
	_expect(_question() == null and _link.address == "wss://attic.example.home:8443/live", "a finger chooses the second: %s" % _link.address)
	await _end()


func _check_outside() -> void:
	for addresses: Array in [["203.0.113.9"], ["fd00::5", "203.0.113.9"], []]:
		await _begin()
		_finder().resolve = func(_host: String) -> PackedStringArray: return PackedStringArray(addresses)
		await _tell([ATTIC])
		var question := await _wait_for_question()
		await _wait_until_it_hears(question)
		for time in 2:
			await _press(KEY_DOWN)
		await _press(KEY_ENTER)
		_expect(_link.address.is_empty(), "the name leads to %s, and nobody goes there" % [addresses])
		await _end()


## The link speaks only to somebody with a good certificate for the very name in the address. To anybody
## else it never says hello, and its code stays here.
func _check_certificate() -> void:
	_expect(await _speaks_to("localhost", true), "a good certificate for this name")
	_expect(not await _speaks_to("localhost", false), "a certificate that nobody vouches for is refused")
	_expect(not await _speaks_to(STRANGER.host, true), "a good certificate for another name is refused")


## Whether the link says anything to a server at localhost whose certificate is for `name`.
func _speaks_to(name: String, is_vouched_for: bool) -> bool:
	var crypto := Crypto.new()
	var key := crypto.generate_rsa(2048)
	var certificate := crypto.generate_self_signed_certificate(key, "CN=" + name)
	var options := TLSOptions.server(key, certificate)
	var server := TCPServer.new()
	_expect(server.listen(0, LOCAL) == OK, "a server with a certificate for " + name)
	await _begin()
	if is_vouched_for:
		_link.certificates = TLSOptions.client(certificate)
	_link.address = "wss://localhost:%d/live" % server.get_local_port()
	_link.set_process(true)
	var streams: Array[StreamPeerTLS] = []
	var was_refused := false
	var has_spoken := false
	var start := Time.get_ticks_msec()
	while not was_refused and not has_spoken and Time.get_ticks_msec() - start < WAIT_MSEC:
		if server.is_connection_available():
			var stream := StreamPeerTLS.new()
			stream.accept_stream(server.take_connection(), options)
			streams.append(stream)
		for stream in streams:
			stream.poll()
			has_spoken = has_spoken or stream.get_status() == StreamPeerTLS.STATUS_CONNECTED and stream.get_available_bytes() > 0
		was_refused = not streams.is_empty() and _link._socket == null
		await process_frame
	_expect(was_refused != has_spoken and not _link.is_linked, "it is decided for " + name)
	await _end()
	return has_spoken


# The parts of an answer.


## What a computer in the house answers. `more` is added to its words, `at` are its addresses.
func _answer(workshops: Array) -> PackedByteArray:
	var bytes := PackedByteArray([ID >> 8, ID & 0xFF, 0x84, 0, 0, 1, 0, workshops.size(), 0, 0, 0, 0])
	var service := bytes.size()
	bytes += _name("_nokomon-live._tcp.local") + PackedByteArray([0, 12, 0, 1])
	var others := 0
	var instances: Array[int] = []
	for workshop: Dictionary in workshops:
		# As a real one does it: the names lead back to the first one.
		var label: PackedByteArray = workshop.name.to_utf8_buffer()
		bytes += PackedByteArray([0xC0, service]) + _record(12, label.size() + 3)
		instances.append(bytes.size())
		bytes += PackedByteArray([label.size()]) + label + PackedByteArray([0xC0, service])
	for index in workshops.size():
		var workshop: Dictionary = workshops[index]
		var instance := PackedByteArray([0xC0 | instances[index] >> 8, instances[index] & 0xFF])
		var computer := _name("computer%d.local" % index)
		var port: int = workshop.port
		bytes += instance + _record(33, 6 + computer.size()) + PackedByteArray([0, 0, 0, 0, port >> 8, port & 0xFF]) + computer
		var words := PackedByteArray()
		for word: String in ["v=" + workshop.get("version", "1"), "host=" + workshop.host] + workshop.get("more", []):
			words += PackedByteArray([word.length()]) + word.to_utf8_buffer()
		bytes += instance + _record(16, words.size()) + words
		others += 2
		for address: Array in workshop.get("at", [IN_THE_HOUSE]):
			bytes += computer + _record(1, 4) + PackedByteArray(address)
			others += 1
	bytes[11] = others
	return bytes


static func _record(kind: int, size: int) -> PackedByteArray:
	return PackedByteArray([0, kind, 0x80, 1, 0, 0, 0, 10, size >> 8, size & 0xFF])


static func _name(text: String) -> PackedByteArray:
	var bytes := PackedByteArray()
	for label in text.split("."):
		bytes.append(label.length())
		bytes += label.to_utf8_buffer()
	bytes.append(0)
	return bytes


func _read(bytes: PackedByteArray) -> Array:
	return Finder.read(bytes, ID, ATTIC.host)


# The game.


## The link as in a build. It does not run by itself, so that it never looks up a made-up name.
func _begin() -> void:
	_network_is_empty()
	_link = (load(LINK) as GDScript).new()
	root.add_child(_link)
	_link.set_process(false)
	await process_frame


func _end() -> void:
	_link.panel.queue_free()
	_link.queue_free()
	await process_frame


## Wherever in the link it is.
func _finder() -> Node:
	for child in _link.find_children("*", "", true, false):
		if child.get_script() == Finder and not child.is_queued_for_deletion():
			return child
	return null


func _settle() -> void:
	while current_scene == null or not current_scene.is_node_ready():
		await process_frame
	await process_frame


## The start menu, on the page with the settings. Its save is none of the player's.
func _open_settings() -> StartMenu:
	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new("user://live_finder_test/save.json")
	change_scene_to_node(menu)
	await _settle()
	menu._on_picked(StartMenu.SETTINGS)
	await process_frame
	return menu


func _network_is_empty() -> void:
	while _network.get_available_packet_count() > 0:
		_network.get_packet()


## What stands in the file, without a link.
func _link_kept(what: String) -> Variant:
	var file := ConfigFile.new()
	file.load("user://live.cfg")
	return file.get_value("live", what, null)


func _keep(what: String, value: Variant) -> void:
	var file := ConfigFile.new()
	file.load("user://live.cfg")
	file.set_value("live", what, value)
	file.save("user://live.cfg")


func _question() -> CanvasLayer:
	for child in _link.panel.get_children():
		if child is Finder.Question and not child.is_queued_for_deletion():
			return child
	return null


## The number of the question that came over the network, as its two bytes.
func _asked() -> PackedByteArray:
	var start := Time.get_ticks_msec()
	while _network.get_available_packet_count() == 0 and Time.get_ticks_msec() - start < WAIT_MSEC:
		await process_frame
	var bytes := _network.get_packet()
	_network.set_dest_address(LOCAL, _network.get_packet_port())
	return bytes.slice(0, 2)


func _tell(workshops: Array) -> void:
	_network.put_packet((await _asked()) + _answer(workshops).slice(2))


func _wait_for_question() -> CanvasLayer:
	var start := Time.get_ticks_msec()
	while _question() == null and Time.get_ticks_msec() - start < WAIT_MSEC:
		await process_frame
	_expect(_question() != null, "the player is asked")
	return _question()


## The question as the game would ask it, with `count` workshops. What is answered stands in _given.
func _ask(count: int, more := {}, larger := 1.0) -> CanvasLayer:
	_given.clear()
	var workshops: Array[Dictionary] = []
	for index in count:
		workshops.append(ATTIC.merged({"port": 443 + index}, true).merged(more, true))
	var question := Finder.Question.new(workshops)
	question.answered.connect(func(answer: int) -> void: _given.append(answer))
	_link.panel.add_child(question)
	if larger > 1.0:
		for part: Control in question._frame.find_children("*", "Label", true, false) + _answers(question):
			part.add_theme_font_size_override("font_size", roundi(part.get_theme_font_size("font_size") * larger))
	await _wait_for_places()
	return question


## If the finger has not done so.
func _close(question: Variant) -> void:
	if is_instance_valid(question):
		question._end(Finder.Question.NO)


## Lines break anew, and then the frame around them fits itself.
func _wait_for_places() -> void:
	for frame in 6:
		await process_frame


## Without the wait in which it hears nothing.
func _list_hears(question: CanvasLayer) -> void:
	question._hears_from = 0
	await process_frame
	await process_frame


func _scroll(question: CanvasLayer) -> Control:
	var part: Control = question._list
	while not part is ScrollContainer and part != question._frame:
		part = part.get_parent()
	return part


func _expect_in_window(question: CanvasLayer, which: String) -> void:
	var frame: Rect2 = question._frame.get_global_rect()
	_expect(root.get_visible_rect().encloses(frame), "%s: all of it is in the window: %s in %s" % [which, frame, root.get_visible_rect()])


## A finger comes down here and goes up there.
func _touch(question: CanvasLayer, down: Vector2, up: Vector2) -> void:
	await _list_hears(question)
	for is_down: bool in [true, false]:
		if not is_down and up != down:
			var drag := InputEventScreenDrag.new()
			drag.position = root.get_final_transform() * up
			drag.relative = root.get_final_transform().basis_xform(up - down)
			await _send(drag)
		var event := InputEventScreenTouch.new()
		event.position = root.get_final_transform() * (down if is_down else up)
		event.pressed = is_down
		await _send(event)


func _wait_until_it_hears(question: CanvasLayer) -> void:
	while Time.get_ticks_msec() < question._hears_from:
		await process_frame
	await process_frame
	await process_frame


## The first words, and what can be chosen.
func _words(question: CanvasLayer) -> Array:
	var title: Label = question._list.get_parent().get_child(0)
	return [title.text] + _answers(question).map(func(button: Button) -> String: return button.text)


## Its buttons, from the top.
func _answers(question: CanvasLayer) -> Array:
	return question._list.get_children().filter(func(child: Node) -> bool: return child is Button)


func _press(key: Key) -> void:
	for is_down: bool in [true, false]:
		await _key(key, is_down)


func _key(key: Key, is_down: bool, is_repeated := false) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = is_down
	event.echo = is_repeated
	await _send(event)


func _push(pad: int, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = pad
	event.axis = JOY_AXIS_LEFT_Y
	event.axis_value = value
	await _send(event)


func _press_button(button: JoyButton) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = is_down
		await _send(event)


func _click(at: Vector2) -> void:
	for is_down: bool in [true, false]:
		await _mouse(at, is_down)


func _mouse(at: Vector2, is_down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if is_down else 0
	event.position = root.get_final_transform() * at
	event.pressed = is_down
	await _send(event)


func _tap(at: Vector2) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = root.get_final_transform() * at
		event.pressed = is_down
		await _send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + message)
