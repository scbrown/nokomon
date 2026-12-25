class_name JournalScreen
extends Control
## The Field Journal, open: a spread for each species, one for the places, one for what the
## very old ones have shown, one for what the player has decided, one for what people have said
## to them about it, and one for those who were here before and have been seen. A row of tabs
## turns the pages. It only shows what `session.journal`, PlaceNotes, OldTalk and Remembrance
## know and changes nothing.

signal close_requested

## Where the player stands, and the species around them, for the questions that fit there.
var place := Vector2.INF
var near: Array[StringName] = []

const PIXEL := InventoryScreen.PIXEL
const UNSEEN: Shader = preload("res://src/ui/journal/unseen.gdshader")
const PICTURE_ROOM := Vector2(300, 192)
## Upright the picture may get this large, and leaves the leaf its place.
const UPRIGHT_PICTURE_ROOM := Vector2(384, 384)
## So that small and large ones have a frame of about one size.
const SMALLEST_MOUNT := 168.0
const TABS := Rect2(28, 15, 1232, 72)
const TAB_GAP := 8.0
const WIDEST_TAB := 104.0
## Between the tabs for a finger, and between them and the edges of the window.
const FINGER_GAP := 3.0
const FINGER_MARGIN := 9.0
const BOOK := Rect2(28, 78, 1224, 564)
const FOOTER := Rect2(28, 648, 1224, 54)
## All places here are for this size. A higher window makes the book higher, and a wider
## one leaves it in the middle.
const DESK := Vector2(1280, 720)
## The same for an upright window: the tabs in two rows, and one page above the other.
const UPRIGHT_TABS := Rect2(12, 15, 696, 72)
const UPRIGHT_ROW := 66.0
const UPRIGHT_BOOK := Rect2(12, 144, 696, 1008)
const UPRIGHT_STATUS := Rect2(12, 1158, 696, 54)
const UPRIGHT_FOOTER := Rect2(12, 1218, 696, 54)
const UPRIGHT_DESK := Vector2(720, 1280)
## The cover around the pages.
const COVER := 15.0
## The leaf is between the picture and the edge of the page, so far from that edge and
## from the top of the book.
const LEAF := Vector2(115, 123)
## From the lower corners of the book.
const ARROW := Vector2(32, 60)
const ARROW_NEXT := 76.0
## And this large in a low window, where the words about a full page need the room and
## those of the upper page stand beside the picture.
const LOW_PICTURE_ROOM := Vector2(192, 192)
## Upright the last words stay above the arrows.
const ABOVE_ARROWS := 42.0
## More of them do not fit onto the right page.
const DECISIONS_RIGHT := 2
## When there are more than this, all of them are told in fewer words, and the oldest ones
## only with their price, so that every one has room.
const DECISIONS_IN_FULL := 4
const OLDEST := 2
## While a question is open, more than this many do not fit onto the left page with their titles
## apart. Then the oldest of them are written there in one line each, and the newer ones stand on
## the right page above the question.
const SHORT_BESIDE_A_QUESTION := 3
const IN_A_LINE_BESIDE_A_QUESTION := 4
## The first of Habitats.ALL are on the left page, below its name.
const PLACES_LEFT := 2
const SPIRITS_LEFT := 2
## The widest one takes more.
const SPIRIT_ROOM := 144.0
const OLD_ONES_LEFT := 1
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
## All tabs have to fit above the book, so they get narrower with every new species. For a
## finger on a phone they are larger, see _places_for_finger().
var _usual_tab := Vector2(minf(WIDEST_TAB, floorf(TABS.size.x / page_count()) - TAB_GAP), TABS.size.y)
var _tab_size := _usual_tab
## The part of a picture that looks out of its tab, in its own pixels.
var _tab_picture: Vector2:
	get:
		return Vector2(floorf((_tab_size.x - 18) / PIXEL), 15)
## What a finger needed when the tabs were last put in their places.
var _finger := 0.0
## The species in their order, then the places, the old ones, the decisions, who knows the
## player, and last who was here before.
var _page := 0
var _tabs: Array[Button] = []
var _desk: Control
var _desk_size := DESK
var _book_place := BOOK
var _book: PanelContainer
var _pages: BoxContainer
var _arrows: Array[TextureRect] = []
var _footer: PanelContainer
var _footer_row: HBoxContainer
## Upright, the status has a strap of its own.
var _status_strap: PanelContainer
var _left: VBoxContainer
var _right: VBoxContainer
var _leaf: TextureRect
## The room for the picture of the page, with the picture in its mount. Null at the decisions.
var _picture_place: Control
var _mount: PanelContainer
var _picture: TextureRect
var _above_arrows: Control
## The words of the upper page, below its picture or beside it.
var _is_beside := false
var _turning: PanelContainer
var _turn: Tween
var _status: Label
var _back: Button
var _ask_button: Button
var _ask: AskPage
var _name: Label
var _swiped := 0.0
var _has_swiped := false


func _ready() -> void:
	hide()
	_build_interface()


## At the page where it was closed.
func open() -> void:
	_ask.hide()
	show()
	_show_page()
	_tabs[_page].grab_focus()


func page_count() -> int:
	return _species.size() + 5


func _places_page() -> int:
	return _species.size()


func _old_ones_page() -> int:
	return _species.size() + 1


func _spirits_page() -> int:
	return _species.size() + 4


func _neighbors_page() -> int:
	return _species.size() + 3


func _decisions_page() -> int:
	return _species.size() + 2


func turn_to(page: int) -> void:
	var next := posmod(page, page_count())
	if next == _page:
		return
	_play_turn(signi(page - _page))
	_page = next
	_show_page()
	_tabs[_page].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _ask.visible:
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
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		accept_event()
		_open_ask()
		return
	for action in STEPS:
		if not event.is_action_pressed(action, true):
			continue
		if not event is InputEventJoypadMotion or Input.is_action_just_pressed(action):
			_turn_by(STEPS[action])
		else:
			accept_event()
		return


## The last pages are for questions. Whoever comes back is where they were.
func _open_ask() -> void:
	_ask.open(Asking.new(session), place, near)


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
			_turn_by(1 if event.position.x > _book.size.x / 2.0 else -1)


func _turn_by(step: int) -> void:
	accept_event()
	turn_to(_page + step)


func _play_turn(direction: int) -> void:
	if _turn != null:
		_turn.kill()
	var room := _book_place.size.x - TURN_WIDTH - 2 * COVER
	_turning.show()
	_turn = create_tween()
	_turn.tween_method(func(part: float) -> void:
		var along := part if direction < 0 else 1.0 - part
		_turning.position.x = _book_place.position.x + COVER + snappedf(room * along, PIXEL)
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
	_picture_place = null
	var journal := session.journal
	var full := _species.filter(func(species: CreatureDefinition) -> bool: return journal.is_full(species.id)).size()
	_status.text = "%d of %d seen, %d %s full." % [
		journal.seen_count(), _species.size(), full, "page" if full == 1 else "pages",
	]
	if _page == _decisions_page():
		_show_decisions()
	elif _page == _places_page():
		_show_places()
	elif _page == _neighbors_page():
		_show_neighbors()
	elif _page == _spirits_page():
		_show_spirits()
	elif _page == _old_ones_page():
		_show_old_ones()
	else:
		_show_sighting(_species[_page])
		_show_notes(_species[_page])
	_above_arrows = Control.new()
	_above_arrows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.add_child(_above_arrows)
	_is_beside = false
	_share_height()
	if _picture_place != null and _pages.vertical and _is_too_high():
		_put_words_beside()
		_share_height()
	if not get_tree().process_frame.is_connected(_lay_out_again):
		get_tree().process_frame.connect(_lay_out_again, CONNECT_ONE_SHOT)


## New lines are as narrow as a letter until the page has given them their width, and the
## page grows with them. When it was drawn before with the same words, as after a turn of
## the phone, it ends up needing what it needed last, so nobody tells it to shrink again.
func _lay_out_again() -> void:
	for line: Label in _pages.find_children("*", "Label", true, false):
		line.update_minimum_size()
	# As small as it can be, and then into its place: the same place again would change nothing.
	_book.size = Vector2.ZERO
	_put(_book, _book_place, true)
	_book.queue_sort()
	_pages.queue_sort()
	for page: Container in _pages.get_children():
		page.queue_sort()


func _show_tab(index: int) -> void:
	var is_known: bool
	if index == _decisions_page():
		is_known = not session.journal.decisions().is_empty() or Proposals.has_heard_any(session.world_state)
	elif index == _places_page():
		is_known = PlaceNotes.has_been_anywhere(session)
	elif index == _neighbors_page():
		is_known = Remembrance.has_heard_any(session)
	elif index == _spirits_page():
		is_known = not session.journal.spirits().is_empty()
	elif index == _old_ones_page():
		is_known = OldTalk.has_heard_any(session.world_state)
	else:
		is_known = session.journal.has_seen(_species[index].id)
		_show_face(index, is_known)
	var look := &"JournalTab" if is_known else &"JournalTabEmpty"
	_tabs[index].theme_type_variation = &"JournalTabOpen" if index == _page else look


## Upright, one page takes the height it needs and the other the rest: that with the picture,
## or the lower one of the decisions.
func _share_height() -> void:
	var has_picture := _picture_place != null
	(_pages.get_child(0) as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL if has_picture else Control.SIZE_FILL
	(_pages.get_child(1) as Control).size_flags_vertical = Control.SIZE_FILL if has_picture else Control.SIZE_EXPAND_FILL
	_above_arrows.custom_minimum_size.y = ABOVE_ARROWS if _pages.vertical else 0.0
	if has_picture:
		_picture_place.size_flags_vertical = Control.SIZE_EXPAND_FILL if _pages.vertical else Control.SIZE_FILL
		_keep_room_for_picture()
		_fit_picture()


## Before the containers have sorted anything: the width of every line is known.
func _is_too_high() -> bool:
	for side: VBoxContainer in [_left, _right]:
		var page := side.get_parent() as PanelContainer
		var width := _book_place.size.x - 2 * COVER - page.get_theme_stylebox("panel").get_minimum_size().x
		for line in side.get_children():
			if line is Label:
				line.size.x = width
				# It does not tell by itself that it is lower now.
				line.update_minimum_size()
	return _spare_height() < 0.0


## What the pages leave of the book.
func _spare_height() -> float:
	return _desk.size.y - _desk_size.y + _book_place.size.y - _book.get_combined_minimum_size().y


func _put_words_beside() -> void:
	_is_beside = true
	var words := _left.get_children().slice(_picture_place.get_index() + 1)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left.add_child(row)
	_picture_place.reparent(row, false)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	for part: Control in words:
		if part is Label:
			part.reparent(column, false)
		else:
			part.hide()
	if _leaf.visible:
		var beside_leaf := Control.new()
		beside_leaf.custom_minimum_size.x = _leaf.custom_minimum_size.x
		beside_leaf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(beside_leaf)


## The least that the page leaves for the picture. It hangs on the species and never on how
## large the picture gets: beside the picture its width decides where the words break, their
## lines decide how much height is free, and a picture that took its width from that height
## would go on changing for ever.
func _keep_room_for_picture() -> void:
	var species := _species[_page]
	var least := Vector2.ONE * SMALLEST_MOUNT
	_picture.get_parent_control().custom_minimum_size = Vector2.ZERO if _is_beside else least
	var room := _picture_size(species, PICTURE_ROOM, false).max(least)
	if _is_beside:
		room = Vector2(_picture_size(species, LOW_PICTURE_ROOM, true).x, _picture_size(species, LOW_PICTURE_ROOM / 2.0, false).y)
	_picture_place.custom_minimum_size = room + _mount.get_theme_stylebox("panel").get_minimum_size()


## Beside the notes the picture has the pixels of everything around it. Upright it grows
## into the room that it was given, and changes nothing around it.
func _fit_picture() -> void:
	var free := _picture_place.size - _mount.get_theme_stylebox("panel").get_minimum_size()
	var room := PICTURE_ROOM
	if _is_beside:
		room = free.clamp(LOW_PICTURE_ROOM / 2.0, LOW_PICTURE_ROOM)
	elif _pages.vertical:
		room = free.clamp(PICTURE_ROOM, UPRIGHT_PICTURE_ROOM)
	_picture.custom_minimum_size = _picture_size(_species[_page], room, _pages.vertical)
	_mount.size = _mount.get_combined_minimum_size()
	_mount.position = ((_picture_place.size - _mount.size) / 2.0).floor()


func _picture_size(species: CreatureDefinition, room: Vector2, may_grow: bool) -> Vector2:
	var drawn := _picture.texture.get_size()
	var drawn_scale := float(PIXEL)
	if _is_large(species):
		drawn_scale = minf(room.x / drawn.x, room.y / drawn.y)
	elif may_grow:
		drawn_scale = PictureRoom.grain_in(room, drawn)
	return (drawn * drawn_scale).round()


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
	if journal.knows_what_hurts(species.id):
		affinities = species.affinities()
	_add_name(species.species_name if is_seen else "?", affinities)
	_picture_place = Control.new()
	_picture_place.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left.add_child(_picture_place)
	_mount = PanelContainer.new()
	_mount.theme_type_variation = &"JournalMount"
	_mount.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture_place.add_child(_mount)
	_picture = _picture_of(species, PICTURE_ROOM)
	_cover(_picture, not is_seen)
	var room := CenterContainer.new()
	room.custom_minimum_size = Vector2.ONE * SMALLEST_MOUNT
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.add_child(_picture)
	_mount.add_child(room)
	_picture_place.resized.connect(_fit_picture)
	_add_rule(_left)
	if not is_seen:
		_add(_left, &"PencilLabel", "Nobody has drawn this one yet. Who walks through the valley with open eyes may see it.")
		return
	_add(_left, &"InkLabel", ("%s. %s %s" % [journal.where(species.id), journal.how(species.id), journal.hours(species.id)]).strip_edges())
	if journal.has_watched(species.id):
		_add(_left, &"InkLabel", FieldJournal.home_of(species))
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
	var knows_temper := journal.knows_temper(species.id)
	_add_heading("journal_claws", "In battle", ContentCatalog.temper(species.temper).description if knows_temper else "")
	if journal.knows_what_hurts(species.id):
		_add(_right, &"InkLabel", "Hurt by: %s." % _names_of(FieldJournal.hurt_by(species)))
		_add(_right, &"InkLabel", "Resists: %s." % _names_of(FieldJournal.resists(species)))
	else:
		_add(_right, &"PencilLabel", "Battle one or beside one, or walk far with one.")
	_add_rule(_right)
	# Who has lived with one has seen how it grows.
	var is_friend := journal.has_befriended(species.id)
	_add_heading("journal_heart", "As a friend", FieldJournal.growth_line(species) if is_friend else "")
	if is_friend:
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


## How the player last saw each habitat, and the latest that they noticed there.
func _show_places() -> void:
	_add_name("Places", [])
	for index in Habitats.ALL.size():
		var habitat := Habitats.ALL[index]
		var side := _left if index < PLACES_LEFT else _right
		if index > 0 and index != PLACES_LEFT:
			_add_rule(side)
		var is_known := PlaceNotes.has_been(session, habitat)
		_add(side, &"LargeInkLabel", PlaceNotes.TITLES[habitat] if is_known else "?")
		if is_known:
			_add(side, &"InkLabel", " ".join(PlaceNotes.lines(session, habitat)))
		else:
			_add(side, &"PencilLabel", "Nothing is written here yet.")


## The pictures of the latest talk with each, and what the player has made of them: in ink
## once they have shown that they understand it, in pencil before.
func _show_old_ones() -> void:
	var facts := session.world_state
	_add_name("What the old ones showed", [])
	for index in OldTalk.ALL.size():
		var who := OldTalk.ALL[index]
		var side := _left if index < OLD_ONES_LEFT else _right
		if index > OLD_ONES_LEFT:
			_add_rule(side)
		var pictures := OldTalk.heard(who, facts)
		_add(side, &"LargeInkLabel", ContentCatalog.creature(who).species_name if OldTalk.is_known(who, facts) else "?")
		if not pictures.is_empty():
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			side.add_child(row)
			for id in pictures:
				row.add_child(InventoryScreen.make_picture(WorldArt.generated(ListeningBox.PICTURE % id)))
		_add(side, &"InkLabel" if OldTalk.is_understood(who, facts) else &"PencilLabel", OldTalk.line(who, facts))


func _show_decisions() -> void:
	var decisions := session.journal.decisions()
	_add_name("What you decided", [])
	_add_rule(_left)
	if decisions.is_empty():
		_add_inkwell()
		if not Proposals.has_heard_any(session.world_state):
			_add(_left, &"PencilLabel", "Nothing yet. What you decide for somebody will be written here, and what it cost.")
		_add_open_questions(_right)
		return
	var on_left := maxi(1, decisions.size() - DECISIONS_RIGHT)
	var is_crowded := decisions.size() > DECISIONS_IN_FULL
	var oldest := OLDEST
	# What was decided is told in fewer words, for an open question needs the right page too.
	var in_a_line := 0
	if Proposals.has_heard_any(session.world_state):
		on_left = decisions.size()
		is_crowded = decisions.size() > 1
		oldest = decisions.size()
		if decisions.size() > SHORT_BESIDE_A_QUESTION:
			on_left = mini(decisions.size(), IN_A_LINE_BESIDE_A_QUESTION)
			in_a_line = on_left
	for index in decisions.size():
		if index > 0 and index != on_left:
			_add_rule(_left if index < on_left else _right)
		var side := _left if index < on_left else _right
		if index < in_a_line:
			_add(side, &"InkLabel", "%s: %s" % [decisions[index].title, decisions[index].price])
		elif is_crowded and index < oldest:
			_add(side, &"LargeInkLabel", decisions[index].title)
			_add(side, &"InkLabel", "The price: " + decisions[index].price)
		else:
			_add_decision(side, decisions[index], is_crowded)
	if on_left == 1:
		_add_rule(_left)
		_add_inkwell()
	_add_open_questions(_right)


## What the groups have proposed for a question that is still open, in pencil, for it may
## still go any way. Once it is decided only the decision is written here.
func _add_open_questions(side: Control) -> void:
	for decision in Proposals.open_questions(session.world_state):
		if side.get_child_count() > 0:
			_add_rule(side)
		_add(side, &"LargeInkLabel", Proposals.QUESTIONS[decision])
		for line in Proposals.pages(decision, session.world_state):
			_add(side, &"PencilLabel", line)


func _add_inkwell() -> void:
	_left.add_child(InventoryScreen.make_picture(preload("res://assets/gen/journal_inkwell.png")))


func _add_decision(side: Control, decision: DecisionDefinition, is_crowded: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 15)
	side.add_child(row)
	var room := Vector2(96, 96)
	var picture := InventoryScreen.make_picture(decision.picture)
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = picture.custom_minimum_size.max(room)
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var pictures := VBoxContainer.new()
	row.add_child(pictures)
	pictures.add_child(picture)
	if decision.fact == PathDecision.FACT and OldTalk.is_line_found(session.world_state):
		# It was like this once before. The page about the old ones has the words.
		var year := OldTalk.LINE_OF[PathDecision.made(session.world_state)]
		pictures.add_child(InventoryScreen.make_picture(WorldArt.generated(ListeningBox.PICTURE % year)))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	_add(words, &"LargeInkLabel", decision.title)
	if not is_crowded:
		_add(words, &"PencilLabel", decision.made_for + ".")
	_add(words, &"InkLabel", decision.outcome)
	_add(words, &"InkLabel", "The price: " + decision.price)


## What people have said about what the player did, in their own words. Whoever has said nothing
## is not here, and nobody is added up.
func _show_neighbors() -> void:
	_add_name("Who knows you", [])
	_add_rule(_left)
	var groups := Remembrance.GROUPS.keys().filter(
		func(group: StringName) -> bool: return not Remembrance.pages(group, session).is_empty()
	)
	if groups.is_empty():
		_add(_left, &"PencilLabel", "Nobody yet. People see what you do, and one day somebody will say what they think of it.")
		return
	var on_left := ceili(groups.size() / 2.0)
	for index in groups.size():
		var side := _left if index < on_left else _right
		if index not in [0, on_left]:
			_add_rule(side)
		_add(side, &"LargeInkLabel", Remembrance.GROUPS[groups[index]].title)
		for line in Remembrance.pages(groups[index], session):
			_add(side, &"InkLabel", line)


## Only who has been seen, and not a word about how many there are.
func _show_spirits() -> void:
	var spirits := session.journal.spirits()
	_add_name("Who was here before", [])
	_add_rule(_left)
	if spirits.is_empty():
		_add(_left, &"PencilLabel", "Nobody yet. The valley is older than everybody in it, and a familiar may learn to show you.")
		return
	for index in spirits.size():
		if index not in [0, SPIRITS_LEFT]:
			_add_rule(_left if index < SPIRITS_LEFT else _right)
		_add_spirit(_left if index < SPIRITS_LEFT else _right, spirits[index])


## Where something is drawn in a part of a sheet.
static func _drawn_part(picture: AtlasTexture) -> Rect2:
	var used := picture.atlas.get_image().get_region(Rect2i(picture.region)).get_used_rect()
	return Rect2(picture.region.position + Vector2(used.position), used.size)


func _add_spirit(side: Control, spirit: SpiritDefinition) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 15)
	side.add_child(row)
	var part := AtlasTexture.new()
	part.atlas = (spirit.picture as AtlasTexture).atlas
	part.region = _drawn_part(spirit.picture)
	var picture := InventoryScreen.make_picture(part)
	var room := CenterContainer.new()
	room.custom_minimum_size.x = SPIRIT_ROOM
	room.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	room.add_child(picture)
	row.add_child(room)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	_add(words, &"LargeInkLabel", spirit.title)
	_add(words, &"PencilLabel", spirit.whereabouts + ".")
	_add(words, &"InkLabel", spirit.words(session.world_state))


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
	add_child(_desk)
	_desk.resized.connect(func() -> void:
		if is_visible_in_tree() and _pages.vertical:
			_show_page()
	)
	for index in page_count():
		_tabs.append(_build_tab(index))
	for index in _tabs.size():
		_tabs[index].focus_neighbor_left = _tabs[index].get_path_to(_tabs[index - 1])
		_tabs[index].focus_neighbor_right = _tabs[index].get_path_to(_tabs[(index + 1) % _tabs.size()])
		# There may be a second row, but only a turned page moves the focus.
		_tabs[index].focus_neighbor_top = ^"."
		_tabs[index].focus_neighbor_bottom = ^"."

	_book = PanelContainer.new()
	_book.theme_type_variation = &"JournalCover"
	_book.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_book.gui_input.connect(_on_book_input)
	_desk.add_child(_book)
	_pages = BoxContainer.new()
	_pages.add_theme_constant_override("separation", 0)
	_pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book.add_child(_pages)
	_left = _build_page(&"JournalPageLeft", 6)
	_right = _build_page(&"JournalPageRight", 3)
	_leaf = InventoryScreen.make_picture(preload("res://assets/gen/journal_leaf_fern.png"))
	_desk.add_child(_leaf)
	# A tap anywhere on a page turns it. These only show it.
	for texture: Texture2D in [preload("res://assets/gen/journal_previous.png"), preload("res://assets/gen/journal_next.png")]:
		_arrows.append(InventoryScreen.make_picture(texture))
		_desk.add_child(_arrows.back())
	_turning = PanelContainer.new()
	_turning.theme_type_variation = &"JournalPageTurning"
	_turning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_turning.hide()
	_desk.add_child(_turning)
	_build_footer()
	Upright.follow(self, _arrange)
	resized.connect(_fit_tabs)
	_ask = AskPage.new()
	_ask.closed.connect(func() -> void: _tabs[_page].grab_focus())
	add_child(_ask)


## A finger needs larger tabs than a mouse, and how they lie depends on the window.
func _fit_tabs() -> void:
	if _finger == 0.0 and FingerSize.least(self) == 0.0:
		return
	_arrange(Upright.is_upright(size))
	if is_visible_in_tree():
		_show_page()


## Where the tabs lie on the desk when each is as large as a finger needs: upright in as many
## rows as that takes, and otherwise in the free room on both sides of the book. Nothing
## where the usual ones are large enough or the window has no room.
func _places_for_finger(upright: bool) -> Array[Rect2]:
	var places: Array[Rect2] = []
	_finger = FingerSize.least(self)
	if _finger <= minf(_usual_tab.x, _usual_tab.y):
		return places
	var step := _finger + FINGER_GAP
	var count := _tabs.size()
	var tab := Vector2.ONE * _finger
	if upright:
		var in_a_row := clampi(floori((size.x - 2 * FINGER_MARGIN + FINGER_GAP) / step), 1, count)
		var rows := ceili(float(count) / in_a_row)
		if UPRIGHT_TABS.position.y + rows * step - UPRIGHT_BOOK.position.y > size.y - UPRIGHT_DESK.y:
			return places
		var left := (UPRIGHT_DESK.x - in_a_row * step + FINGER_GAP) / 2.0
		for index in count:
			places.append(Rect2(Vector2(left + index % in_a_row * step, UPRIGHT_TABS.position.y + floori(float(index) / in_a_row) * step), tab))
		return places
	var beside := (size.x - BOOK.size.x) / 2.0 - FINGER_MARGIN
	var columns := floori(beside / step)
	var on_left := ceili(count / 2.0)
	if columns == 0 or ceili(float(on_left) / columns) * step > size.y - BOOK.position.y:
		return places
	for index in count:
		var is_left := index < on_left
		var place := index if is_left else index - on_left
		var edge := BOOK.position.x - columns * step if is_left else BOOK.end.x + FINGER_GAP
		places.append(Rect2(Vector2(edge + place % columns * step, BOOK.position.y + floori(float(place) / columns) * step), tab))
	return places


func _arrange(upright: bool) -> void:
	_desk_size = UPRIGHT_DESK if upright else DESK
	_desk.offset_left = -_desk_size.x / 2.0
	_desk.offset_right = _desk_size.x / 2.0
	var tabs := UPRIGHT_TABS if upright else TABS
	var for_finger := _places_for_finger(upright)
	_tab_size = _usual_tab if for_finger.is_empty() else for_finger[0].size
	var step := _tab_size.x + TAB_GAP
	var in_a_row := ceili(_tabs.size() / 2.0) if upright else _tabs.size()
	for index in _tabs.size():
		var place := Vector2((index % in_a_row) * step, floorf(float(index) / in_a_row) * UPRIGHT_ROW)
		_put(_tabs[index], Rect2(tabs.position + place, _tab_size) if for_finger.is_empty() else for_finger[index])
		for picture: Control in _tabs[index].get_children():
			picture.position.x = _middle_of_tab(picture)
	_book_place = UPRIGHT_BOOK if upright else BOOK
	if upright and not for_finger.is_empty():
		# The rows of tabs push its upper edge down.
		_book_place = _book_place.grow_side(SIDE_TOP, _book_place.position.y - for_finger[-1].end.y - FINGER_GAP)
	_put(_book, _book_place, true)
	_pages.vertical = upright
	var width := _book_place.size.x - 2 * COVER
	for page: Control in _pages.get_children():
		page.custom_minimum_size.x = width if upright else width / 2.0
	if _above_arrows != null:
		_share_height()
	var edge := _book_place.end.x - COVER if upright else _book_place.get_center().x
	_put(_leaf, Rect2(Vector2(edge - LEAF.x, _book_place.position.y + LEAF.y), _leaf.custom_minimum_size))
	for index in _arrows.size():
		var left := _book_place.position.x + ARROW.x if index == 0 else _book_place.end.x - ARROW_NEXT
		_put(_arrows[index], Rect2(Vector2(left, _book_place.end.y - ARROW.y), _arrows[index].custom_minimum_size), true, true)
	_put(_turning, Rect2(_book_place.position + Vector2(0, COVER), Vector2(TURN_WIDTH, _book_place.size.y - 2 * COVER)), true)
	_status.reparent(_status_strap if upright else _footer_row, false)
	if not upright:
		_footer_row.move_child(_status, 0)
	_status_strap.visible = upright
	_put(_status_strap, UPRIGHT_STATUS, true, true)
	_put(_footer, UPRIGHT_FOOTER if upright else FOOTER, true, true)


## On the desk. Its bottom edge, and its top one too, may go down with that of the window.
func _put(control: Control, place: Rect2, bottom_moves := false, top_moves := false) -> void:
	control.anchor_top = 1.0 if top_moves else 0.0
	control.anchor_bottom = 1.0 if bottom_moves else 0.0
	control.offset_left = place.position.x
	control.offset_right = place.end.x
	control.offset_top = place.position.y - _desk_size.y * control.anchor_top
	control.offset_bottom = place.end.y - _desk_size.y * control.anchor_bottom


func _build_tab(index: int) -> Button:
	var tab := Button.new()
	tab.theme_type_variation = &"JournalTabEmpty"
	tab.clip_contents = true
	tab.gui_input.connect(_on_tab_input)
	tab.pressed.connect(turn_to.bind(index))
	_desk.add_child(tab)
	if index == _places_page():
		_add_tab_picture(tab, InventoryScreen.make_picture(preload("res://assets/gen/journal_places.png")))
	elif index == _old_ones_page():
		_add_tab_picture(tab, InventoryScreen.make_picture(preload("res://assets/gen/journal_old_ones.png")))
	elif index == _decisions_page():
		_add_tab_picture(tab, InventoryScreen.make_picture(preload("res://assets/gen/item_field_journal.png")))
	elif index == _neighbors_page():
		_add_tab_picture(tab, InventoryScreen.make_picture(preload("res://assets/gen/journal_neighbors.png")))
	elif index == _spirits_page():
		_add_tab_picture(tab, InventoryScreen.make_picture(preload("res://assets/gen/spirits/grave_paw.png")))
	return tab


func _add_tab_picture(tab: Button, picture: TextureRect) -> void:
	picture.size = picture.custom_minimum_size
	picture.position = Vector2(_middle_of_tab(picture), 15)
	tab.add_child(picture)


func _middle_of_tab(picture: Control) -> float:
	return floorf((_tab_size.x - picture.size.x) / 2.0)


## Without its empty margins. Pixel art keeps its size, larger art fills the room.
## For a tab only its face, or the top of it, where most have their head.
func _picture_of(species: CreatureDefinition, room: Vector2, for_tab := false, show_face := false) -> TextureRect:
	var texture := species.battle_texture
	var used := Rect2(texture.get_image().get_used_rect())
	var is_large := _is_large(species)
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


static func _is_large(species: CreatureDefinition) -> bool:
	return species.battle_texture.get_height() > VisibleCreature.LARGEST_PIXEL_ART


## Nothing but a dark shape until it is seen.
func _cover(picture: TextureRect, is_covered: bool) -> void:
	picture.material = null
	if is_covered:
		var material_value := ShaderMaterial.new()
		material_value.shader = UNSEEN
		picture.material = material_value


func _build_page(look: StringName, gap: int) -> VBoxContainer:
	var page := PanelContainer.new()
	page.theme_type_variation = look
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pages.add_child(page)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", gap)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(column)
	return column


func _build_footer() -> void:
	_footer = PanelContainer.new()
	_footer.theme_type_variation = &"FooterStrap"
	_desk.add_child(_footer)
	_status_strap = PanelContainer.new()
	_status_strap.theme_type_variation = &"FooterStrap"
	_desk.add_child(_status_strap)
	_footer_row = HBoxContainer.new()
	_footer_row.add_theme_constant_override("separation", 18)
	_footer_row.alignment = BoxContainer.ALIGNMENT_END
	_footer.add_child(_footer_row)
	_status = InventoryScreen.make_label(&"Label")
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_footer_row.add_child(_status)
	var hints := PromptLabel.new()
	hints.theme_type_variation = &"BrassLabel"
	hints.show_prompt("{page_previous} / {page_next}  TURN THE PAGE", "", "TAP OR SWIPE  TURN THE PAGE")
	hints.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_footer_row.add_child(hints)
	# For the mouse and touch.
	_back = FingerButton.new()
	_back.custom_minimum_size = Vector2(160, 48)
	_back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_back.focus_mode = Control.FOCUS_NONE
	_back.pressed.connect(close_requested.emit)
	_footer_row.add_child(_back)
	_ask_button = FingerButton.new()
	_ask_button.custom_minimum_size = Vector2(132, 48)
	_ask_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ask_button.focus_mode = Control.FOCUS_NONE
	_ask_button.pressed.connect(_open_ask)
	_footer_row.add_child(_ask_button)
	_footer_row.move_child(_ask_button, _back.get_index())
	add_to_group(Prompts.GROUP)
	refresh_prompts()


func refresh_prompts() -> void:
	_fit_tabs()
	_back.text = Prompts.fill("{ui_cancel}  BACK", "", "BACK")
	_ask_button.text = Prompts.fill("{interact}  ASK", "", "ASK")


func _add(parent: Control, look: StringName, text: String) -> Label:
	var label := InventoryScreen.make_label(look)
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label


## `beside` is a short line at the right of it.
func _add_heading(sign_name: String, text: String, beside := "") -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right.add_child(row)
	row.add_child(InventoryScreen.make_picture(load("res://assets/gen/%s.png" % sign_name)))
	var heading := InventoryScreen.make_label(&"LargeInkLabel")
	heading.text = text
	row.add_child(heading)
	if not beside.is_empty():
		var words := InventoryScreen.make_label(&"InkLabel")
		words.text = beside
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(words)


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
