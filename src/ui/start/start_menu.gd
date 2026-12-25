class_name StartMenu
extends Control
## The first thing the player sees: continue the saved game or begin a new one.
## Main also runs without this menu, so a test or tool can start it directly.

const MAIN := "res://src/main/main.tscn"
const TITLE: Texture2D = preload("res://assets/gen/title.png")
const CONTINUE := &"continue"
const NEW_GAME := &"new_game"
const SETTINGS := &"settings"
const PACKS := &"packs"
const CREDITS := &"credits"
const START_OVER := &"start_over"
const BACK := &"back"
const QUIT := &"quit"
const CORNER := Vector2(66, 57)
const WIDTH := 468
## Between the menu and the card of a pack.
const GAP := 24
## Said with a sound pack, because the service that makes its voices and sounds asks for it.
const FOR_ADULTS := "For players 18 and over"
const FOR_ADULTS_MARGIN := 24

## Where the game is saved. A test or tool has to set it before adding the menu
## to the tree; only the running game uses the player's save.
var store: SaveStore

var _save: SaveData
var _list: MenuList
var _message: Label
var _for_adults: Label
var _packs: PacksPage
var _credits := CreditsPage.new()
var _column: VBoxContainer


func _ready() -> void:
	if store == null and get_tree().current_scene == self:
		store = SaveStore.new()
	assert(store != null)
	Sound.stop_speaking()
	Settings.open(store.path)
	Packs.open(store.path)
	Sound.stay_in(&"")
	Sound.play_music(&"start")
	_build_interface()
	# So that the game begins with the prompts of the device used here.
	add_child(InputGuard.new())
	_save = store.load_save()
	_show_first_page()


func _show_first_page() -> void:
	var options: Dictionary[StringName, String] = {}
	if _save != null:
		options[CONTINUE] = "Continue"
	options[NEW_GAME] = "New Game"
	options[SETTINGS] = "Settings"
	options[MenuList.FULL_SCREEN] = ""
	if OS.has_feature("pc"):
		options[QUIT] = "Quit"
	_list.show_options(options)
	# There is no room for more than one of them.
	if not Packs.notice.is_empty() and store.notice.is_empty():
		_say(Packs.notice)
		return
	_say(store.notice if not store.notice.is_empty() or _save == null else describe(_save))


func _show_settings(focused := &"") -> void:
	_say("")
	_list.show_options({MenuList.SOUND: "", PACKS: "Packs", MenuList.SHAKING: "", CREDITS: "Credits", BACK: "Back"}, focused)


## The careful answer comes first, so that pressing on by habit changes nothing.
func _ask_to_start_over() -> void:
	_say("Begin again from the start? Your present game is kept beside it as a backup file.")
	_list.show_options({BACK: "No, Go Back", START_OVER: "Yes, New Game"})


func _say(message: String) -> void:
	_message.text = message
	_message.visible = not message.is_empty()


## Where the saved party is and how far it has come.
static func describe(save: SaveData) -> String:
	var place := "Fernwood"
	if ExplorationWorld.is_at_farms(save.player_position):
		place = "The Farms"
	elif save.player_position.x < ExplorationWorld.SETTLEMENT_RIGHT:
		place = "Brassleaf"
	elif save.player_position.x >= ExplorationWorld.HOLLOW_X:
		place = "The Hollow"
	var levels := save.party.map(func(creature: CreatureInstance) -> int: return creature.level)
	var lowest: int = levels.min()
	var highest: int = levels.max()
	var who := save.party[0].nickname if levels.size() == 1 else "Party of %d" % levels.size()
	var level := "level %d" % lowest if lowest == highest else "level %d to %d" % [lowest, highest]
	return "%s\n%s, %s" % [place, who, level]


func _on_picked(id: StringName) -> void:
	if _packs.pick(id):
		return
	match id:
		CONTINUE:
			_play()
		NEW_GAME:
			if _save != null:
				_ask_to_start_over()
			else:
				_play()
		START_OVER:
			if store.keep_backup():
				_play()
			else:
				_show_first_page()
				_say(store.notice)
		SETTINGS:
			_show_settings()
		PACKS:
			Packs.notice = ""
			_packs.open()
		CREDITS:
			_column.hide()
			_credits.open()
		BACK:
			_go_back()
		QUIT:
			Sound.fall_silent()
			get_tree().quit()


func _on_cancelled() -> void:
	if _credits.is_open():
		_credits.close()
	elif _packs.is_open():
		_packs.go_back()
	elif _list.has_option(BACK):
		_go_back()


func _go_back() -> void:
	var from := SETTINGS if _list.has_option(PACKS) else &""
	_show_first_page()
	_list.focus(from)


## The fourth volume needs the room at the lower edge.
func _on_sound_shown(is_shown: bool) -> void:
	_for_adults.visible = Sound.has_pack() and not is_shown


## Main reads the save itself; without one it begins a new game.
func _play() -> void:
	var main: Main = load(MAIN).instantiate()
	main.save_store = store
	get_tree().change_scene_to_node(main)


func _build_interface() -> void:
	var column := VBoxContainer.new()
	_column = column
	# Upright, it stands in the middle.
	Upright.follow(self, func(upright: bool) -> void:
		column.position = CORNER
		if upright:
			column.position.x = roundf((size.x - WIDTH) / 2)
	)
	column.custom_minimum_size.x = WIDTH
	column.add_theme_constant_override("separation", 24)
	add_child(column)
	column.add_child(InventoryScreen.make_picture(TITLE))
	var plate := PanelContainer.new()
	plate.theme_type_variation = &"MenuFrame"
	column.add_child(plate)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 18)
	plate.add_child(inside)
	_message = InventoryScreen.make_label(&"LargeLabel")
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inside.add_child(_message)
	_list = MenuList.new()
	_list.picked.connect(_on_picked)
	_list.cancelled.connect(_on_cancelled)
	_list.sound_shown.connect(_on_sound_shown)
	inside.add_child(_list)
	_packs = PacksPage.new(_list)
	_packs.said.connect(_say)
	_packs.closed.connect(_show_settings.bind(PACKS))
	add_child(_packs)
	# Beside the menu, where only the picture of the evening is, or below it.
	var place_card := func() -> void:
		if _packs.get_parent() == self:
			_packs.position = column.position + plate.position + Vector2(WIDTH + GAP, 0)
	plate.item_rect_changed.connect(place_card)
	Upright.follow(self, func(upright: bool) -> void:
		_packs.reparent(column if upright else self, false)
		place_card.call()
	)
	_credits.closed.connect(func() -> void:
		column.show()
		_show_settings(CREDITS)
	)
	add_child(_credits)
	_for_adults = Label.new()
	_for_adults.name = "ForAdults"
	_for_adults.theme_type_variation = &"NoticeLabel"
	_for_adults.text = FOR_ADULTS
	_for_adults.visible = Sound.has_pack()
	add_child(_for_adults)
	_for_adults.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, FOR_ADULTS_MARGIN)
	_for_adults.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_for_adults.grow_vertical = Control.GROW_DIRECTION_BEGIN
