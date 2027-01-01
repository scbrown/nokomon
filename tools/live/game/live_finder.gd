extends Node
## Finds the workshop in the house, for an installed game that was told its name and no address, see
## docs/book/src/making/live.md. It asks the local network once, by multicast DNS, listens for
## three seconds at most, and asks the player. Only after a yes does the link get an address.
## When nobody answers, nothing is shown.
##
## Anybody in the network can answer, so nothing in an answer is trusted: read() takes only what
## is short, plain, in the house and for the one name that add_to_build.py has given to this game.
## The connection is always encrypted, with a certificate for that name, so a stranger who announces
## it gets nothing. A workshop can change code, so "No" is what is chosen at first.
##
## The player can also say no for good. Switch keeps that, and has the way back.

## "No, do not ask again".
signal refused

const SERVICE := "_nokomon-live._tcp.local"
## The version of the announcement.
const VERSION := "1"
const LISTEN_MSEC := 3000
## After the first answer, for a second workshop.
const MORE_MSEC := 1000
const HTTPS := 443
## An answer is a few hundred bytes. Whatever is larger or more than this is not read.
const MOST_BYTES := 1500
const MOST_RECORDS := 32
const MOST_PACKETS := 32
const MOST_WORKSHOPS := 4
const MOST_NETWORKS := 8
const LONGEST_NAME := 24
const LONGEST_HOST := 40

enum Kind { A = 1, PTR = 12, TXT = 16, SRV = 33 }

## Where the question goes, and from which addresses of this computer; empty means every private
## one. Tests stay on their own computer with these.
static var group := "224.0.0.251"
static var port := 5353
static var asks_from: PackedStringArray = []

var link: Node
## The only name that is offered, in small letters.
var host := ""
## Name -> addresses. Tests put another function here.
var resolve := _resolve
## So long after the yes the player hears that nobody is there.
var patience := 10.0
var found: Array[Dictionary] = []

var _id := randi() & 0xFFFF
var _sockets: Array[PacketPeerUDP] = []
var _until := 0
var _packets := 0
var _is_asking := false


## A packet, read from the front. Once something is wrong with it, it stays broken.
class Packet:
	var bytes: PackedByteArray
	var at := 0
	var is_broken := false

	func _init(content: PackedByteArray) -> void:
		bytes = content

	func number(size: int) -> int:
		if is_broken or at + size > bytes.size():
			is_broken = true
			return 0
		var value := 0
		for index in size:
			value = value << 8 | bytes[at + index]
		at += size
		return value

	## A name can go on at an earlier place in the packet. Each such step has to lead further back
	## than the one before, so it comes to an end.
	func name() -> String:
		var labels: PackedStringArray = []
		var place := at
		var earliest := at
		var length := 0
		var is_elsewhere := false
		while not is_broken and place < bytes.size():
			var size := bytes[place]
			if size == 0:
				if not is_elsewhere:
					at = place + 1
				return ".".join(labels)
			if size >= 0xC0 and place + 1 < bytes.size():
				if not is_elsewhere:
					at = place + 2
				is_elsewhere = true
				place = (size & 0x3F) << 8 | bytes[place + 1]
				if place >= earliest:
					break
				earliest = place
				continue
			length += size + 1
			if size >= 0x40 or length > 255 or place + 1 + size > bytes.size():
				break
			labels.append(plain(bytes.slice(place + 1, place + 1 + size)).replace(".", "?"))
			place += size + 1
		is_broken = true
		return ""

	## Letters that are not plain ones become a question mark, which no check lets pass.
	static func plain(letters: PackedByteArray) -> String:
		var text := ""
		for letter in letters:
			text += char(letter) if letter >= 0x20 and letter < 0x7F else "?"
		return text


## "Workshop found. Connect?", above everything else. Keys, gamepad, mouse and touch work as in
## the menus of the game, and the game hears nothing meanwhile.
class Question extends CanvasLayer:
	## Which of them, or NO, or NEVER.
	signal answered(index: int)

	const NO := -1
	const NEVER := -2
	const WIDTH := 700.0
	const EDGE := 12.0
	## Between two answers, and above the first yes as a part of their height. A finger that
	## misses a no comes down in there.
	const ROW_GAP := 5
	const GAP_ABOVE_YES := 0.5
	## Whoever was pressing keys in the start menu has not read the question yet.
	const DEAF_MSEC := 700
	## A stick is let go when it is nearer to its middle than this. It is less than what moves the
	## choice, because a held stick trembles.
	const STICK_AT_REST := MenuList.STICK_THRESHOLD / 2.0
	## As many as the engine knows.
	const MOST_PADS := 16

	var _found: Array[Dictionary]
	var _list := MenuList.new()
	var _frame := PanelContainer.new()
	var _room := ScrollContainer.new()
	var _column := VBoxContainer.new()
	var _gap := Control.new()
	var _hears_from := 0
	## Whether everything that was held when the question began to hear has been let go since.
	var _is_let_go := false
	var _focus_before: Control
	@onready var _panel := get_parent()

	func _init(workshops: Array[Dictionary]) -> void:
		_found = workshops

	func _ready() -> void:
		layer = _panel.LAYER + 1
		_focus_before = get_viewport().gui_get_focus_owner()
		_panel._deafen()
		# The chat would take the clicks on whatever lies above it. Nor does it hear of a finger that
		# lets go of it now.
		_panel.set_process_input(false)
		_panel._dragging = _panel.NO_FINGER
		_build()
		# It gets its events from here, see _input().
		_list.set_process_input(false)
		_hears_from = Time.get_ticks_msec() + DEAF_MSEC

	func _process(_delta: float) -> void:
		_panel._let_go_of_keys()
		_fit()
		if _hears() and not _is_let_go and not _is_something_held():
			_is_let_go = true
			# The list may have missed that the stick went back.
			_list._stick = 0

	func _hears() -> bool:
		return Time.get_ticks_msec() >= _hears_from

	## Actions are let go in each frame, so what counts here is the keys, the buttons and the sticks themselves.
	static func _is_something_held() -> bool:
		return Input.is_anything_pressed() or range(MOST_PADS).any(func(pad: int) -> bool:
			return absf(Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)) > STICK_AT_REST
		)

	## Whoever walks while the question comes still holds a key or the stick. Until all of that is let
	## go, no key repeats itself here and no stick counts, so the choice stays at "No". A new press counts.
	func _input(event: InputEvent) -> void:
		var is_from_before := not _is_let_go and (event.is_echo() or event is InputEventJoypadMotion)
		# Whoever has pulled the list may let go of it anywhere.
		var is_outside: bool = "position" in event and event.is_pressed() and not _frame.get_global_rect().has_point(event.position)
		if is_outside or is_from_before or not _hears():
			get_viewport().set_input_as_handled()
		else:
			# It keeps those of keys and gamepads.
			_list._input(event)

	## Every answer is high enough for a finger, and the frame stays in the window: what has no room
	## in it is scrolled to.
	func _fit() -> void:
		var window := get_viewport().get_visible_rect().size
		_frame.custom_minimum_size.x = minf(WIDTH, window.x - 2 * EDGE)
		var height := _answer_height()
		for button: Button in _list._buttons.values():
			button.custom_minimum_size.y = height
		_gap.custom_minimum_size.y = height * GAP_ABOVE_YES
		var most := window.y - 2 * EDGE - _frame.get_theme_stylebox(&"panel").get_minimum_size().y
		_room.custom_minimum_size.y = minf(_column.get_combined_minimum_size().y, most)

	## FingerSize asks for this only once somebody has touched the game. This question can be the
	## first thing that they touch, so here it counts from the beginning.
	func _answer_height() -> float:
		var pixels := FingerSize.POINTS * maxf(1.0, DisplayServer.screen_get_scale())
		return maxf(FingerSize.least(_list, MenuList.ROW_HEIGHT), ceilf(pixels / PixelView.drawn_scale(get_viewport()).y))

	func _build() -> void:
		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, 0.5)
		var center := CenterContainer.new()
		for whole: Control in [shade, center]:
			whole.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			add_child(whole)
		_frame.theme_type_variation = &"MenuFrame"
		center.add_child(_frame)
		_room.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		_room.follow_focus = true
		_frame.add_child(_room)
		_column.add_theme_constant_override("separation", int(EDGE))
		_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_room.add_child(_column)
		var is_one := _found.size() == 1
		for line: Array in [
			[&"LargeBrassLabel", "Workshop found. Connect?" if is_one else "%d workshops found. Connect to one?" % _found.size()],
			[&"LargeLabel", "A workshop can change this game while you play. Connect only to one that you know."],
		]:
			var label := Label.new()
			label.theme_type_variation = line[0]
			label.text = line[1]
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_column.add_child(label)
		_column.add_child(_list)
		_list.add_theme_constant_override("separation", ROW_GAP)
		# The first one is also what MenuList takes when something else has the focus.
		var options: Dictionary[StringName, String] = {&"no": "No", &"never": "No, do not ask again"}
		for index in _found.size():
			options[StringName(str(index))] = "%s%s\n%s" % ["Yes, " if is_one else "", _found[index].name, _found[index].host]
		_list.show_options(options)
		for button: Button in _list._buttons.values():
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			# So that a finger on it can pull the list.
			button.mouse_filter = Control.MOUSE_FILTER_PASS
		_gap.mouse_filter = Control.MOUSE_FILTER_PASS
		_list.add_child(_gap)
		_list.move_child(_gap, _list._buttons[&"never"].get_index() + 1)
		_list.picked.connect(func(id: StringName) -> void:
			_end({&"no": NO, &"never": NEVER}.get(id, String(id).to_int()))
		)
		_list.cancelled.connect(_end.bind(NO))

	func _end(index: int) -> void:
		if is_queued_for_deletion():
			return
		queue_free()
		_panel.set_process_input(true)
		_panel._let_hear()
		if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
			_focus_before.grab_focus()
		answered.emit(index)


## Whether this game looks for its workshop at all. That is kept for this device and for this one
## name, and stands as one line in the settings of the start menu. Only a game that was told a name
## has it, and the game itself knows nothing of the line.
class Switch extends Node:
	const LINE := &"look_for_workshop"
	## The names that nobody is to be asked about.
	const KEPT := "do_not_look_for"

	var _link: Node
	var _host: String
	var _is_on: bool
	var _finder: Node

	func _init(link: Node, host: String) -> void:
		_link = link
		_host = host
		_is_on = not host in _refused()

	func _ready() -> void:
		if _is_on:
			_look()

	## The menu makes its lines anew for each page, so this one is added again each time.
	func _process(_delta: float) -> void:
		var menu := get_tree().current_scene as StartMenu
		if menu == null or not menu.is_node_ready():
			return
		var list: MenuList = menu._list
		if list.has_option(StartMenu.CREDITS) and not list.has_option(LINE):
			_add_line(list)

	func _add_line(list: MenuList) -> void:
		var options: Dictionary[StringName, String] = {}
		for id: StringName in list._buttons:
			if id == StartMenu.BACK:
				options[LINE] = _words()
			options[id] = list.option_text(id)
		list.show_options(options, list.selected_option())
		if not list.picked.is_connected(_on_picked):
			list.picked.connect(_on_picked.bind(list))

	func _words() -> String:
		return "Find the Workshop: %s" % ("On" if _is_on else "Off")

	func _on_picked(id: StringName, list: MenuList) -> void:
		if id == LINE:
			_turn(not _is_on)
			list._buttons[LINE].text = _words()

	func _turn(on: bool) -> void:
		_is_on = on
		var names := _refused()
		names.erase(_host)
		if not on:
			names.append(_host)
		_link.keep(KEPT, names)
		if is_instance_valid(_finder):
			_finder.queue_free()
		if on:
			_look()

	func _look() -> void:
		if not _link.address.is_empty():
			return
		_finder = load(_link.here("live_finder.gd")).new()
		_finder.link = _link
		_finder.host = _host
		_finder.refused.connect(_on_refused)
		add_child(_finder)

	func _on_refused() -> void:
		_turn(false)
		_link.panel._tell_here("The game does not ask again. In the start menu, under Settings, you can change that.")

	func _refused() -> Array:
		var names: Variant = _link.kept(KEPT, [])
		return names if names is Array else []


func _ready() -> void:
	var question := _question(_id)
	for own in _own_addresses():
		var socket := PacketPeerUDP.new()
		if socket.bind(0, own) == OK and socket.set_dest_address(group, port) == OK and socket.put_packet(question) == OK:
			_sockets.append(socket)
	_until = Time.get_ticks_msec() + LISTEN_MSEC


func _process(_delta: float) -> void:
	if not _sockets.is_empty():
		_listen()
	elif found.is_empty():
		queue_free()
	elif not _is_asking and _may_ask():
		_is_asking = true
		var question := Question.new(found)
		question.answered.connect(_on_answered)
		link.panel.add_child(question)


## One question from each network that this computer is in. A question from another port than 5353
## is answered directly, so nobody has to join the group.
func _own_addresses() -> PackedStringArray:
	if not asks_from.is_empty():
		return asks_from
	var own: PackedStringArray = []
	for address in IP.get_local_addresses():
		if is_private(address) and not ":" in address and not address in own and own.size() < MOST_NETWORKS:
			own.append(address)
	return own


static func _question(id: int) -> PackedByteArray:
	var bytes := PackedByteArray([id >> 8, id & 0xFF, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0])
	for label in SERVICE.split("."):
		bytes.append(label.length())
		bytes.append_array(label.to_ascii_buffer())
	bytes.append_array([0, 0, Kind.PTR, 0, 1])
	return bytes


## What has come is read before the clock counts: the first frames of a game can take seconds.
func _listen() -> void:
	for socket in _sockets:
		while socket.get_available_packet_count() > 0 and _packets < MOST_PACKETS:
			_packets += 1
			var bytes := socket.get_packet()
			var sender := socket.get_packet_ip()
			if is_private(sender) or sender.begins_with("127."):
				_add(read(bytes, _id, host))
	if Time.get_ticks_msec() >= _until or _packets >= MOST_PACKETS:
		_sockets.clear()


## The same workshop can answer in several networks.
func _add(workshops: Array[Dictionary]) -> void:
	for workshop in workshops:
		if found.size() < MOST_WORKSHOPS and not address_of(workshop) in found.map(address_of):
			found.append(workshop)
			if found.size() == 1:
				_until = mini(_until, Time.get_ticks_msec() + MORE_MSEC)


## The workshops called `expected` in an answer to the question `id`: {name, host, port}. An answer
## with a mistake in it has none.
static func read(bytes: PackedByteArray, id: int, expected: String) -> Array[Dictionary]:
	var nothing: Array[Dictionary] = []
	if bytes.size() > MOST_BYTES:
		return nothing
	var packet := Packet.new(bytes)
	var is_mine := packet.number(2) == id
	# An answer, to an ordinary question, whole, and without an error.
	var is_answer := packet.number(2) & 0xFA0F == 0x8000
	var questions := packet.number(2)
	var records := packet.number(2) + packet.number(2) + packet.number(2)
	if not is_mine or not is_answer or questions > 1 or records > MOST_RECORDS:
		return nothing
	for index in questions:
		packet.name()
		packet.number(4)
	var names: PackedStringArray = []
	# All by the name they belong to, in small letters.
	var places := {}
	var texts := {}
	var addresses := {}
	for index in records:
		var owner := packet.name().to_lower()
		var kind := packet.number(2)
		var is_internet := packet.number(2) & 0x7FFF == 1
		packet.number(4)
		var size := packet.number(2)
		var end := packet.at + size
		if packet.is_broken or end > bytes.size():
			return nothing
		if is_internet:
			match kind:
				Kind.PTR:
					var name := packet.name()
					if owner == SERVICE:
						names.append(name)
				Kind.SRV:
					packet.number(4)
					var at_port := packet.number(2)
					places[owner] = {"port": at_port, "computer": packet.name().to_lower()}
				Kind.TXT:
					texts[owner] = _entries(bytes.slice(packet.at, end))
				Kind.A:
					addresses.get_or_add(owner, []).append("%d.%d.%d.%d" % [packet.number(1), packet.number(1), packet.number(1), packet.number(1)])
		if packet.is_broken or packet.at > end:
			return nothing
		packet.at = end
	for name in names:
		var place: Dictionary = places.get(name.to_lower(), {})
		var told: Dictionary = texts.get(name.to_lower(), {})
		var at: Array = addresses.get(place.get("computer", ""), [])
		var short := name.left(-SERVICE.length() - 1)
		var announced := String(told.get("host", "")).to_lower()
		if name.to_lower().ends_with("." + SERVICE) and told.get("v") == VERSION and _is_name(short) and _is_host(announced) and announced == expected \
				and place.get("port", 0) > 0 and not at.is_empty() and at.all(is_private):
			nothing.append({"name": short, "host": expected, "port": place.port})
	return nothing


## key=value, each with its length before it. The first of a key counts.
static func _entries(bytes: PackedByteArray) -> Dictionary:
	var entries := {}
	var at := 0
	while at < bytes.size():
		var entry := Packet.plain(bytes.slice(at + 1, at + 1 + bytes[at]))
		var key := entry.get_slice("=", 0).to_lower()
		if "=" in entry and not entries.has(key):
			entries[key] = entry.substr(key.length() + 1)
		at += 1 + bytes[at]
	return entries


static func _is_name(text: String) -> bool:
	return text.length() <= LONGEST_NAME and RegEx.create_from_string("^[A-Za-z0-9]+([ '-][A-Za-z0-9]+)*$").search(text) != null


## A name with a dot in it, as in a certificate, and never an address.
static func _is_host(text: String) -> bool:
	return text.length() <= LONGEST_HOST and RegEx.create_from_string("^([a-z0-9]+(-+[a-z0-9]+)*\\.)+[a-z][a-z0-9]+$").search(text) != null


## Whether an address belongs to a network at home: nothing else reaches it from outside.
static func is_private(address: String) -> bool:
	if not address.is_valid_ip_address():
		return false
	if ":" in address:
		return address.get_slice(":", 0).hex_to_int() & 0xFE00 == 0xFC00
	var parts := address.split_floats(".")
	return parts[0] == 10 or parts[0] == 172 and parts[1] >= 16 and parts[1] < 32 or parts[0] == 192 and parts[1] == 168


static func address_of(workshop: Dictionary) -> String:
	return "wss://%s%s/live" % [workshop.host, "" if workshop.port == HTTPS else ":%d" % workshop.port]


## Not before there is a game to see, and not while somebody writes or speaks.
func _may_ask() -> bool:
	var scene := get_tree().current_scene
	return scene != null and scene.is_node_ready() and link.panel.is_node_ready() \
		and not link.panel.is_busy() and not link.panel._somebody_types() and not BugReporter.is_open()


func _on_answered(index: int) -> void:
	if index == Question.NEVER:
		refused.emit()
	elif index != Question.NO:
		await _connect_to(found[index])
	queue_free()


## The name is looked up only now. The engine keeps what it has found, so the link goes to the very
## addresses that are checked here.
func _connect_to(workshop: Dictionary) -> void:
	var addresses: PackedStringArray = await resolve.call(workshop.host)
	if addresses.is_empty() or not Array(addresses).all(is_private):
		link.panel._tell_here("There is no workshop of this name in the house.")
		return
	link.address = address_of(workshop)
	await get_tree().create_timer(patience, true, false, true).timeout
	# If it wants a code, or the game begins anew, the link has stopped and the player has heard why.
	if link.is_trying() and not link.is_linked:
		link.panel._tell_here("The workshop does not answer. The game goes on trying.")


func _resolve(host: String) -> PackedStringArray:
	var addresses: PackedStringArray = []
	var id := IP.resolve_hostname_queue_item(host)
	if id == IP.RESOLVER_INVALID_ID:
		return addresses
	while IP.get_resolve_item_status(id) == IP.RESOLVER_STATUS_WAITING:
		await get_tree().process_frame
	if IP.get_resolve_item_status(id) == IP.RESOLVER_STATUS_DONE:
		addresses = PackedStringArray(IP.get_resolve_item_addresses(id))
	IP.erase_resolve_item(id)
	return addresses
