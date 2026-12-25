class_name ProgressScreen
extends Control
## What a battle brought: EXP, levels, new moves and evolutions.
##
##     await progress.after_battle(fighters, opponents, kind)
##
## The EXP is given and saved before anything is shown, and every choice is
## saved as it is made, so closing the game here loses nothing. The first option
## of every choice changes nothing, because the player may be hurrying through.

## The player moved on from a page.
signal _continued

const NIGHT := Color(0.04, 0.09, 0.08, 0.94)
const MARGIN := 24
## Moves side by side, which fill the width.
const MOVE_CARDS := 4
const MOVE_CARDS_UPRIGHT := 2
## How long the EXP bars take to fill. The first key press finishes them.
const FILL_SECONDS := 1.2
## A new form is heard once the sound of the change has died down.
const CALL_AFTER_SECONDS := 1.3
const ICONS := "res://assets/gen/battle/affinity_%s.png"
## Taller art is not drawn on the game's pixel grid.
const LARGEST_PIXEL_ART := 64

var session: GameSession
var dialogue: DialogueBox
var world: ExplorationWorld

var _page: VBoxContainer
## The summary or the moves on this page, or null, and their columns while the window is
## wide and upright.
var _grid: GridContainer
var _columns := Vector2i.ONE
var _rows: Array[SummaryRow] = []
var _filled := 1.0


## One creature in the summary.
class SummaryRow:
	extends RefCounted
	var gain: ProgressGain
	var level: Label
	var bar: ProgressBar
	var news: Label

	## Show the row as it is after this share of the EXP, from 0 to 1.
	func fill(share: float) -> void:
		var left := roundi(gain.experience * share)
		for index in gain.steps.size():
			var step := gain.steps[index]
			if left <= step.to - step.from and (left < step.needed - step.from or index == gain.levels()):
				_show(step, step.from + left)
				break
			left -= step.to - step.from
		# Always there, so that nothing moves when it shows.
		news.modulate.a = 1.0 if share >= 1.0 else 0.0

	func _show(step: ProgressGain.Step, experience: int) -> void:
		level.text = "Lv. %d" % step.level
		bar.max_value = step.needed
		bar.value = experience


func setup(game_session: GameSession, dialogue_box: DialogueBox, exploration_world: ExplorationWorld) -> void:
	session = game_session
	dialogue = dialogue_box
	world = exploration_world


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.color = NIGHT
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	Upright.follow(self, func(_upright: bool) -> void: _arrange())
	hide()


## Call this once when a battle was won or a creature befriended, after a new
## friend has joined, and wait for it. `opponents` are the creatures defeated or
## befriended. `title` stands over the summary.
func after_battle(
	fighters: Array[CreatureInstance],
	opponents: Array[CreatureInstance],
	kind: BattleState.Kind,
	title := "AFTER THE BATTLE"
) -> void:
	var gains := ProgressRules.share(session.party, fighters, opponents, kind)
	session.save()
	world.set_player_input_enabled(false)
	show()
	await _show_summary(gains, title)
	for gain in gains:
		await _place_moves(gain.creature, gain.new_moves)
		var form := ProgressRules.next_form(gain.creature)
		if gain.levels() > 0 and form != null:
			await _offer_evolution(gain.creature, form)
	_clear_page()
	hide()
	world.set_player_input_enabled(true)


func _show_summary(gains: Array[ProgressGain], title: String) -> void:
	_new_page(title)
	var grid := _add_grid(Vector2i(1 if gains.size() <= 3 else 2, 1))
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 14)
	for gain in gains:
		_add_row(grid, gain)
	_add_hint()
	_filled = 0.0
	_fill_rows()
	Sound.play(&"battle/exp")
	await _continued
	_rows.clear()


## Ask about every new move that found no free place.
func _place_moves(creature: CreatureInstance, new_moves: Array[StringName]) -> void:
	for move_id in new_moves:
		if creature.equipped_moves.has(move_id):
			continue
		var move := ContentCatalog.move(move_id)
		var present := ProgressRules.replaceable_moves(creature, move_id)
		_new_page()
		var cards := _add_grid(Vector2i(MOVE_CARDS, MOVE_CARDS_UPRIGHT))
		cards.add_theme_constant_override("h_separation", 14)
		cards.add_theme_constant_override("v_separation", 14)
		_add_move_card(cards, move, true)
		var options: PackedStringArray = ["Keep the moves it has"]
		for present_id in present:
			var present_move := ContentCatalog.move(present_id)
			_add_move_card(cards, present_move, false)
			options.append("Replace " + present_move.display_name)
		var room := "only one Instinct" if move.is_instinct else "only three techniques"
		var question := "%s learned %s, but can have %s ready. Change now?"
		var picked: int = await _choose(question % [creature.nickname, move.display_name, room], options)
		if picked > 0:
			ProgressRules.replace_move(creature, present[picked - 1], move_id)
			session.save()


func _offer_evolution(creature: CreatureInstance, form: CreatureDefinition) -> void:
	var species := creature.definition
	_new_page("%s is ready to change" % creature.nickname)
	var forms := HBoxContainer.new()
	forms.alignment = BoxContainer.ALIGNMENT_CENTER
	forms.add_theme_constant_override("separation", 40)
	_page.add_child(forms)
	_add_form(forms, species, creature.cosmetics, species.species_name)
	var arrow := _add_label(forms, ">", &"TitleBrassLabel")
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_add_form(forms, form, ProgressRules.worn_as(creature, form), form.species_name)
	var picked: int = await _choose(
		"Let %s become a %s? It cannot change back." % [creature.nickname, form.species_name],
		["Not yet", "Become a %s" % form.species_name]
	)
	if picked == 0:
		return

	var old_name := creature.nickname
	var evolution := ProgressRules.evolve(creature, form)
	for accessory_id in evolution.taken_off:
		# A worn item stays listed in the satchel, so it may already be there.
		if session.inventory.find_entry(accessory_id) == null:
			session.inventory.add_item(ContentCatalog.item(accessory_id))
	session.save()
	Sound.play(&"battle/evolve")
	create_tween().tween_callback(Sound.play_stream.bind(form.voice)).set_delay(CALL_AFTER_SECONDS)
	_new_page("%s became a %s!" % [old_name, form.species_name])
	var result := VBoxContainer.new()
	result.size_flags_vertical = Control.SIZE_EXPAND_FILL
	result.alignment = BoxContainer.ALIGNMENT_CENTER
	result.add_theme_constant_override("separation", 10)
	_page.add_child(result)
	_add_form(result, form, creature.cosmetics, form.affinity_label())
	_add_centered(result, "%d / %d HP" % [creature.current_hp, creature.max_hp()])
	for move_id in evolution.new_moves:
		_add_centered(result, "Learned " + ContentCatalog.move(move_id).display_name, &"MintLabel")
	for accessory_id in evolution.taken_off:
		_add_centered(result, ContentCatalog.item(accessory_id).display_name + " no longer fits and is in the satchel")
	_add_hint()
	await _continued
	await _place_moves(creature, evolution.new_moves)


## Closing the box lets the player walk, which must wait until this is over.
func _choose(question: String, options: PackedStringArray) -> int:
	# Whoever presses on through the summary chooses nothing in passing.
	var picked: int = await dialogue.choose(question, options, true)
	world.set_player_input_enabled(false)
	return picked


func _process(delta: float) -> void:
	if _filled < 1.0:
		_filled = minf(1.0, _filled + delta / FILL_SECONDS)
		_fill_rows()


func _fill_rows() -> void:
	for row in _rows:
		row.fill(_filled)
	if _filled >= 1.0 and _rows.any(func(row: SummaryRow) -> bool: return row.gain.levels() > 0):
		Sound.play(&"battle/level")


## This comes before Main, so the satchel stays closed. The dialogue box takes
## its keys before this does.
func _input(event: InputEvent) -> void:
	if not visible or dialogue.visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_advance()
	elif event.is_action_pressed("open_inventory"):
		get_viewport().set_input_as_handled()


## A click or tap anywhere does the same.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not dialogue.visible:
			_advance()


func _advance() -> void:
	if _filled < 1.0:
		_filled = 1.0
		_fill_rows()
	else:
		_continued.emit()


func _clear_page() -> void:
	if _page != null:
		_page.queue_free()
		_page = null
		_grid = null


func _new_page(title := "") -> void:
	_clear_page()
	_page = VBoxContainer.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, MARGIN)
	_page.add_theme_constant_override("separation", 12)
	add_child(_page)
	if not title.is_empty():
		_add_centered(_page, title, &"TitleBrassLabel")


func _add_grid(columns: Vector2i) -> GridContainer:
	_grid = GridContainer.new()
	_columns = columns
	_page.add_child(_grid)
	_arrange()
	return _grid


func _arrange() -> void:
	if _grid != null:
		_grid.columns = _columns.y if Upright.is_upright(size) else _columns.x


func _add_hint() -> void:
	var hint := PromptLabel.new()
	hint.theme_type_variation = &"BrassLabel"
	_page.add_child(hint)
	hint.show_prompt("{interact}  CONTINUE", "", "TAP  CONTINUE")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _add_row(parent: Control, gain: ProgressGain) -> void:
	var creature := gain.creature
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	_add_panel(parent, &"CardFrame").add_child(line)
	_add_portrait(line, creature.definition, creature.cosmetics, 2, Vector2(96, 96), 0.5)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 4)
	line.add_child(column)

	var row := SummaryRow.new()
	row.gain = gain
	var heading := HBoxContainer.new()
	column.add_child(heading)
	_add_label(heading, creature.nickname, &"LargeLabel").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.level = _add_label(heading, "", &"LargeLabel")
	row.bar = ProgressBar.new()
	row.bar.custom_minimum_size.y = 18
	row.bar.show_percentage = false
	row.bar.theme_type_variation = &"ExperienceBar"
	column.add_child(row.bar)
	var facts := HBoxContainer.new()
	facts.add_theme_constant_override("separation", 20)
	column.add_child(facts)
	var earned := _add_label(facts, "Fainted" if creature.is_fainted() else "+%d EXP" % gain.experience, &"Label")
	earned.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.news = _add_label(facts, _news(gain), &"MintLabel")
	row.news.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.news.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# Two new moves at once need a second line beside another creature.
	row.news.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rows.append(row)


func _news(gain: ProgressGain) -> String:
	if gain.levels() == 0:
		return ""
	var parts: PackedStringArray = ["Level up!  +%d HP" % gain.hp if gain.hp > 0 else "Level up!"]
	for move_id in gain.new_moves:
		# A name stays on one line.
		parts.append(ContentCatalog.move(move_id).display_name.replace(" ", "\u00a0"))
	return "   ".join(parts)


func _add_move_card(parent: Control, move: MoveDefinition, is_new: bool) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	var panel := _add_panel(parent, &"MarkedCardFrame" if is_new else &"CardFrame")
	# Four equal cards fill the width.
	panel.custom_minimum_size.x = 297
	panel.add_child(column)
	var kind := "Instinct" if move.is_instinct else "%s   Power %d" % [move.affinity, move.power]
	_add_label(column, "NEW   " + kind if is_new else kind, &"BrassLabel" if is_new else &"MintLabel")
	var heading := HBoxContainer.new()
	column.add_child(heading)
	var icon := TextureRect.new()
	icon.texture = load(ICONS % String(move.affinity).to_lower())
	icon.custom_minimum_size = Vector2(32, 32)
	icon.stretch_mode = TextureRect.STRETCH_SCALE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	heading.add_child(icon)
	_add_label(heading, move.display_name, &"LargeLabel")
	var description := _add_label(column, move.description, &"Label")
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _add_form(parent: Control, form: CreatureDefinition, worn: Dictionary, caption: String) -> void:
	var column := VBoxContainer.new()
	column.size_flags_vertical = Control.SIZE_SHRINK_END
	parent.add_child(column)
	_add_portrait(column, form, worn, 4, Vector2(192, 192), 1.0)
	_add_centered(column, caption)


## The picture without its empty margins, centered from side to side. `footing`
## is 1 to stand it on the bottom of the frame and 0.5 to center it. Pixel art
## keeps its whole-number scale, larger art fills the frame.
func _add_portrait(
	parent: Control, form: CreatureDefinition, worn: Dictionary, pixel_scale: int, frame_size: Vector2, footing: float
) -> void:
	var frame := Control.new()
	frame.custom_minimum_size = frame_size
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(frame)
	var portrait := CreaturePortrait.new()
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var texture_size := form.battle_texture.get_size()
	var used := Rect2(form.battle_texture.get_image().get_used_rect())
	var drawn_scale := float(pixel_scale)
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if texture_size.y > LARGEST_PIXEL_ART:
		drawn_scale = minf(frame_size.x / used.size.x, frame_size.y / used.size.y)
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	portrait.size = texture_size * drawn_scale
	var room := frame_size - used.size * drawn_scale
	portrait.position = (room * Vector2(0.5, footing) - used.position * drawn_scale).round()
	frame.add_child(portrait)
	portrait.display(form, worn)
	if CreaturePortrait.is_hand_drawn(form):
		portrait.fit_hand_drawn(pixel_scale)


func _add_centered(parent: Control, text: String, look := &"LargeLabel") -> void:
	_add_label(parent, text, look).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _add_label(parent: Control, text: String, look: StringName) -> Label:
	var label := InventoryScreen.make_label(look)
	label.text = text
	parent.add_child(label)
	return label


func _add_panel(parent: Control, look: StringName) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.theme_type_variation = look
	parent.add_child(panel)
	return panel
