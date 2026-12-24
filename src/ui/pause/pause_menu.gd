class_name PauseMenu
extends Control
## The pause menu, on Escape or Start. It opens only while the player may walk,
## so never over a battle, a talk or another screen.

const START_MENU := "res://src/ui/start/start_menu.tscn"
const RESUME := &"resume"
const LEAVE := &"leave"
const LEAVE_UNSAVED := &"leave_unsaved"
const SHADE := Color(0.04, 0.09, 0.08, 0.7)
const WIDTH := 520
const KEYS_IN_A_ROW := 2

var session: GameSession
var world: ExplorationWorld

var _list: MenuList
var _hint: Label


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


func open() -> void:
	world.set_player_input_enabled(false)
	_hint.text = StoryGuide.line(session.party, session.world_state)
	show()
	_show_options(LEAVE, "Save and Go to the Start Menu")


func _show_options(leave: StringName, leave_text: String) -> void:
	var options: Dictionary[StringName, String] = {
		RESUME: "Resume", MenuList.SOUND: "", MenuList.FULL_SCREEN: "", MenuList.SHAKING: "",
	}
	# A game that a tool or test started without a save file has nowhere to go.
	if session.store != null:
		options[leave] = leave_text
	_list.show_options(options)


func _on_picked(id: StringName) -> void:
	match id:
		RESUME:
			_resume()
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
	column.add_theme_constant_override("separation", 18)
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
	var keys := PromptLabel.new()
	keys.name = "Keys"
	keys.theme_type_variation = &"BrassLabel"
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.show_prompt(KeyLine.template(0, false, KEYS_IN_A_ROW), "", KeyLine.template(0, true, KEYS_IN_A_ROW))
	column.add_child(keys)
