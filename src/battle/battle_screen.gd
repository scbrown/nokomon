class_name BattleScreen
extends Control
## Shows a battle and asks the player what to do. BattleState decides everything:
## this only submits choices and plays the events back, one after the other.

signal _chosen(action: BattleAction)

const VIEW_SIZE := Vector2(640, 360)
const PLAYER := BattleState.PLAYER
const OPPONENT := BattleState.OPPONENT
const FEET: Array[Vector2] = [Vector2(170, 222), Vector2(462, 183)]
const CARDS: Array[Rect2] = [Rect2(26, 247, 200, 52), Rect2(26, 16, 186, 40)]
## The commands, or the events while they are played.
const ROW := Rect2(18, 305, 604, 47)
## Beside the player's card: what the opponent is about to do and what a command
## does. The lists cover it.
const HINT := Rect2(232, 247, 390, 52)
const LIST := Rect2(232, 206, 390, 146)
## Under the player's card while a list is open.
const BACK := Rect2(18, 305, 206, 47)
const BUBBLE := Vector2(28, 32)
## The one rival of the prototype. His picture shows who sends the creatures.
const RIVAL_NAME := "Corin Vale"
const RIVAL_PICTURE := "res://assets/gen/corin_portrait.png"
const RIVAL_FRAME := Rect2(516, 14, 106, 104)
const RIVAL_SECONDS := 0.25

## How long a line stays: this long, and longer for each letter.
const LINE_SECONDS := 0.45
const LETTER_SECONDS := 0.012
const HP_SECONDS := 0.45
## How much faster it goes while a confirm key, a mouse button or a finger is held.
const HURRY := 6.0
## The stick and the arrows move the focus by themselves.
const WALK_KEYS: Dictionary[StringName, Side] = {
	&"move_left": SIDE_LEFT, &"move_right": SIDE_RIGHT, &"move_up": SIDE_TOP, &"move_down": SIDE_BOTTOM,
}

var state: BattleState
## The player's creatures that have stood on the field in this battle.
var fought: Array[CreatureInstance] = []
## The opponents that have stood there.
var faced: Array[CreatureInstance] = []
## Card and creature of each side.
var cards: Array[BattleCard] = []
var actors: Array[BattleActor] = []
## The buttons the player can choose from now; empty while events are played.
var menu: Control

var _kind := BattleState.Kind.WILD
var _parties: Array[Array] = [[], []]
var _names: Array[String] = ["", ""]
var _satchel: InventoryModel
var _view: Control
var _backdrop: TextureRect
var _rival: NinePatchRect
var _message: NinePatchRect
var _hint: NinePatchRect
var _bubble: TextureRect
var _bubble_icon: TextureRect
## The event that is being played.
var _tween: Tween
## Reopens the commands from a list; empty when there is no way back.
var _go_back := Callable()


func _ready() -> void:
	_build()
	hide()


## In the middle of the window, with whole screen pixels for its own.
func _fit_view() -> void:
	var window := PixelView.window_size(get_viewport())
	var pixel := PixelView.battle_pixel(window, VIEW_SIZE)
	var drawn := PixelView.drawn_scale(get_viewport())
	_view.scale = Vector2.ONE * pixel / drawn
	_view.position = PixelView.on_screen_pixels((window - VIEW_SIZE * pixel) / 2 / drawn, get_viewport())
	for actor in actors:
		actor.view_pixel = pixel


## Play a whole battle and return its result, see BattleState.result(). Food for
## a wild creature is taken out of the satchel. `place` is where they stand, see
## ExplorationWorld.battle_place().
func fight(
	party: Array[CreatureInstance],
	opponents: Array[CreatureInstance],
	kind: BattleState.Kind,
	satchel: InventoryModel,
	place := &"forest"
) -> StringName:
	_kind = kind
	_parties = [party.duplicate(), opponents.duplicate()]
	_satchel = satchel
	fought.clear()
	faced.clear()
	for side in [PLAYER, OPPONENT]:
		cards[side].hide()
		actors[side].hide()
	_close_menu()
	_message.hide()
	_rival.hide()
	_backdrop.texture = BattleArt.texture("backdrop_" + place)
	show()
	_fit_view()
	state = BattleState.create(party, opponents, kind)
	if kind == BattleState.Kind.RIVAL:
		await _introduce_rival()
	await _play(state.opening_events(), "")
	_dismiss_rival()
	while state.result().is_empty():
		if state.needs_replacement():
			_open_replacements()
			var next: BattleAction = await _chosen
			_close_menu()
			await _play(state.replace_fainted(next.party_index), "")
			continue
		_open_commands()
		var action: BattleAction = await _chosen
		_close_menu()
		var treat := treat_to_offer()
		if action.kind == BattleAction.Kind.OFFER:
			_satchel.remove_item(treat.id)
		await _play(state.submit(action), treat.display_name if treat != null else "")
	hide()
	return state.result()


## The first food in the satchel, or null. Which one it is makes no difference.
func treat_to_offer() -> InventoryItemDefinition:
	var treats := _satchel.entries_for_category(InventoryItemDefinition.Category.TREATS)
	return treats[0].definition if not treats.is_empty() else null


# --- Playing events back ---


func _play(events: Array[BattleEvent], treat: String) -> void:
	_message.show()
	for event in events:
		_tween = create_tween()
		_show_event(event, _tween)
		var creature: CreatureInstance = _parties[event.side][event.data.index] if event.kind == &"entered" else null
		Sound.play_stream(BattleSound.of(event, creature))
		var effect := BattleArt.effect_of(event)
		if not effect.is_empty():
			# The end of a battle has no side, and the friend was the opponent.
			actors[OPPONENT if event.kind == &"ended" else event.side].play_effect(effect)
		await _tell(BattleText.sentence(event, _names[event.side], _names[OPPONENT], treat))
	_message.hide()


## Show this line until the motion that was added to the tween is over and there
## was time to read it.
func _tell(line: String) -> void:
	_label_of(_message).text = line
	_tween.tween_interval(LINE_SECONDS + LETTER_SECONDS * line.length())
	await _tween.finished


func _introduce_rival() -> void:
	_message.show()
	_tween = create_tween()
	_show_rival(_tween)
	await _tell("%s sends out %s first." % [RIVAL_NAME, state.active(OPPONENT).nickname])


func _show_rival(tween: Tween) -> void:
	_rival.modulate.a = 0.0
	_rival.show()
	tween.tween_property(_rival, "modulate:a", 1.0, RIVAL_SECONDS)


## Nobody waits for him to go.
func _dismiss_rival() -> void:
	if _rival.visible:
		var tween := create_tween()
		tween.tween_property(_rival, "modulate:a", 0.0, RIVAL_SECONDS)
		tween.tween_callback(_rival.hide)


func _show_event(event: BattleEvent, tween: Tween) -> void:
	var side := event.side
	var card := cards[side]
	var actor := actors[side]
	var data := event.data
	match event.kind:
		&"entered":
			var creature: CreatureInstance = _parties[side][data.index]
			_names[side] = BattleText.name_of(creature, side, _kind)
			var stood := fought if side == PLAYER else faced
			if not stood.has(creature):
				stood.append(creature)
			card.show_creature(creature, data.hp, data.status)
			card.show()
			actor.stand(creature)
			actor.enter(tween)
		&"left":
			actor.leave(tween)
		&"move":
			actor.take_stance("waiting" if data.kind == OpponentChoice.GUARD else "ready")
			if data.kind == OpponentChoice.STRIKE:
				actor.lunge(tween)
			elif actor.stance != "waiting":
				actor.hop(tween)
		&"damage":
			actor.shine(BattleActor.STRUCK)
			actor.recoil(tween)
			_move_hp(card, data.hp, tween)
		&"heal":
			if data.amount > 0:
				actor.shine(BattleActor.HEALED)
			_move_hp(card, data.hp, tween)
		&"stage":
			card.set_stage(data.stat, data.stage)
		&"status":
			card.set_status(data.status)
		&"status_ended":
			card.set_status(&"")
		&"counter_charged":
			actor.take_stance("ready")
		&"fainted":
			actor.faint(tween)
		&"offered":
			if data.accepted:
				actor.hop(tween)
		&"ended":
			if _kind == BattleState.Kind.RIVAL:
				_show_rival(tween)


func _move_hp(card: BattleCard, hp: int, tween: Tween) -> void:
	tween.parallel().tween_method(card.set_hp, card.hp_bar.hp, float(hp), HP_SECONDS)


func _process(_delta: float) -> void:
	if visible:
		_fit_view()
	if _tween != null and _tween.is_valid():
		_tween.set_speed_scale(HURRY if _is_hurried() else 1.0)


func _is_hurried() -> bool:
	return (
		Input.is_action_pressed("interact")
		or Input.is_action_pressed("ui_accept")
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	)


# --- Choosing ---


func _open_commands(focused := "Techniques") -> void:
	_close_menu()
	_show_intent()
	var actions := state.available_actions(PLAYER)
	var creature := state.active(PLAYER)
	var status := ContentCatalog.status(creature.status)
	var is_held := status != null and status.blocks_switch
	var is_wild := _kind == BattleState.Kind.WILD
	var instinct := _instinct_of(creature)
	var instinct_action := _find(actions, BattleAction.Kind.MOVE, instinct.id if instinct != null else &"")

	var widths := [122, 124, 98, 122, 118] if is_wild else [145, 145, 145, 0, 145]
	var gap := 5 if is_wild else 8
	var x := ROW.position.x
	var places: Array[Rect2] = []
	for width: int in widths:
		places.append(Rect2(x, ROW.position.y, width, ROW.size.y))
		x += width + gap if width > 0 else 0

	var techniques := _add_command("Techniques", "techniques", places[0])
	techniques.hint = "Strike with one of %s's techniques." % creature.nickname
	techniques.pressed.connect(_open_techniques)

	var note := ""
	if instinct != null:
		note = instinct.display_name if instinct_action != null or status == null else status.display_name
	var instinct_button := _add_command("Instinct", "instinct", places[1], note, instinct_action != null)
	if instinct != null:
		instinct_button.hint = "%s: %s" % [instinct.display_name, instinct.description]
	instinct_button.pressed.connect(func() -> void: _chosen.emit(instinct_action))

	var can_switch := _find(actions, BattleAction.Kind.SWITCH) != null
	note = "" if can_switch else (status.display_name if is_held else "nobody left")
	var switch := _add_command("Switch", "switch", places[2], note, can_switch)
	switch.hint = "Send in another creature. This uses the turn."
	switch.pressed.connect(_open_party)

	if is_wild:
		var treat := treat_to_offer()
		note = "none left" if treat == null else "%d left" % _satchel.find_entry(treat.id).quantity
		var offer := _add_command("Offer Food", "instinct", places[3], note, treat != null)
		offer.pressed.connect(func() -> void: _chosen.emit(BattleAction.offer()))
		if treat != null:
			offer.hint = "Offer a %s. Food heals nobody, but it can win a friend." % treat.display_name

	var can_withdraw := _find(actions, BattleAction.Kind.WITHDRAW) != null
	note = status.display_name if is_wild and is_held else ""
	var withdraw := _add_command("Withdraw", "withdraw", places[4], note, can_withdraw)
	withdraw.hint = "Give it space and leave. This costs nothing."
	withdraw.pressed.connect(func() -> void: _chosen.emit(BattleAction.withdraw()))

	_hint.show()
	(menu.get_node(focused) as BattleButton).grab_focus()


func _open_techniques() -> void:
	_close_menu()
	_show_intent()
	var row := Rect2(LIST.position, Vector2(LIST.size.x, 46))
	for action in state.available_actions(PLAYER):
		if action.kind != BattleAction.Kind.MOVE:
			continue
		var move := ContentCatalog.move(action.move_id)
		if move.is_instinct:
			continue
		var button := _add_button(move.display_name, "switch", row)
		BattleArt.picture(button.content, BattleArt.affinity_texture(move.affinity), Vector2(12, 14))
		BattleArt.text(button.content, move.display_name, Vector2(36, 6), BattleArt.CREAM)
		BattleArt.text_right(button.content, "%s, power %d" % [move.affinity, move.power], Vector2(row.size.x - 14, 6), BattleArt.MINT)
		BattleArt.text(button.content, move.description, Vector2(36, 22), BattleArt.MINT)
		button.pressed.connect(_chosen.emit.bind(action))
		row.position.y += 50
	_add_back("Techniques")
	(menu.get_child(0) as BattleButton).grab_focus()


func _open_party() -> void:
	_close_menu()
	_show_intent()
	var actions := state.available_actions(PLAYER)
	_add_party(func(index: int) -> bool: return actions.any(BattleAction.switch_to(index).equals))
	_add_back("Switch")


## After a faint somebody has to come in, so there is no way back.
func _open_replacements() -> void:
	_close_menu()
	_add_party(func(index: int) -> bool: return not _parties[PLAYER][index].is_fainted())
	var question := BattleArt.frame(menu, "card_opponent", BACK)
	BattleArt.text(question, "Who comes in next?", Vector2(14, 15), BattleArt.CREAM)


## The whole party, at most six. Only those for whom `can_enter` is true can be
## chosen, and the first of them gets the focus.
func _add_party(can_enter: Callable) -> void:
	var first: BattleButton
	for index in _parties[PLAYER].size():
		var creature: CreatureInstance = _parties[PLAYER][index]
		var at := LIST.position + Vector2(197 * (index % 2), 50 * (index / 2))
		var button := _add_button("Party%d" % index, "switch", Rect2(at, Vector2(193, 46)), can_enter.call(index))
		_fill_party_button(button.content, creature)
		button.pressed.connect(func() -> void: _chosen.emit(BattleAction.switch_to(index)))
		if first == null and not button.disabled:
			first = button
	first.grab_focus()


func _fill_party_button(content: Control, creature: CreatureInstance) -> void:
	var affinities := creature.definition.affinities()
	for place in affinities.size():
		var y := 15.0 if affinities.size() == 1 else 6.0 + 17 * place
		BattleArt.picture(content, BattleArt.affinity_texture(affinities[place]), Vector2(10, y))
	BattleArt.text(content, creature.nickname, Vector2(31, 6), BattleArt.CREAM)
	BattleArt.text_right(content, "Lv. %d" % creature.level, Vector2(181, 6), BattleArt.CREAM)
	if creature.is_fainted():
		BattleArt.text(content, "Fainted", Vector2(31, 22), BattleArt.BRASS)
		return
	var bar := BattleHpBar.new(Rect2(31, 25, 64, BattleHpBar.HEIGHT))
	bar.max_hp = creature.max_hp()
	bar.hp = creature.current_hp
	content.add_child(bar)
	BattleArt.text(content, "%d / %d" % [creature.current_hp, creature.max_hp()], Vector2(100, 22), BattleArt.MINT)
	if not creature.status.is_empty():
		BattleArt.picture(content, BattleArt.texture("status_" + creature.status), Vector2(165, 22))


func _add_back(command: String) -> void:
	_go_back = _open_commands.bind(command)
	var button := _add_button("Back", "withdraw", BACK)
	BattleArt.text(button.content, "BACK", Vector2(14, 15), BattleArt.CREAM)
	button.pressed.connect(_go_back)


## `note` is a short second line.
func _add_command(id: String, look: String, rect: Rect2, note := "", usable := true) -> BattleButton:
	var button := _add_button(id, look, rect, usable)
	if id == "Offer Food":
		var treat := treat_to_offer()
		var picture := load("res://assets/gen/item_%s.png" % (treat.id if treat != null else &"moss_biscuit"))
		BattleArt.picture(button.content, picture, Vector2(10, 10))
	else:
		BattleArt.picture(button.content, BattleArt.texture("command_" + look), Vector2(10, 10))
	BattleArt.text(button.content, id.to_upper(), Vector2(37, 15 if note.is_empty() else 7), BattleArt.CREAM)
	BattleArt.text(button.content, note, Vector2(37, 21), BattleArt.MINT)
	return button


func _add_button(id: String, look: String, rect: Rect2, usable := true) -> BattleButton:
	var button := BattleButton.new(id, look, rect)
	button.set_usable(usable)
	button.focus_entered.connect(func() -> void: _show_hint(button.hint))
	menu.add_child(button)
	return button


## `move_id` matters only for moves.
func _find(actions: Array[BattleAction], kind: BattleAction.Kind, move_id := &"") -> BattleAction:
	for action in actions:
		if action.kind == kind and (kind != BattleAction.Kind.MOVE or action.move_id == move_id):
			return action
	return null


func _instinct_of(creature: CreatureInstance) -> MoveDefinition:
	for id in creature.equipped_moves:
		var move := ContentCatalog.move(id)
		if move.is_instinct:
			return move
	return null


func _close_menu() -> void:
	_go_back = Callable()
	_hint.hide()
	_bubble.hide()
	for child in menu.get_children():
		# Out of the tree at once, so that nothing can be chosen twice.
		menu.remove_child(child)
		child.queue_free()


func _show_hint(words: String) -> void:
	_label_of(_hint).text = "%s\n%s" % [BattleText.intent(state.enemy_intent(), _names[OPPONENT]), words]


## The kind of move the opponent is about to make, over its head. When it will
## miss its turn, the status that is to blame.
func _show_intent() -> void:
	var intent := state.enemy_intent()
	var actor := actors[OPPONENT]
	var picture := "intent_" + intent if not intent.is_empty() else "status_" + state.active(OPPONENT).status
	_bubble_icon.texture = BattleArt.texture(picture)
	var at := actor.position + Vector2(minf(actor.reach.x, 90) - 4, -actor.reach.y - 18)
	_bubble.position = at.clamp(Vector2.ZERO, VIEW_SIZE - BUBBLE).round()
	_bubble.show()
	# Whoever knows the field journal sees it before choosing, not only after.
	actor.take_stance("waiting" if intent == OpponentChoice.GUARD else "ready")


## Keys and gamepad buttons work the same on every button, and at once when
## pressed: whoever keeps holding the key hurries the turn that follows.
func _input(event: InputEvent) -> void:
	if not visible or menu.get_child_count() == 0:
		return
	var focused := get_viewport().gui_get_focus_owner() as BattleButton
	if event.is_action_pressed("ui_cancel") and _go_back.is_valid():
		_go_back.call()
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		if focused != null:
			focused.pressed.emit()
	elif event is InputEventKey and focused != null:
		var next: Control
		for action in WALK_KEYS:
			if event.is_action_pressed(action, true):
				next = focused.find_valid_focus_neighbor(WALK_KEYS[action])
		if next == null:
			return
		next.grab_focus()
	else:
		return
	get_viewport().set_input_as_handled()


# --- Building ---


func _build() -> void:
	# Nothing behind the battle can be clicked.
	mouse_filter = MOUSE_FILTER_STOP
	_view = Control.new()
	_view.size = VIEW_SIZE
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_view)
	_backdrop = BattleArt.picture(_view, BattleArt.texture("backdrop_forest"), Vector2.ZERO)
	_backdrop.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	_backdrop.draw.connect(_draw_surroundings)
	for side in [PLAYER, OPPONENT]:
		actors.append(BattleActor.new(side, FEET[side]))
		cards.append(BattleCard.new(side, CARDS[side]))
	for side in [OPPONENT, PLAYER]:
		_view.add_child(actors[side])
	for card in cards:
		_view.add_child(card)
	_rival = BattleArt.frame(_view, "card_opponent", RIVAL_FRAME)
	var portrait := BattleArt.picture(_rival, load(RIVAL_PICTURE), Vector2(5, 5))
	portrait.scale = Vector2.ONE * BattleActor.PIXEL / BattleActor.VIEW_SCALE
	_bubble = BattleArt.picture(_view, BattleArt.texture("intent_bubble"), Vector2.ZERO)
	_bubble_icon = BattleArt.picture(_bubble, null, Vector2(6, 5))
	_hint = _add_text_box(HINT)
	_message = _add_text_box(ROW)
	_label_of(_message).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	menu = Control.new()
	menu.mouse_filter = MOUSE_FILTER_IGNORE
	_view.add_child(menu)


## Where the window has room around the view, the backdrop goes on in its mirror
## image.
func _draw_surroundings() -> void:
	var area := Rect2(Vector2.ZERO, VIEW_SIZE).grow_individual(
		VIEW_SIZE.x, VIEW_SIZE.y * 3, VIEW_SIZE.x, VIEW_SIZE.y * 3
	)
	_backdrop.draw_texture_rect_region(_backdrop.texture, area, area)


func _add_text_box(rect: Rect2) -> NinePatchRect:
	var box := BattleArt.frame(_view, "card_opponent", rect)
	BattleArt.text(box, "", Vector2(12, 5), BattleArt.CREAM, rect.size - Vector2(24, 9))
	return box


func _label_of(box: NinePatchRect) -> Label:
	return box.get_child(0) as Label
