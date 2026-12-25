class_name PartyScreen
extends Control
## The party, and everything about it that can be changed outside battle: who
## leads, moves, names and cosmetics. At the sanctuary it shows the friends who
## live there instead of the details.
##
## The party stands on the left, and the familiar on its own card above the right
## side: it has a name and an outfit, but no moves and no place. The right side shows the details of the chosen
## friend, or a list to pick from. Every change goes through the session and is
## saved at once.

signal close_requested
## The player picked who wears an item from the satchel; empty when nobody.
signal wearer_chosen(message: String)

enum Mode { DETAILS, ORDER, TEND, MOVES, MOVE_CHOICE, OUTFIT, OUTFIT_CHOICE, WEARER, SANCTUARY }

const BADGE: Texture2D = preload("res://assets/gen/party_badge.png")
const ROW_HEIGHT := 60
const PICTURE_ROW_HEIGHT := 84
const ROW_GAP := 6
## Two accessories, and a part of a third to show that the list goes on.
const ACCESSORIES_SEEN := 2.2
const HINTS := "{move}  MOVE    {interact}  CHOOSE    {ui_cancel}  BACK"
const COLUMNS := 2
## What the familiar has learned: there is room for eight things, upright for nine.
const SKILL_COLUMNS := 2
const SKILL_COLUMNS_UPRIGHT := 3
const SKILL_HEIGHT := 42
const ACTION_HEIGHT := 51
## Where the name starts, after the sign.
const SKILL_WORDS := 48
const POINTS: Array[StringName] = [&"head", &"neck"]
const WALK_SIDES: Dictionary[StringName, Side] = {
	&"move_left": SIDE_LEFT, &"move_right": SIDE_RIGHT, &"move_up": SIDE_TOP, &"move_down": SIDE_BOTTOM,
}
## In `_selected` when the familiar's card is chosen.
const FAMILIAR := -1
const ABOUT_FAMILIAR := (
	"A small, long-eared spirit, grey with soot. It goes wherever you go,"
	+ " takes no place in the party and never battles."
)
const CANNOT_LEAVE := "Someone who can battle must stay in your party."

var session: GameSession
var dialogue: DialogueBox

var _mode := Mode.DETAILS
## Place of the friend that the details, the lists and the actions are about, or
## FAMILIAR.
var _selected := 0
## The move or attachment point being changed.
var _slot := 0
## The accessory from the satchel that looks for a wearer.
var _item: InventoryItemDefinition
## The first of two cards that change places, or null.
var _picked: PartyCard

var _margin: MarginContainer
var _page: VBoxContainer
var _top: BoxContainer
var _body: BoxContainer
var _title: Label
var _count: Label
var _status: Label
var _hints: PromptLabel
var _footer: BoxContainer
var _second_footer: BoxContainer
var _cards: Array[PartyCard] = []
var _familiar_card: FamiliarCard
var _side: VBoxContainer
## What can be picked on the right side, from the top.
var _rows: Array[Button] = []
var _note: Label
## The chosen one stands large above the words on the paper: upright, and wherever it is
## about an outfit. Null in the other lists.
var _likeness: LargePortrait
## Free room below the words about the familiar when they stand beside the party.
var _space: Control
## What the familiar has learned, and the words about the chosen one. Null for a friend.
var _skills: GridContainer
var _skill_words: Label
## Stays chosen while the screen is drawn anew.
var _skill := &""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_interface()
	Upright.follow(self, _arrange)
	resized.connect(_show_hints)
	hide()


func open_party() -> void:
	_open(Mode.DETAILS, "PARTY", "Choose a friend.")


func open_sanctuary() -> void:
	_open(Mode.SANCTUARY, "SANCTUARY", "Choose two to change places, or one and a free place.")


## Ask who wears an accessory from the satchel.
func open_wearer(item: InventoryItemDefinition) -> void:
	_item = item
	_open(Mode.WEARER, "PARTY", "Who wears the %s?" % item.display_name)


func _open(mode: Mode, title: String, message: String) -> void:
	_title.text = title
	_status.text = message
	_selected = 0
	show()
	_show_mode(mode)
	_cards[0].grab_focus()


# --- Input --------------------------------------------------------------------


## The arrow keys, the stick, Enter and A already work on buttons. This adds the
## keys that walk and interact in the world, and the way back.
func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or dialogue.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		_go_back()
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey:
		return
	var focused := get_viewport().gui_get_focus_owner() as Button
	if focused == null:
		return
	if event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		focused.pressed.emit()
		return
	for action in WALK_SIDES:
		if event.is_action_pressed(action, true):
			var next := focused.find_valid_focus_neighbor(WALK_SIDES[action])
			if next != null:
				next.grab_focus()
			get_viewport().set_input_as_handled()
			return


func _go_back() -> void:
	match _mode:
		Mode.MOVE_CHOICE:
			_show_mode(Mode.MOVES)
			_rows[_slot].grab_focus()
		Mode.OUTFIT_CHOICE:
			_show_mode(Mode.OUTFIT)
			_rows[_slot].grab_focus()
		Mode.MOVES, Mode.OUTFIT:
			_show_actions("MOVES" if _mode == Mode.MOVES else "OUTFIT")
		Mode.ORDER, Mode.TEND:
			var action := "ORDER" if _mode == Mode.ORDER else "TEND"
			_selected = _picked.place
			_show_actions(action)
		Mode.WEARER:
			wearer_chosen.emit("")
		Mode.SANCTUARY when _picked != null:
			_pick(null)
		Mode.DETAILS when not _selected_card().has_focus():
			_selected_card().grab_focus()
		_:
			close_requested.emit()


# --- What is shown ------------------------------------------------------------


func _show_mode(mode: Mode) -> void:
	_mode = mode
	_picked = null
	_show_party()
	_fold_free_places()
	_clear_side()
	match mode:
		Mode.MOVES:
			_list_move_slots()
		Mode.MOVE_CHOICE:
			_list_known_moves()
		Mode.OUTFIT:
			_list_points()
		Mode.OUTFIT_CHOICE:
			_list_accessories()
		Mode.SANCTUARY:
			_show_sanctuary()
		_:
			_show_details()


func _show_party() -> void:
	_count.text = "%d / %d FRIENDS" % [session.party.size(), GameSession.MAX_PARTY_SIZE]
	# While a list is open the focus stays in it. A tap on a card leaves the list.
	var in_list := _mode in [Mode.MOVES, Mode.MOVE_CHOICE, Mode.OUTFIT, Mode.OUTFIT_CHOICE]
	for card in _cards:
		var creature := session.party[card.place] if card.place < session.party.size() else null
		card.show_creature(creature, _tag_for(card, creature))
		card.disabled = creature == null and _mode != Mode.SANCTUARY
		card.focus_mode = Control.FOCUS_NONE if in_list or card.disabled else Control.FOCUS_ALL
		card.set_marked(card == _picked or (_mode != Mode.SANCTUARY and card.place == _selected))
	_familiar_card.show_familiar(session.familiar)
	_familiar_card.disabled = _mode in [Mode.ORDER, Mode.TEND, Mode.SANCTUARY]
	_familiar_card.focus_mode = Control.FOCUS_NONE if in_list or _familiar_card.disabled else Control.FOCUS_ALL
	InventoryScreen.mark(_familiar_card, _mode != Mode.SANCTUARY and _selected == FAMILIAR)


## Upright the chosen friend needs the room of the rows where nobody is. At the sanctuary a
## free place can be chosen.
func _fold_free_places() -> void:
	var places := _cards.size()
	if Upright.is_upright(size) and _mode != Mode.SANCTUARY:
		places = ceili(session.party.size() / float(COLUMNS)) * COLUMNS
	for card in _cards:
		card.visible = card.place < maxi(places, COLUMNS)


func _tag_for(card: PartyCard, creature: CreatureInstance) -> String:
	if card == _picked:
		return "TENDS" if _mode == Mode.TEND else "MOVING"
	if creature == null or card.in_sanctuary:
		return ""
	return "LEAD" if card.place == 0 else str(card.place + 1)


func _clear_side() -> void:
	_rows.clear()
	_note = null
	_likeness = null
	_space = null
	_skills = null
	_cards[1].focus_neighbor_right = NodePath()
	_familiar_card.focus_neighbor_bottom = _familiar_card.get_path_to(_cards[1])
	for child in _side.get_children():
		_side.remove_child(child)
		child.queue_free()


## Only for what the familiar does not have.
func _creature() -> CreatureInstance:
	return session.party[_selected]


func _wearer() -> Wearer:
	return session.familiar if _selected == FAMILIAR else session.party[_selected]


func _selected_card() -> Button:
	return _familiar_card if _selected == FAMILIAR else _cards[_selected]


func _show_details() -> void:
	if _selected == FAMILIAR:
		_show_familiar()
	else:
		_show_creature()
	if _mode == Mode.DETAILS:
		_add_actions()


func _show_familiar() -> void:
	_add_text(session.familiar.called(), &"LargeLabel")
	_add_note(ABOUT_FAMILIAR)
	_add_likeness()
	# The journal tells who taught it.
	var learned := ContentCatalog.adaptations().filter(
		func(adaptation: AdaptationDefinition) -> bool: return session.world_state.get_fact(adaptation.fact())
	)
	if not learned.is_empty():
		_add_skills(learned)
	_space = Control.new()
	_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side.add_child(_space)
	_place_likeness()


## A sign and a name for each thing it has learned, and in words only what the chosen one is
## good for, because there will be more of them.
func _add_skills(learned: Array) -> void:
	_add_text("Learned", &"BrassLabel")
	_skills = GridContainer.new()
	_skills.add_theme_constant_override("h_separation", 6)
	_skills.add_theme_constant_override("v_separation", 4)
	_side.add_child(_skills)
	_place_skills()
	_skill_words = _add_text("", &"Label")
	for adaptation: AdaptationDefinition in learned:
		var button := Button.new()
		button.name = String(adaptation.id).to_pascal_case()
		button.theme_type_variation = &"CardButton"
		button.text = adaptation.display_name
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = FingerSize.least(self, SKILL_HEIGHT)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_entered.connect(_choose_skill.bind(button, adaptation))
		button.pressed.connect(_choose_skill.bind(button, adaptation))
		_skills.add_child(button)
		button.add_child(InventoryScreen.make_button_picture(adaptation.sign_picture(), 6))
		InventoryScreen.move_text(button, SKILL_WORDS)
		# Beside it is a friend, and that would change what is shown here.
		button.focus_neighbor_left = button.get_path_to(_familiar_card)
		if _skill == adaptation.id or _skills.get_child_count() == 1:
			_choose_skill(button, adaptation)


func _choose_skill(button: Button, adaptation: AdaptationDefinition) -> void:
	_skill = adaptation.id
	_skill_words.text = "%s: %s" % [adaptation.display_name, adaptation.description]
	for other: Button in _skills.get_children():
		InventoryScreen.mark(other, other == button)
		InventoryScreen.move_text(other, SKILL_WORDS)


## Upright the side is wider and has less height. On a phone that lies on its side it is wide
## as well, and there the signs are twice as high for a finger.
func _place_skills() -> void:
	var is_for_finger := FingerSize.least(self, SKILL_HEIGHT) > SKILL_HEIGHT * 1.5
	_skills.columns = SKILL_COLUMNS_UPRIGHT if Upright.is_upright(size) else SKILL_COLUMNS * (2 if is_for_finger else 1)


func _show_creature() -> void:
	var creature := _creature()
	var definition := creature.definition
	_add_text(creature.nickname, &"LargeLabel")
	var kinds := definition.affinities().map(
		func(id: StringName) -> String: return ContentCatalog.affinity(id).display_name
	)
	var facts := "%s   Level %d   %s" % [definition.species_name, creature.level, " and ".join(kinds)]
	if not creature.status.is_empty():
		facts += "   " + ContentCatalog.status(creature.status).display_name
	_add_text(facts, &"BrassLabel")
	_add_note(definition.species_text).size_flags_vertical = Control.SIZE_EXPAND_FILL
	_add_likeness()
	var creature_trait := ContentCatalog.creature_trait(definition.trait_id)
	if creature_trait != null:
		_add_text("Trait: " + creature_trait.display_name, &"BrassLabel")
		_add_text(creature_trait.description, &"Label")
	for move_id in creature.equipped_moves:
		var move := ContentCatalog.move(move_id)
		var line := _add_text(move.display_name, &"Label")
		var kind := InventoryScreen.make_label(&"BrassLabel")
		kind.text = _move_facts(move)
		kind.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(kind)


func _add_actions() -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	_side.add_child(line)
	var actions := [["ORDER", _start_order], ["MOVES", _open_moves], ["NAME", _rename], ["OUTFIT", _open_outfit]]
	# Only for a friend who has a healing move equipped.
	if _selected != FAMILIAR and Tending.move_of(_creature()) != null:
		actions.append(["TEND", _start_tending])
	for action: Array in actions.slice(2) if _selected == FAMILIAR else actions:
		var button := Button.new()
		button.text = action[0]
		button.custom_minimum_size.y = FingerSize.least(self, ACTION_HEIGHT)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(action[1])
		line.add_child(button)
		_rows.append(button)
	# Back to the friend the actions are about, not to the nearest card.
	for button in _rows:
		button.focus_neighbor_top = button.get_path_to(_selected_card())
	_rows[0].focus_neighbor_left = _rows[0].get_path_to(_selected_card())
	if _selected == FAMILIAR:
		var below: Button = _rows[0] if _skills == null else _skills.get_child(0)
		_familiar_card.focus_neighbor_bottom = _familiar_card.get_path_to(below)
		if _skills != null:
			for button in _rows:
				button.focus_neighbor_top = NodePath()
	else:
		# Not to the familiar, which is nearer.
		_cards[1].focus_neighbor_right = _cards[1].get_path_to(_rows[0])


func _show_actions(focused := "", message := "Choose what to change.") -> void:
	_show_mode(Mode.DETAILS)
	_status.text = message
	_rows[0].grab_focus()
	for button in _rows:
		if button.text == focused:
			button.grab_focus()


# --- Cards --------------------------------------------------------------------


func _on_card_focused(card: PartyCard) -> void:
	if not card.in_sanctuary and _mode != Mode.SANCTUARY:
		_select(card.place)


func _select(place: int) -> void:
	if place == _selected:
		return
	_selected = place
	for card in _cards:
		card.set_marked(card == _picked or card.place == _selected)
	InventoryScreen.mark(_familiar_card, _selected == FAMILIAR)
	_clear_side()
	_show_details()


func _on_card_pressed(card: PartyCard) -> void:
	match _mode:
		Mode.SANCTUARY:
			_pick(card)
		Mode.ORDER:
			_finish_order(card)
		Mode.TEND:
			_finish_tending(card)
		Mode.WEARER:
			_give_item(session.party[card.place])
		Mode.DETAILS:
			_select(card.place)
			_show_actions()
		_:
			_leave_list(card, card.place)


func _on_familiar_pressed() -> void:
	match _mode:
		Mode.WEARER:
			_give_item(session.familiar)
		Mode.DETAILS:
			_select(FAMILIAR)
			_show_actions()
		_:
			_leave_list(_familiar_card, FAMILIAR)


## A tap on a card while a list is open.
func _leave_list(card: Button, place: int) -> void:
	_selected = place
	_show_mode(Mode.DETAILS)
	card.grab_focus()


func _give_item(who: Wearer) -> void:
	var message := _change_accessory(who, _item)
	if not message.is_empty():
		wearer_chosen.emit(message)


func _start_order() -> void:
	if session.party.size() < 2:
		_status.text = "%s travels alone." % _creature().nickname
		return
	var card := _cards[_selected]
	_show_mode(Mode.ORDER)
	_picked = card
	_show_party()
	_status.text = "Who changes places with %s?" % _creature().nickname
	card.grab_focus()


func _finish_order(card: PartyCard) -> void:
	var from := _picked.place
	if card.place != from:
		session.swap_places(from, card.place)
		session.save()
	_status.text = "%s leads your party." % session.party[0].nickname
	_selected = card.place
	_show_mode(Mode.DETAILS)
	card.grab_focus()


func _start_tending() -> void:
	var healer := _creature()
	if not Tending.can_tend(healer):
		var reason := "%s has fainted and needs rest." if healer.is_fainted() else "%s has tended and needs rest first."
		_status.text = reason % healer.nickname
		return
	var card := _cards[_selected]
	_show_mode(Mode.TEND)
	_picked = card
	_show_party()
	_status.text = "Whom does %s tend with %s?" % [healer.nickname, Tending.move_of(healer).display_name]
	card.grab_focus()


func _finish_tending(card: PartyCard) -> void:
	var healer := _picked.creature
	var patient := card.creature
	var restored := session.tend(_picked.place, card.place)
	if restored < 0:
		var reason := "%s has fainted. Only rest helps now." if patient.is_fainted() else "%s needs no tending."
		_status.text = reason % patient.nickname
		return
	session.save()
	_selected = _picked.place
	var whom := "itself" if patient == healer else patient.nickname
	var outcome := "%d HP restored." % restored if restored > 0 else "the status is gone."
	_show_actions("TEND", "%s tends %s: %s" % [healer.nickname, whom, outcome])


func _rename() -> void:
	if _selected == FAMILIAR:
		var familiar := session.familiar
		familiar.rename(await dialogue.ask("What will you call your familiar?", familiar.called()))
	else:
		var creature := _creature()
		creature.nickname = await dialogue.ask(
			"What will you call your %s?" % creature.definition.species_name, creature.nickname
		)
	session.save()
	_show_actions("NAME", "%s likes the name." % _wearer().called())


# --- Moves --------------------------------------------------------------------


func _open_moves() -> void:
	_status.text = "Three techniques and one Instinct. Which one changes?"
	_show_mode(Mode.MOVES)
	_rows[0].grab_focus()


## Techniques first, then free places, then the Instinct.
func _list_move_slots() -> void:
	_add_text("%s's moves" % _creature().nickname, &"LargeLabel")
	var list := _add_list()
	for slot in CreatureInstance.MAX_TECHNIQUES + 1:
		var move := _move_in_slot(slot)
		if move == null:
			_add_row(list, "Free place", null, "", "One more technique fits here.", _choose_move.bind(slot))
		else:
			_add_move_row(list, move, _choose_move.bind(slot))
	_add_list_note()


func _move_in_slot(slot: int) -> MoveDefinition:
	var equipped := _creature().equipped_moves
	if slot == CreatureInstance.MAX_TECHNIQUES:
		return ContentCatalog.move(equipped[-1])
	return ContentCatalog.move(equipped[slot]) if slot < equipped.size() - 1 else null


func _other_moves(slot: int) -> Array[StringName]:
	var creature := _creature()
	return creature.known_moves.filter(func(id: StringName) -> bool:
		var is_right_kind := ContentCatalog.move(id).is_instinct == (slot == CreatureInstance.MAX_TECHNIQUES)
		return is_right_kind and not creature.equipped_moves.has(id)
	)


func _choose_move(slot: int) -> void:
	_slot = slot
	if _other_moves(slot).is_empty():
		var kind := "Instinct" if slot == CreatureInstance.MAX_TECHNIQUES else "technique"
		_status.text = "%s knows no other %s yet." % [_creature().nickname, kind]
		return
	_show_mode(Mode.MOVE_CHOICE)
	_rows[0].grab_focus()


func _list_known_moves() -> void:
	var move := _move_in_slot(_slot)
	_add_text("Instead of %s" % move.display_name if move != null else "One more technique", &"LargeLabel")
	var list := _add_list()
	for id in _other_moves(_slot):
		_add_move_row(list, ContentCatalog.move(id), _equip.bind(id))
	_add_list_note()


func _equip(move_id: StringName) -> void:
	var creature := _creature()
	var moves := creature.equipped_moves.duplicate()
	if _slot == CreatureInstance.MAX_TECHNIQUES:
		moves[-1] = move_id
	elif _slot < moves.size() - 1:
		moves[_slot] = move_id
	else:
		_slot = moves.size() - 1
		moves.insert(_slot, move_id)
	if creature.equip(moves):
		session.save()
		_status.text = "%s is ready to use %s." % [creature.nickname, ContentCatalog.move(move_id).display_name]
	_go_back()


# --- Cosmetics ----------------------------------------------------------------


func _open_outfit() -> void:
	if not POINTS.any(_wearer().has_place):
		_status.text = "%s has no good place for a hat or a collar." % _wearer().called()
		return
	_status.text = "For looks only. It changes nothing in battle."
	_show_mode(Mode.OUTFIT)
	_rows[0].grab_focus()


func _list_points() -> void:
	_add_text("%s's outfit" % _wearer().called(), &"LargeLabel")
	var list := _add_list()
	for index in POINTS.size():
		var item := _worn_item(POINTS[index])
		var part := String(POINTS[index]).capitalize()
		if item == null:
			_add_row(list, "Nothing", null, part, "Nothing is worn here.", _choose_accessory.bind(index))
		else:
			_add_row(list, item.display_name, InventoryScreen.item_icon(item.id), part, item.description, _choose_accessory.bind(index))
	_add_list_note()
	_give_room_to_likeness(list)


func _worn_item(point: StringName) -> InventoryItemDefinition:
	return ContentCatalog.item(_wearer().cosmetics.get(point, &""))


func _choose_accessory(point_index: int) -> void:
	_slot = point_index
	if _owned_accessories().is_empty():
		_status.text = "Your satchel holds nothing for the %s." % POINTS[_slot]
		return
	_show_mode(Mode.OUTFIT_CHOICE)
	_rows[0].grab_focus()


func _owned_accessories() -> Array[InventoryItemDefinition]:
	var result: Array[InventoryItemDefinition] = []
	for entry in session.inventory.entries_for_category(InventoryItemDefinition.Category.COSMETICS):
		if AttachmentPoints.accessory_point(entry.definition.id) == POINTS[_slot]:
			result.append(entry.definition)
	return result


func _list_accessories() -> void:
	_add_text("For the %s" % POINTS[_slot], &"LargeLabel")
	var list := _add_list()
	for item in _owned_accessories():
		# With a free one in the satchel nobody has to give it up, so nobody is named.
		var gives := session.giving_up(_wearer(), item.id)
		var tag := "Take off" if session.wearers_of(item.id).has(_wearer()) else ("" if gives == null else "On " + gives.called())
		_add_row(list, item.display_name, InventoryScreen.item_icon(item.id), tag, item.description, _wear.bind(item))
		_rows[-1].focus_entered.connect(_try_on.bind(item))
	_add_list_note()
	_give_room_to_likeness(list)


## Only in the picture.
func _try_on(item: InventoryItemDefinition) -> void:
	var worn := _wearer().cosmetics.duplicate()
	worn[POINTS[_slot]] = item.id
	_show_likeness(worn)


## The list is as high as it must be, and the friend stands large in the rest.
func _give_room_to_likeness(list: Control) -> void:
	var scroll := list.get_parent() as ScrollContainer
	scroll.size_flags_vertical = Control.SIZE_FILL
	scroll.custom_minimum_size.y = minf(
		list.get_combined_minimum_size().y, floorf(ACCESSORIES_SEEN * PICTURE_ROW_HEIGHT) + 2 * ROW_GAP
	)
	_note.get_parent_control().size_flags_vertical = Control.SIZE_EXPAND_FILL
	_add_likeness()


func _wear(item: InventoryItemDefinition) -> void:
	_change_accessory(_wearer(), item)
	_go_back()


## Put it on, or take it off if they already wear it. Returns what happened, or
## nothing if they cannot wear it.
func _change_accessory(who: Wearer, item: InventoryItemDefinition) -> String:
	var wearer := session.giving_up(who, item.id)
	var message := ""
	if session.wearers_of(item.id).has(who):
		session.undress(who, AttachmentPoints.accessory_point(item.id))
		message = "%s takes off the %s." % [who.called(), item.display_name]
	elif session.dress(who, item.id):
		message = "%s now wears the %s." % [who.called(), item.display_name]
		if wearer != null:
			message += " %s gave it up." % wearer.called()
	else:
		_status.text = "%s has no good place for the %s." % [who.called(), item.display_name]
		return ""
	session.save()
	_status.text = message
	return message


# --- Sanctuary ----------------------------------------------------------------


func _show_sanctuary() -> void:
	_add_text("Living here: %d" % session.sanctuary.size(), &"LargeLabel")
	var list := _add_list()
	for place in session.sanctuary.size() + 1:
		var card := PartyCard.new(place, true)
		card.show_creature(session.sanctuary[place] if place < session.sanctuary.size() else null)
		card.pressed.connect(_on_card_pressed.bind(card))
		list.add_child(card)
		_rows.append(card)


## The first card waits for the second. Two cards of the party just change
## places; two of the sanctuary mean that the player chose again.
func _pick(card: PartyCard) -> void:
	var first := _picked
	if first != null and card != null and first != card:
		if first.in_sanctuary != card.in_sanctuary:
			_exchange(first if card.in_sanctuary else card, card if card.in_sanctuary else first)
			return
		if not card.in_sanctuary and first.creature != null and card.creature != null:
			session.swap_places(first.place, card.place)
			session.save()
			_status.text = "%s leads your party." % session.party[0].nickname
			_show_mode(Mode.SANCTUARY)
			card.grab_focus()
			return
	_picked = null if first == card else card
	for row: PartyCard in _rows:
		row.set_marked(row == _picked)
	_show_party()
	if _picked == null:
		_status.text = "Choose two to change places, or one and a free place."
	elif _picked.creature == null:
		_status.text = "Who takes the free place?"
	else:
		_status.text = "Where does %s go?" % _picked.creature.nickname


func _exchange(member: PartyCard, friend: PartyCard) -> void:
	var staying := member.creature
	var coming := friend.creature
	var focused := get_viewport().gui_get_focus_owner() as PartyCard
	var message := "Both places are free."
	if staying != null or coming != null:
		if session.exchange(member.place, friend.place):
			session.save()
			message = ""
			if coming != null:
				message = "%s comes with you. " % coming.nickname
			if staying != null:
				message += "%s stays here and rests." % staying.nickname
		else:
			message = CANNOT_LEAVE
	_show_mode(Mode.SANCTUARY)
	_status.text = message
	# The cards of the sanctuary are new, so find the same place again.
	if focused != null and focused.in_sanctuary:
		_rows[mini(focused.place, _rows.size() - 1)].grab_focus()
	elif focused != null:
		focused.grab_focus()


# --- Building -----------------------------------------------------------------


func _build_interface() -> void:
	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = InventoryScreen.IRON
	add_child(background)
	var margin := MarginContainer.new()
	_margin = margin
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(margin)
	var page := VBoxContainer.new()
	_page = page
	margin.add_child(page)

	var top := BoxContainer.new()
	_top = top
	page.add_child(top)
	var header := _add_strap(top, &"HeaderStrap", 72)
	header.get_parent_control().custom_minimum_size.x = 660
	header.add_child(InventoryScreen.make_picture(BADGE))
	_title = _add_strap_label(header, &"TitleLabel")
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count = _add_strap_label(header, &"BrassLabel")
	_familiar_card = FamiliarCard.new()
	_familiar_card.focus_entered.connect(_select.bind(FAMILIAR))
	_familiar_card.pressed.connect(_on_familiar_pressed)
	_familiar_card.custom_minimum_size.y = 72
	top.add_child(_familiar_card)

	var body := BoxContainer.new()
	_body = body
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(body)
	var party := PanelContainer.new()
	party.custom_minimum_size.x = 660
	party.theme_type_variation = &"LeatherFrame"
	body.add_child(party)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	party.add_child(grid)
	for place in GameSession.MAX_PARTY_SIZE:
		var card := PartyCard.new(place)
		card.focus_entered.connect(_on_card_focused.bind(card))
		card.pressed.connect(_on_card_pressed.bind(card))
		_cards.append(card)
		grid.add_child(card)
	for card: PartyCard in _cards.slice(0, 2):
		card.focus_neighbor_top = card.get_path_to(_familiar_card)
	_familiar_card.focus_neighbor_left = _familiar_card.get_path_to(_cards[1])

	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.theme_type_variation = &"GreenFrame"
	body.add_child(right)
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 4)
	right.add_child(_side)

	_footer = _add_strap(page, &"FooterStrap", 54)
	_status = _add_strap_label(_footer, &"Label")
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_hints = PromptLabel.new()
	_hints.theme_type_variation = &"BrassLabel"
	_hints.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hints.show_prompt(HINTS, "", "TAP  CHOOSE")
	_footer.add_child(_hints)
	_second_footer = _add_strap(page, &"FooterStrap", 54)


## Upright, the keys need a line of their own.
func _arrange(upright: bool) -> void:
	# Six cards above the friend who is chosen: there is no height to spare.
	for side: Array in [["left", 28, 28], ["top", 24, 12], ["right", 28, 28], ["bottom", 18, 8]]:
		_margin.add_theme_constant_override("margin_" + side[0], side[2 if upright else 1])
	for box: BoxContainer in [_page, _top, _body]:
		box.add_theme_constant_override("separation", 8 if upright else 14)
	_top.vertical = upright
	_body.vertical = upright
	_hints.reparent(_second_footer if upright else _footer, false)
	_show_hints()
	if session != null:
		_fold_free_places()
	if _skills != null:
		_place_skills()
	if _likeness != null:
		_place_likeness()


## In the lowest upright window the friend with the longest words needs that line, too. The
## pause menu names the keys as well.
func _show_hints() -> void:
	var has_room := size.y >= PixelView.UPRIGHT_LAYOUT.y + _second_footer.get_parent_control().size.y
	_second_footer.get_parent_control().visible = Upright.is_upright(size) and has_room


func _add_strap(parent: Control, look: StringName, height: int) -> HBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.y = height
	panel.theme_type_variation = look
	parent.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	return row


func _add_strap_label(parent: Control, look: StringName) -> Label:
	var label := InventoryScreen.make_label(look)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _add_text(text: String, look: StringName) -> Label:
	var label := InventoryScreen.make_label(look)
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side.add_child(label)
	return label


func _add_note(text: String) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size.y = 96
	frame.theme_type_variation = &"NoteFrame"
	_side.add_child(frame)
	_note = InventoryScreen.make_label(&"InkLabel")
	_note.text = text
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	frame.add_child(_note)
	return frame


## Above the words of the note, or beside them.
func _add_likeness() -> void:
	var frame := _note.get_parent_control()
	var column := BoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	frame.add_child(column)
	_likeness = LargePortrait.new()
	_likeness.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(_likeness)
	_note.reparent(column, false)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_show_likeness(_wearer().cosmetics)
	_place_likeness()
	# Also when the words get another width, and with it another height.
	column.sort_children.connect(_place_likeness)


func _show_likeness(worn: Dictionary) -> void:
	if _selected == FAMILIAR:
		_likeness.show_familiar(session.familiar, worn)
	else:
		_likeness.show_creature(_creature().definition, worn)


## Few words, about an outfit, stand beside the picture where it gets larger by that. And
## where the words leave no room for a picture, they have the paper for themselves.
func _place_likeness() -> void:
	var is_outfit := _mode in [Mode.OUTFIT, Mode.OUTFIT_CHOICE]
	var is_large := is_outfit or Upright.is_upright(size)
	var column := _likeness.get_parent() as BoxContainer
	if _space != null:
		_space.visible = not is_large
		column.get_parent_control().size_flags_vertical = Control.SIZE_EXPAND_FILL if is_large else Control.SIZE_FILL
	var above := _likeness.grain_in(column.size - Vector2(0, _note.get_combined_minimum_size().y))
	var beside := _likeness.grain_in(column.size / Vector2(2, 1)) if is_outfit else 0
	column.vertical = above >= beside
	_likeness.visible = is_large and maxi(above, beside) > 0
	_note.size_flags_vertical = Control.SIZE_FILL if _likeness.visible and column.vertical else Control.SIZE_EXPAND_FILL


func _add_list_note() -> void:
	_add_note("")


func _add_list() -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	_side.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", ROW_GAP)
	scroll.add_child(list)
	return list


func _add_move_row(list: Control, move: MoveDefinition, picked: Callable) -> void:
	_add_row(list, move.display_name, PartyCard.affinity_icon(move.affinity), _move_facts(move), move.description, picked)


func _move_facts(move: MoveDefinition) -> String:
	if move.is_instinct:
		return "Instinct"
	return "%s %d" % [ContentCatalog.affinity(move.affinity).display_name, move.power]


func _add_row(list: Control, text: String, icon: Texture2D, tag_text: String, note: String, picked: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.clip_text = true
	button.custom_minimum_size.y = ROW_HEIGHT if icon == null or icon.get_height() <= 16 else PICTURE_ROW_HEIGHT
	button.theme_type_variation = &"RowButton"
	if not tag_text.is_empty():
		var tag := InventoryScreen.make_tag()
		tag.text = tag_text
		button.add_child(tag)
	button.focus_entered.connect(func() -> void: _note.text = note)
	button.pressed.connect(picked)
	list.add_child(button)
	if icon != null:
		button.add_child(InventoryScreen.make_button_picture(icon, 9))
		InventoryScreen.move_text(button, 18 + icon.get_width() * InventoryScreen.PIXEL)
	_rows.append(button)
