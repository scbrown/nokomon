class_name JournalScreen
extends Control
## The Field Journal, open: a spread for each species, and one for what the player
## has decided. A row of tabs turns the pages. It only shows what
## `session.journal` knows and changes nothing.

signal close_requested

const PIXEL := InventoryScreen.PIXEL
const UNSEEN: Shader = preload("res://src/ui/journal/unseen.gdshader")
const PICTURE_ROOM := Vector2(300, 192)
## So that small and large ones have a frame of about one size.
const SMALLEST_MOUNT := 192.0
const TABS := Rect2(28, 15, 1232, 72)
const TAB_GAP := 8.0
const WIDEST_TAB := 104.0
const BOOK := Rect2(28, 78, 1224, 564)
## All places here are for this size. A higher window makes the book higher, and a wider
## one leaves it in the middle.
const DESK := Vector2(1280, 720)
const DECISIONS_LEFT := 1
## A finger never lies quite still.
const TAP_SLACK := 12.0
const MOST_NAMES := 3
## How far a finger has to move to turn the page.
const SWIPE := 80.0
const TURN_SECONDS := 0.18
const TURN_WIDTH := 126.0
const STEPS: Dictionary[StringName, int] = {
	&"move_left": -1, &"move_right": 1, &"ui_left": -1, &"ui_right": 1,
}
## A leaf from where the species lives is pressed into a full page.
const LEAVES: Dictionary[StringName, String] = {
	&"clearing": "birch", &"pool": "reed", &"railway": "oak", &"dry_grass": "grass",
}
const LEAF_ELSEWHERE := "fern"

var session: GameSession

var _species: Array[CreatureDefinition] = FieldJournal.pages()
## All tabs have to fit above the book, so they get narrower with every new species.
var _tab_size := Vector2(minf(WIDEST_TAB, floorf(TABS.size.x / page_count()) - TAB_GAP), TABS.size.y)
## The part of a picture that looks out of its tab, in its own pixels.
var _tab_picture := Vector2(floorf((_tab_size.x - 18) / PIXEL), 15)
## The species in their order, and then the decisions.
var _page := 0
var _tabs: Array[Button] = []
var _desk: Control
var _left: VBoxContainer
var _right: VBoxContainer
var _leaf: TextureRect
var _turning: PanelContainer
var _turn: Tween
var _status: Label
var _back: Button
var _name: Label
var _swiped := 0.0
var _has_swiped := false


func _ready() -> void:
	hide()
	_build_interface()


## At the page where it was closed.
func open() -> void:
	show()
	_show_page()
	_tabs[_page].grab_focus()


func page_count() -> int:
	return _species.size() + 1


func turn_to(page: int) -> void:
	var next := posmod(page, page_count())
	if next == _page:
		return
	_play_turn(signi(page - _page))
	_page = next
	_show_page()
	_tabs[_page].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_requested.emit()
	elif event.is_action_pressed("page_previous"):
		_turn_by(-1)
	elif event.is_action_pressed("page_next"):
		_turn_by(1)


## The tab with the focus gets everything first. Without this a stick that is held
## would count once for every small move.
func _on_tab_input(event: InputEvent) -> void:
	for action in STEPS:
		if not event.is_action_pressed(action, true):
			continue
		if not event is InputEventJoypadMotion or Input.is_action_just_pressed(action):
			_turn_by(STEPS[action])
		else:
			accept_event()
		return


func _on_book_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT:
				_turn_by(-1)
			MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT:
				_turn_by(1)
			MOUSE_BUTTON_LEFT:
				_swiped = 0.0
				_has_swiped = false
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		# A finger arrives here as a mouse, too.
		_swiped += event.relative.x
		if absf(_swiped) >= SWIPE and not _has_swiped:
			_has_swiped = true
			_turn_by(-1 if _swiped > 0.0 else 1)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not _has_swiped and absf(_swiped) < TAP_SLACK:
			_turn_by(1 if event.position.x > BOOK.size.x / 2.0 else -1)


func _turn_by(step: int) -> void:
	accept_event()
	turn_to(_page + step)


func _play_turn(direction: int) -> void:
	if _turn != null:
		_turn.kill()
	var room := BOOK.size.x - TURN_WIDTH - 30.0
	_turning.show()
	_turn = create_tween()
	_turn.tween_method(func(part: float) -> void:
		var along := part if direction < 0 else 1.0 - part
		_turning.position.x = BOOK.position.x + 15.0 + snappedf(room * along, PIXEL)
	, 0.0, 1.0, TURN_SECONDS)
	_turn.tween_callback(_turning.hide)


# --- What is shown ------------------------------------------------------------


func _show_page() -> void:
	for side: VBoxContainer in [_left, _right]:
		for child in side.get_children():
			side.remove_child(child)
			child.queue_free()
	for index in _tabs.size():
		_show_tab(index)
	_leaf.hide()
	var journal := session.journal
	var full := _species.filter(func(species: CreatureDefinition) -> bool: return journal.is_full(species.id)).size()
	_status.text = "%d of %d seen, %d %s full." % [
		journal.seen_count(), _species.size(), full, "page" if full == 1 else "pages",
	]
	if _page == _species.size():
		_show_decisions()
	else:
		_show_sighting(_species[_page])
		_show_notes(_species[_page])


func _show_tab(index: int) -> void:
	var is_known: bool
	if index == _species.size():
		is_known = not session.journal.decisions().is_empty()
	else:
		is_known = session.journal.has_seen(_species[index].id)
		_show_face(index, is_known)
	var look := &"JournalTab" if is_known else &"JournalTabEmpty"
	_tabs[index].theme_type_variation = &"JournalTabOpen" if index == _page else look


## Who has been seen looks out of the tab; of the others only the outline of the
## head tells anything.
func _show_face(index: int, is_seen: bool) -> void:
	var tab := _tabs[index]
	if tab.get_child_count() > 0:
		var old := tab.get_child(0)
		tab.remove_child(old)
		old.queue_free()
	_add_tab_picture(tab, _picture_of(_species[index], _tab_picture * PIXEL, true, is_seen))
	_cover(tab.get_child(0), not is_seen)


## The left page: its picture, where and how it was met, what the hours change, and who
## is a friend.
func _show_sighting(species: CreatureDefinition) -> void:
	var journal := session.journal
	var is_seen := journal.has_seen(species.id)
	var affinities: Array[StringName] = []
	if journal.has_battled(species.id):
		affinities = species.affinities()
	_add_name(species.species_name if is_seen else "?", affinities)
	var mount := PanelContainer.new()
	mount.theme_type_variation = &"JournalMount"
	mount.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left.add_child(mount)
	var picture := _picture_of(species, PICTURE_ROOM)
	_cover(picture, not is_seen)
	var room := CenterContainer.new()
	room.custom_minimum_size = Vector2.ONE * SMALLEST_MOUNT
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.add_child(picture)
	mount.add_child(room)
	_add_rule(_left)
	if not is_seen:
		_add(_left, &"PencilLabel", "Nobody has drawn this one yet. Who walks through the valley with open eyes may see it.")
		return
	_add(_left, &"InkLabel", ("%s. %s %s" % [journal.where(species.id), journal.how(species.id), journal.hours(species.id)]).strip_edges())
	var friends := _friends_line(species.id)
	_add(_left, &"PencilLabel" if friends.is_empty() else &"InkLabel", "None of them is your friend." if friends.is_empty() else friends)
	if journal.is_full(species.id):
		_leaf.texture = load("res://assets/gen/journal_leaf_%s.png" % _leaf_of(species))
		_leaf.show()


## How many there are now, and their names.
func _friends_line(species: StringName) -> String:
	var names: Array = session.friends().filter(
		func(friend: CreatureInstance) -> bool: return friend.definition.id == species
	).map(func(friend: CreatureInstance) -> String: return friend.nickname)
	if names.is_empty():
		return ""
	var count := "One friend" if names.size() == 1 else "%d friends" % names.size()
	var line := ", ".join(names.slice(0, MOST_NAMES))
	if names.size() > MOST_NAMES:
		line += " and %d more" % (names.size() - MOST_NAMES)
	return "%s: %s." % [count, line]


func _leaf_of(species: CreatureDefinition) -> String:
	for place in species.habitat:
		if LEAVES.has(place):
			return LEAVES[place]
	return LEAF_ELSEWHERE


## The right page: what watching, battling and befriending have taught.
func _show_notes(species: CreatureDefinition) -> void:
	var journal := session.journal
	_add_heading("journal_eye", "How it lives")
	if journal.has_watched(species.id):
		_add(_right, &"InkLabel", species.habits)
		_add(_right, &"InkLabel", species.diet)
		if journal.has_sheltered(species.id):
			_add(_right, &"InkLabel", species.shelter)
		var taught := ContentCatalog.adaptation(species.adaptation_id)
		if taught != null and session.world_state.get_fact(taught.fact()):
			_add(_right, &"InkLabel", "It has taught %s: %s." % [session.familiar.called(), taught.display_name])
	else:
		_add(_right, &"PencilLabel", "Stand still near one and watch it for a while.")
	_add_rule(_right)
	_add_heading("journal_claws", "In battle")
	if journal.has_battled(species.id):
		_add(_right, &"InkLabel", "Hurt by: %s." % _names_of(FieldJournal.hurt_by(species)))
		_add(_right, &"InkLabel", "Resists: %s." % _names_of(FieldJournal.resists(species)))
	else:
		_add(_right, &"PencilLabel", "Battle one, or beside one, to learn what hurts it.")
	_add_rule(_right)
	_add_heading("journal_heart", "As a friend")
	if journal.has_befriended(species.id):
		_add(_right, &"InkLabel", species.species_text)
		var special := ContentCatalog.creature_trait(species.trait_id)
		if special != null:
			_add(_right, &"InkLabel", "%s: %s" % [special.display_name, special.description])
		_add(_right, &"InkLabel", _growth_of(species))
	elif FieldJournal.can_befriend(species.id):
		_add(_right, &"PencilLabel", "Who lives with one knows it best. Win its friendship.")
	else:
		_add(_right, &"PencilLabel", "It belongs to nobody, and it follows nobody.")


func _names_of(affinities: Array[AffinityDefinition]) -> String:
	if affinities.is_empty():
		return "nothing in particular"
	return ", ".join(affinities.map(func(affinity: AffinityDefinition) -> String: return affinity.display_name))


func _growth_of(species: CreatureDefinition) -> String:
	if species.evolves_to.is_empty():
		return "It is fully grown."
	var name_known := session.journal.has_seen(species.evolves_to)
	var grown := ContentCatalog.creature(species.evolves_to).species_name if name_known else "something bigger"
	return "From level %d it can grow into %s." % [species.evolution_level, grown]


func _show_decisions() -> void:
	var decisions := session.journal.decisions()
	_add_name("What you decided", [])
	_add_rule(_left)
	if decisions.is_empty():
		_add_inkwell()
		_add(_left, &"PencilLabel", "Nothing yet. What you decide for somebody will be written here, and what it cost.")
		return
	for index in decisions.size():
		_add_decision(_left if index < DECISIONS_LEFT else _right, decisions[index])
	_add_inkwell()


func _add_inkwell() -> void:
	_left.add_child(InventoryScreen.make_picture(preload("res://assets/gen/journal_inkwell.png")))


func _add_decision(side: Control, decision: DecisionDefinition) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 15)
	side.add_child(row)
	var room := Vector2(96, 96)
	var picture := InventoryScreen.make_picture(decision.picture)
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = picture.custom_minimum_size.max(room)
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(picture)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	_add(words, &"LargeInkLabel", decision.title)
	_add(words, &"PencilLabel", decision.made_for + ".")
	_add(words, &"InkLabel", decision.outcome)
	_add(words, &"InkLabel", "The price: " + decision.price)
	_add_rule(side)


# --- Building -----------------------------------------------------------------


func _build_interface() -> void:
	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = InventoryScreen.IRON
	add_child(background)
	_desk = Control.new()
	_desk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desk.anchor_left = 0.5
	_desk.anchor_right = 0.5
	_desk.anchor_top = 0.0
	_desk.anchor_bottom = 1.0
	_desk.offset_left = -DESK.x / 2.0
	_desk.offset_right = DESK.x / 2.0
	add_child(_desk)
	for index in page_count():
		_tabs.append(_build_tab(index))
	for index in _tabs.size():
		_tabs[index].focus_neighbor_left = _tabs[index].get_path_to(_tabs[index - 1])
		_tabs[index].focus_neighbor_right = _tabs[index].get_path_to(_tabs[(index + 1) % _tabs.size()])

	var cover := PanelContainer.new()
	cover.theme_type_variation = &"JournalCover"
	_put(cover, BOOK, true)
	cover.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cover.gui_input.connect(_on_book_input)
	var pages := HBoxContainer.new()
	pages.add_theme_constant_override("separation", 0)
	pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.add_child(pages)
	_left = _build_page(pages, &"JournalPageLeft", 6)
	_right = _build_page(pages, &"JournalPageRight", 3)
	_leaf = InventoryScreen.make_picture(preload("res://assets/gen/journal_leaf_fern.png"))
	# Between the picture and the edge of the page.
	_put(_leaf, Rect2(Vector2(525, 201), _leaf.custom_minimum_size))
	_add_arrow(preload("res://assets/gen/journal_previous.png"), Vector2(60, 582))
	_add_arrow(preload("res://assets/gen/journal_next.png"), Vector2(1176, 582))
	_turning = PanelContainer.new()
	_turning.theme_type_variation = &"JournalPageTurning"
	_put(_turning, Rect2(BOOK.position + Vector2(0, 15), Vector2(TURN_WIDTH, BOOK.size.y - 30)), true)
	_turning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turning.hide()
	_build_footer()


## A tap anywhere on a page turns it. This only shows it.
func _add_arrow(texture: Texture2D, place: Vector2) -> void:
	var arrow := InventoryScreen.make_picture(texture)
	_put(arrow, Rect2(place, arrow.custom_minimum_size), true, true)


## On the desk. Its bottom edge, and its top one too, may go down with that of the window.
func _put(control: Control, place: Rect2, bottom_moves := false, top_moves := false) -> void:
	_desk.add_child(control)
	control.anchor_top = 1.0 if top_moves else 0.0
	control.anchor_bottom = 1.0 if bottom_moves else 0.0
	control.offset_left = place.position.x
	control.offset_right = place.end.x
	control.offset_top = place.position.y - DESK.y * control.anchor_top
	control.offset_bottom = place.end.y - DESK.y * control.anchor_bottom


func _build_tab(index: int) -> Button:
	var tab := Button.new()
	tab.theme_type_variation = &"JournalTabEmpty"
	tab.clip_contents = true
	tab.gui_input.connect(_on_tab_input)
	tab.pressed.connect(turn_to.bind(index))
	_put(tab, Rect2(TABS.position + Vector2(index * (_tab_size.x + TAB_GAP), 0), _tab_size))
	if index == _species.size():
		_add_tab_picture(tab, InventoryScreen.make_picture(preload("res://assets/gen/item_field_journal.png")))
	return tab


func _add_tab_picture(tab: Button, picture: TextureRect) -> void:
	picture.size = picture.custom_minimum_size
	picture.position = Vector2(floorf((_tab_size.x - picture.size.x) / 2.0), 15)
	tab.add_child(picture)


## Without its empty margins. Pixel art keeps its size, larger art fills the room.
## For a tab only its face, or the top of it, where most have their head.
func _picture_of(species: CreatureDefinition, room: Vector2, for_tab := false, show_face := false) -> TextureRect:
	var texture := species.battle_texture
	var used := Rect2(texture.get_image().get_used_rect())
	var is_large := texture.get_height() > VisibleCreature.LARGEST_PIXEL_ART
	var drawn_scale := float(PIXEL)
	if is_large:
		drawn_scale = minf(room.x / used.size.x, room.y / used.size.y)
		if for_tab:
			drawn_scale = room.x / used.size.x
	if for_tab and show_face and species.face != Vector2i.ZERO:
		used = Rect2(Vector2(species.face) - (_tab_picture / 2.0).floor(), _tab_picture)
	elif for_tab:
		var seen := (room / drawn_scale).min(used.size)
		used = Rect2(used.position + Vector2(floorf((used.size.x - seen.x) / 2.0), 0), seen)
	var part := AtlasTexture.new()
	part.atlas = texture
	part.region = used
	var picture := InventoryScreen.make_picture(part)
	picture.custom_minimum_size = (used.size * drawn_scale).round()
	picture.texture_filter = TEXTURE_FILTER_LINEAR if is_large else TEXTURE_FILTER_NEAREST
	return picture


## Nothing but a dark shape until it is seen.
func _cover(picture: TextureRect, is_covered: bool) -> void:
	picture.material = null
	if is_covered:
		var material_value := ShaderMaterial.new()
		material_value.shader = UNSEEN
		picture.material = material_value


func _build_page(parent: Control, look: StringName, gap: int) -> VBoxContainer:
	var page := PanelContainer.new()
	page.theme_type_variation = look
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.custom_minimum_size.x = (BOOK.size.x - 30) / 2.0
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(page)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", gap)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(column)
	return column


func _build_footer() -> void:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"FooterStrap"
	_put(panel, Rect2(28, 648, 1224, 54), true, true)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	_status = InventoryScreen.make_label(&"Label")
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_status)
	var hints := PromptLabel.new()
	hints.theme_type_variation = &"BrassLabel"
	hints.show_prompt("{page_previous} / {page_next}  TURN THE PAGE", "", "TAP OR SWIPE  TURN THE PAGE")
	hints.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(hints)
	# For the mouse and touch.
	_back = Button.new()
	_back.custom_minimum_size = Vector2(160, 48)
	_back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_back.focus_mode = Control.FOCUS_NONE
	_back.pressed.connect(close_requested.emit)
	row.add_child(_back)
	add_to_group(Prompts.GROUP)
	refresh_prompts()


func refresh_prompts() -> void:
	_back.text = Prompts.fill("{ui_cancel}  BACK", "", "BACK")


func _add(parent: Control, look: StringName, text: String) -> Label:
	var label := InventoryScreen.make_label(look)
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


func _add_heading(sign_name: String, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.add_child(row)
	row.add_child(InventoryScreen.make_picture(load("res://assets/gen/%s.png" % sign_name)))
	var heading := InventoryScreen.make_label(&"LargeInkLabel")
	heading.text = text
	row.add_child(heading)


## The name of the page, and pictures of affinities at its right.
func _add_name(text: String, affinities: Array[StringName]) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left.add_child(row)
	_name = InventoryScreen.make_label(&"HugeInkLabel")
	_name.text = text
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_name)
	for id in affinities:
		var icon := InventoryScreen.make_picture(PartyCard.affinity_icon(id))
		row.add_child(icon)
		var words := InventoryScreen.make_label(&"InkLabel")
		words.text = ContentCatalog.affinity(id).display_name
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(words)


func _add_rule(parent: Control) -> void:
	var rule := NinePatchRect.new()
	rule.texture = preload("res://assets/gen/journal_rule.png")
	rule.patch_margin_left = 18
	rule.patch_margin_right = 18
	rule.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
	rule.custom_minimum_size.y = 15
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rule)
