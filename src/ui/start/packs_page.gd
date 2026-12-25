class_name PacksPage
extends PanelContainer
## The packs of the player in the start menu, see Packs: turn them on and off, put them in order,
## add and remove them. The buttons are those of the menu's list, so keys, gamepad, mouse and
## touch all do everything. This itself is the card beside them, which shows the pack that is chosen.
##
## It is only in the start menu, where no world is there that a change could tear apart.

## What the menu has to say above the buttons.
signal said(message: String)
signal closed

const ADD := &"add_pack"
const MORE := &"more_packs"
const TURN := &"turn_pack"
const EARLIER := &"pack_earlier"
const LATER := &"pack_later"
const REMOVE := &"remove_pack"
const REMOVE_NOW := &"remove_pack_now"
const KEEP := &"keep_pack"
const BACK := &"packs_back"
## The ID of the button for a pack is this and its place.
const PACK := "pack_%d"
## So many have room above the last two buttons, and one less when there are more.
const ROWS := 4
const WIDTH := 360
const PICTURE_SIZE := 128.0
## So wide are its lines.
const WORDS_WIDTH := 300
const NO_PACKS := "A pack changes how the game looks, sounds or plays. There is none yet."
const REMOVES := "Remove %s? Its file is deleted."
const CANNOT := "It cannot be used. %s"
const LOSES := "%s comes later and wins where both change the same thing."
const WINS := "Where %s changes the same thing, this one wins."
const PICKER := """
((told, most) => {
	const pick = window.nokomonPick = document.createElement('input');
	pick.type = 'file';
	pick.onchange = () => {
		const file = pick.files[0];
		if (!file) return;
		if (file.size > most) told(null);
		else file.arrayBuffer().then((bytes) => told(bytes));
	};
	pick.click();
})
"""

var _list: MenuList
## The pack whose page is shown, or null for the list of all.
var _pack: PackFile
var _first := 0
var _picture := TextureRect.new()
var _name := InventoryScreen.make_label(&"LargeLabel")
var _about := InventoryScreen.make_label(&"Label")
## Kept, or the browser could not call it.
var _on_picked_file: JavaScriptObject


func _init(list: MenuList) -> void:
	_list = list
	theme_type_variation = &"MenuFrame"
	custom_minimum_size.x = WIDTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(_picture)
	for label: Label in [_name, _about]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = WORDS_WIDTH
		column.add_child(label)
	hide()


func _ready() -> void:
	get_window().files_dropped.connect(_on_files_dropped)


## Back from the folder, where the player may have put a file.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_open() and _pack == null and not OS.has_feature("web"):
		Packs.look_again()
		_show_all(_list.selected_option())


func is_open() -> bool:
	return _list.has_option(BACK) or _list.has_option(KEEP)


func open() -> void:
	Packs.look_again()
	_first = 0
	_show_all()


## A button of the list. False if it is none of this page.
func pick(id: StringName) -> bool:
	if not is_open():
		return false
	match id:
		ADD:
			_add()
		MORE:
			_first = _first + ROWS - 1 if _first + ROWS - 1 < Packs.all().size() else 0
			_show_all(MORE)
		TURN:
			Packs.turn(_pack, not Packs.is_on(_pack))
			_show_pack(TURN)
		EARLIER, LATER:
			Packs.move(_pack, -1 if id == EARLIER else 1)
			_show_pack(id)
		REMOVE:
			said.emit(REMOVES % _pack.name)
			_list.show_options({KEEP: "No, Keep It", REMOVE_NOW: "Yes, Remove"})
		REMOVE_NOW:
			Packs.remove(_pack)
			_first = 0
			_show_all()
		KEEP:
			_show_pack(REMOVE)
		BACK:
			go_back()
		_:
			_pack = Packs.all()[int(String(id).get_slice("_", 1))]
			_show_pack()
	return true


func go_back() -> void:
	if _list.has_option(KEEP):
		_show_pack(REMOVE)
	elif _pack != null:
		_show_all(StringName(PACK % Packs.all().find(_pack)))
	else:
		closed.emit()


func _show_all(focused := &"", message := "") -> void:
	_pack = null
	hide()
	var all := Packs.all()
	var has_more := all.size() > ROWS
	var options: Dictionary[StringName, String] = {}
	for place in range(_first, mini(_first + (ROWS - 1 if has_more else ROWS), all.size())):
		var pack := all[place]
		var state := "Broken" if not pack.problem.is_empty() else "On" if Packs.is_on(pack) else "Off"
		options[StringName(PACK % place)] = "%d  %s   %s" % [place + 1, _short(pack.name), state]
	if has_more:
		options[MORE] = "More Packs"
	options[ADD] = "Add a Pack" if OS.has_feature("web") else "Open the Folder for Packs"
	options[BACK] = "Back"
	_list.show_options(options, focused)
	said.emit(NO_PACKS if all.is_empty() and message.is_empty() else message)
	_redraw()


func _show_pack(focused := &"") -> void:
	var options: Dictionary[StringName, String] = {}
	if _pack.problem.is_empty():
		options[TURN] = "This Pack   %s" % ("On" if Packs.is_on(_pack) else "Off")
	if Packs.all().size() > 1:
		options[EARLIER] = "Earlier"
		options[LATER] = "Later"
	if Packs.can_remove(_pack):
		options[REMOVE] = "Remove"
	options[BACK] = "Back"
	_list.show_options(options, focused)
	said.emit(_state_of(_pack))
	_picture.texture = _pack.picture
	_picture.visible = _pack.picture != null
	if _pack.picture != null:
		# Whole pixels, as everywhere in the game.
		var side := maxf(_pack.picture.get_width(), _pack.picture.get_height())
		var scaled := _pack.picture.get_size() * (maxf(floorf(PICTURE_SIZE / side), 1.0) if side <= PICTURE_SIZE else PICTURE_SIZE / side)
		_picture.custom_minimum_size.y = scaled.y
	_name.text = _pack.name
	var lines: PackedStringArray = [_pack.about, "" if _pack.by.is_empty() else "By " + _pack.by, "" if _pack.made_for.is_empty() else "For version " + _pack.made_for]
	_about.text = "\n".join(Array(lines).filter(func(line: String) -> bool: return not line.is_empty()))
	_about.visible = not _about.text.is_empty()
	show()
	reset_size()
	_redraw()


## In what way it meets the others, in at most three rows.
static func _state_of(pack: PackFile) -> String:
	if not pack.problem.is_empty():
		return CANNOT % pack.problem
	for after: bool in [true, false]:
		var others := Packs.others(pack, after)
		if not others.is_empty():
			return (LOSES if after else WINS) % _short(others[-1].name)
	return "Number %d of %d." % [Packs.all().find(pack) + 1, Packs.all().size()] if Packs.all().size() > 1 else ""


## As much of a name as a button has room for.
static func _short(name: String) -> String:
	return name if name.length() <= 16 else name.left(14).strip_edges() + ".."


func _add() -> void:
	if OS.has_feature("web"):
		_on_picked_file = JavaScriptBridge.create_callback(_on_file_picked)
		JavaScriptBridge.eval("window.nokomonPickFile = " + PICKER, true)
		JavaScriptBridge.get_interface("window").nokomonPickFile(_on_picked_file, PackFile.MOST_BYTES)
	else:
		OS.shell_open(Packs.folder())


func _on_file_picked(told: Array) -> void:
	var bytes := PackedByteArray()
	if told[0] == null:
		_show_all(ADD, PackFile.TOO_LARGE)
		return
	bytes = JavaScriptBridge.js_buffer_to_packed_byte_array(told[0])
	show_added(Packs.add(bytes))


func _on_files_dropped(files: PackedStringArray) -> void:
	for file in files:
		show_added(Packs.add_file(file))


## Its page, or why it was refused.
func show_added(pack: PackFile) -> void:
	if pack.problem.is_empty():
		_pack = pack
		_show_pack()
	else:
		_show_all(ADD, pack.problem)


## The game draws only what has changed, and does not know that a picture has.
func _redraw() -> void:
	for node in get_tree().root.find_children("*", "CanvasItem", true, false):
		if node.is_visible_in_tree():
			node.queue_redraw()
