class_name PauseMenu
extends Control
## The pause menu, on Escape or Start. It opens only while the player may walk,
## so never over a battle, a talk or another screen. When the window loses the focus
## it opens by itself, so that nobody comes back into the middle of a walk.

const START_MENU := "res://src/ui/start/start_menu.tscn"
const RESUME := &"resume"
const LEAVE := &"leave"
const LEAVE_UNSAVED := &"leave_unsaved"
const REPORT := &"report"
const SHADE := Color(0.04, 0.09, 0.08, 0.7)
const WIDTH := 520
## The keys stand below the menu, where the world has them, too. Upright they need rows.
const KEYS_MARGIN := 16
const KEYS_IN_A_ROW := 3
const COLUMN_GAP := 6
const ROW_GAP := 5

var session: GameSession
var world: ExplorationWorld

var _list: MenuList
var _hint: Label
var _keys: PromptLabel


func setup(game_session: GameSession, exploration_world: ExplorationWorld) -> void:
	session = game_session
	world = exploration_world


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_interface()
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if not visible and event.is_action_pressed("pause") and world.player.input_enabled:
		get_viewport().set_input_as_handled()
		open()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if is_node_ready() and world.player.input_enabled:
			open()


func open() -> void:
	world.set_player_input_enabled(false)
	_hint.text = StoryGuide.line(session.party, session.world_state, world.player.position, _can_battle)
	show()
	_show_options(LEAVE, "Save and Go to the Start Menu")


func _can_battle(spawn: SpawnDefinition) -> bool:
	for creature in world._creatures:
		if creature.spawn.id == spawn.id:
			return creature.can_battle()
	return false


func _show_options(leave: StringName, leave_text: String) -> void:
	var options: Dictionary[StringName, String] = {
		RESUME: "Resume", MenuList.SOUND: "", MenuList.FULL_SCREEN: "", MenuList.SHAKING: "",
		REPORT: "Something Is Wrong",
	}
	# A game that a tool or test started without a save file has nowhere to go.
	if session.store != null:
		options[leave] = leave_text
	_list.show_options(options)


func _on_picked(id: StringName) -> void:
	match id:
		RESUME:
			_resume()
		REPORT:
			BugReporter.open_report()
		LEAVE:
			if session.save():
				_leave()
			else:
				_hint.text = session.store.notice
				_show_options(LEAVE_UNSAVED, "Leave Without Saving")
		LEAVE_UNSAVED:
			_leave()


func _resume() -> void:
	hide()
	world.set_player_input_enabled(true)


func _leave() -> void:
	var menu: StartMenu = load(START_MENU).instantiate()
	menu.store = session.store
	get_tree().change_scene_to_node(menu)


func _build_interface() -> void:
	var shade := ColorRect.new()
	shade.color = SHADE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = WIDTH
	panel.theme_type_variation = &"MenuFrame"
	center.add_child(panel)
	var column := VBoxContainer.new()
	# Close enough that six rows and the hint stay above the keys in a wide window.
	column.add_theme_constant_override("separation", COLUMN_GAP)
	panel.add_child(column)
	var title := InventoryScreen.make_label(&"TitleBrassLabel")
	title.text = "Paused"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_hint = InventoryScreen.make_label(&"LargeLabel")
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_hint)
	_list = MenuList.new()
	_list.picked.connect(_on_picked)
	_list.cancelled.connect(_resume)
	column.add_child(_list)
	_list.add_theme_constant_override("separation", ROW_GAP)
	_keys = PromptLabel.new()
	_keys.name = "Keys"
	_keys.theme_type_variation = &"NoticeLabel"
	_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_keys)
	# The sound settings are higher and need that place.
	_list.sound_shown.connect(func(is_shown: bool) -> void: _keys.visible = not is_shown)
	Upright.follow(self, _show_keys)


func _show_keys(upright: bool) -> void:
	var in_a_row := KEYS_IN_A_ROW if upright else KeyLine.KEYS.size()
	_keys.show_prompt(KeyLine.template(0, false, in_a_row), "", KeyLine.template(0, true, in_a_row))
	_keys.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, KEYS_MARGIN)
	_keys.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_keys.grow_vertical = Control.GROW_DIRECTION_BEGIN
