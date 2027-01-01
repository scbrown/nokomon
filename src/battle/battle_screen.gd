class_name BattleScreen
extends Control
## Shows a battle and asks the player what to do. BattleState decides everything:
## this only submits choices and plays the events back, one after the other.

signal _chosen(action: BattleAction)

const PLAYER := BattleState.PLAYER
const OPPONENT := BattleState.OPPONENT
## Around the view, where the window has room for more.
const NIGHT := Color("#172422")
const BUBBLE := Vector2(28, 32)
## The one rival of the prototype. His picture shows who sends the creatures.
const RIVAL_NAME := "Corin Vale"
const RIVAL_PICTURE := "res://assets/gen/corin_portrait.png"
const RIVAL_SECONDS := 0.25

## How long a line stays: this long, and longer for each letter.
const LINE_SECONDS := 0.45
const LETTER_SECONDS := 0.012
## Some events stay longer than their line. Everything that moves has to fit into both.
const MOTION_SECONDS: Dictionary[StringName, float] = {
	&"entered": 0.3, &"left": 0.3, &"move": 0.2, &"damage": 0.45, &"heal": 0.45, &"fainted": 0.45,
}
const HP_SECONDS := 0.6
## What an Instinct does comes in these events. Its pose lasts as long.
const RESULTS_OF_INSTINCT: Array[StringName] = [
	&"heal", &"stage", &"status", &"status_blocked", &"recovering", &"guarded", &"counter_ready",
	&"hurrying", &"welcome_ready",
]
## The brass tag that calls a friend: how long it flies, and how high.
const TAG_SECONDS := 0.24
const TAG_HEIGHT := 40.0
const TAG_SIZE := 12
## Where a creature leaps from when it comes in: called by a tag, out of the wild, or
## as the guardian, whose landing shakes the ground.
const LEAPS_FROM_TAG := Vector2(0, -36)
const LEAPS_FROM_WILD := Vector2(64, -8)
const LEAPS_AS_GUARDIAN := Vector2(0, -90)
## The view goes this far to each side, and never again within SHAKE_PAUSE.
const SHAKE := 3.0
const SHAKE_SECONDS := 0.2
const SHAKE_PAUSE := 0.5
## How much faster it goes while a confirm key, a mouse button or a finger is held.
const HURRY := 6.0
## A move whose results go on in its line stays alone for so long.
const MOVE_SECONDS := 0.65
## After a result the whole line has been there long enough to be read at this speed, in
## letters for each second, by somebody who presses nothing.
const READING_SPEED := 30.0
## One press too many while the text plays chooses nothing: a menu that opens after it
## takes no confirming press for so long.
const SETTLE_SECONDS := 0.25
## Whoever taps the text away taps on without looking, and the commands open right under
## the finger. So the places that were tapped during the text choose nothing until the menu
## has been left alone for so long, which is time to read it. Anywhere else a tap counts.
const READ_SECONDS := 2.0
## A tap belongs to such a place when it is no further from it, in pixels of the view.
const SAME_PLACE := 36.0
## Asked when one of the player's own has fainted.
const QUESTION := "Who comes in next?"
## In the upper right corner of the lines, above where the commands open: which key goes on.
const SIGN_WIDTH := 48.0
## The frame has a leaf below it, and nothing is written over that.
const LEAF := 24.0
## The stick and the arrows move the focus by themselves.
const WALK_KEYS: Dictionary[StringName, Side] = {
	&"move_left": SIDE_LEFT, &"move_right": SIDE_RIGHT, &"move_up": SIDE_TOP, &"move_down": SIDE_BOTTOM,
}

## The hour and the rain outside, for the picture behind the battle. Null is a dry day.
var clock: WorldClock
var state: BattleState
## The player's creatures that have stood on the field in this battle.
var fought: Array[CreatureInstance] = []
## The opponents that have stood there.
var faced: Array[CreatureInstance] = []
## Whether the cards show how many are left, and how many each side has.
var _shows_left := false
var _left: Array[int] = [0, 0]
## Card and creature of each side.
var cards: Array[BattleCard] = []
var actors: Array[BattleActor] = []
## The buttons the player can choose from now; empty while events are played.
var menu: Control
## Set this before the first battle of a game: it says once how the text goes on.
var teaches_pace := false
## What the storyteller says before anything happens, and when one of the player's own faints.
## Set them before a battle; each is said once, and "" is nothing.
var words_to_begin := ""
var words_for_spent := ""

var _kind := BattleState.Kind.WILD
var _parties: Array[Array] = [[], []]
var _names: Array[String] = ["", ""]
var _satchel: InventoryModel
## Where everything stands in this window.
var _layout := BattleLayout.wide
var _view: Control
var _field: Control
var _backdrop: BattleBackdrop
var _rival: NinePatchRect
var _message: NinePatchRect
var _hint: NinePatchRect
## The key that goes on, in the lines, and the words about it in the first battle.
var _sign: PromptLabel
var _lesson: NinePatchRect
var _bubble: TextureRect
var _bubble_icon: TextureRect
## The event that is being played.
var _tween: Tween
## The creature that stands before the other one after its strike.
var _striker: BattleActor
var _tag: TextureRect
var _shake := Vector2.ZERO
var _shake_tween: Tween
## A key was pressed: show the end of the present event at once.
var _skips := false
## The move that is being told of, while its results may still follow.
var _told_move: BattleEvent
## How long its line has been shown.
var _told_seconds := 0.0
## The line of the storyteller that was said last.
var _spoken := &""
## Seconds until a menu takes the confirm key.
var _settling := 0.0
## Where the text was tapped, in the view, and the seconds until those places choose.
var _tapped: Array[Vector2] = []
var _unread := 0.0
## Reopens the commands from a list; empty when there is no way back.
var _go_back := Callable()
## Opens the present choice again, when the window has got another shape.
var _open_again := Callable()


func _ready() -> void:
	_build()
	Upright.follow(self, _arrange)
	hide()


## In the middle of the window, with whole screen pixels for its own.
func _fit_view() -> void:
	var window := PixelView.window_size(get_viewport())
	if BattleLayout.for_window(window) != _layout:
		_arrange()
	# Labels measure their words in new letters only a frame later, and the words change.
	_size_words()
	var pixel := PixelView.battle_pixel(window, _layout.view)
	var drawn := PixelView.drawn_scale(get_viewport())
	_view.scale = Vector2.ONE * pixel / drawn
	_view.texture_filter = PixelView.filter_at(pixel)
	var corner := (window - _layout.view * pixel) / 2 + _shake * pixel
	_view.position = PixelView.on_screen_pixels(corner / drawn, get_viewport())
	var room := (window.x / pixel - _layout.view.x) / 2
	_show_field(room)
	for side in actors.size():
		var actor := actors[side]
		actor.view_pixel = pixel
		if Upright.is_upright(window):
			var inset := actor.behind + SHAKE - floorf(room)
			actor.position.x = clampf(_layout.feet[side].x, inset, _layout.view.x - inset)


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
	HeldKeys.let_go_first()
	_kind = kind
	_parties = [party.duplicate(), opponents.duplicate()]
	# Against more than one, each card shows how many of its side are left.
	_shows_left = opponents.size() > 1
	_left = [_able(party), _able(opponents)]
	_satchel = satchel
	fought.clear()
	faced.clear()
	_tapped.clear()
	for side in [PLAYER, OPPONENT]:
		cards[side].hide()
		actors[side].hide()
	_close_menu()
	_message.hide()
	_rival.hide()
	_backdrop.show_place(place, clock)
	show()
	_fit_view()
	state = BattleState.create(party, opponents, kind)
	if not words_to_begin.is_empty():
		_begin_telling()
		if kind == BattleState.Kind.RIVAL:
			_show_rival(create_tween())
		await _tell_beside(words_to_begin)
		words_to_begin = ""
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
	if _spoken == Sound.spoken_line():
		Sound.stop_speaking()
	return state.result()


## The food that an offer takes out of the satchel, or null.
func treat_to_offer() -> InventoryItemDefinition:
	return _satchel.first_treat()


# --- Playing events back ---


func _play(events: Array[BattleEvent], treat: String) -> void:
	_begin_telling()
	for index in events.size():
		var event := events[index]
		if event.kind == &"entered":
			_names[event.side] = BattleText.name_of(_parties[event.side][event.data.index], event.side, _kind)
		var next: BattleEvent = events[index + 1] if index + 1 < events.size() else null
		var line := _line_of(event, treat)
		var seconds := _seconds_of(event, line, next)
		var is_refusal: bool = event.kind == &"offered" and not event.data.accepted
		if is_refusal:
			# It waits for a key afterwards, and not for one that was pressed too often.
			seconds = LINE_SECONDS
		_tween = create_tween().set_parallel()
		_end_poses(event)
		_show_event(event, _tween, seconds)
		var creature: CreatureInstance = _parties[event.side][event.data.index] if event.kind == &"entered" else null
		Sound.play_stream(BattleSound.of(event, creature))
		var effect := BattleArt.effect_of(event)
		if not effect.is_empty():
			# The end of a battle has no side, and the friend was the opponent.
			actors[OPPONENT if event.kind == &"ended" else event.side].play_effect(effect)
		await _tell(line, seconds)
		if event.kind == &"fainted" and event.side == PLAYER and not words_for_spent.is_empty():
			await _tell_beside(words_for_spent)
			words_for_spent = ""
		if is_refusal:
			await _until_pressed()
	for actor in actors:
		actor.hold(&"")
	_message.hide()
	_lesson.hide()
	_told_move = null
	_settling = SETTLE_SECONDS
	_unread = READ_SECONDS


func _begin_telling() -> void:
	_message.show()
	_lesson.visible = teaches_pace
	_place_message()
	_skips = false
	_told_move = null


## The whole line for this event. What a move does goes on in the line of the move.
func _line_of(event: BattleEvent, treat: String) -> String:
	if BattleText.is_result(event, _told_move):
		return _label_of(_message).text + " " + BattleText.result_of(event, _told_move, _names[event.side])
	_told_move = event if event.kind == &"move" else null
	_told_seconds = 0.0
	return BattleText.sentence(event, _names[event.side], _names[OPPONENT], treat)


## `next` is the event after this one, or null. Guarding is only standing still, so its
## line is enough.
func _seconds_of(event: BattleEvent, line: String, next: BattleEvent = null) -> float:
	var is_result := event != _told_move and BattleText.is_result(event, _told_move)
	var goes_on := BattleText.is_result(next, _told_move) if next != null else false
	var motion: float = MOTION_SECONDS.get(event.kind, 0.0)
	var seconds := motion + _reading_seconds(line)
	if event == _told_move:
		if event.data.kind == OpponentChoice.GUARD:
			seconds -= motion
		if goes_on:
			seconds = minf(seconds, MOVE_SECONDS)
	elif is_result:
		# The bar still has to get to its end.
		seconds = maxf(LINE_SECONDS, HP_SECONDS + _stop_of(event) if motion > 0.0 else 0.0)
		if not goes_on:
			seconds = maxf(seconds, line.length() / READING_SPEED - _told_seconds)
	_told_seconds += seconds
	return seconds


## A refusal costs food, so its reason stays until the player has read it.
func _until_pressed() -> void:
	_skips = false
	_sign.show_prompt("{interact}  GO ON", "", "TAP  GO ON")
	_place_sign()
	while not _skips:
		await get_tree().process_frame
	_skips = false
	_show_sign()


func _reading_seconds(line: String) -> float:
	return LINE_SECONDS + LETTER_SECONDS * line.length()


## Show this line for so long, while the motions that were added to the tween run.
func _tell(line: String, seconds: float) -> void:
	_label_of(_message).text = line
	_fit_words(_message)
	_tween.tween_interval(seconds)
	await _tween.finished


## Words of the storyteller. The battle goes on when they were read, and not when they were
## spoken: nothing waits for the voice. Whoever goes on during these words has heard enough.
func _tell_beside(words: String) -> void:
	_tween = create_tween()
	_spoken = Narration.name_of(words)
	Sound.speak(_spoken)
	await _tell(words, words.length() / READING_SPEED)


func _introduce_rival() -> void:
	_begin_telling()
	_tween = create_tween().set_parallel()
	if not _rival.visible:
		_show_rival(_tween)
	var line := "%s sends out %s first." % [RIVAL_NAME, state.active(OPPONENT).nickname]
	await _tell(line, RIVAL_SECONDS + _reading_seconds(line))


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


## Whoever struck goes back, and an Instinct is over when something else happens.
func _end_poses(event: BattleEvent) -> void:
	if _striker != null:
		_striker.go_back(_tween, _stop_of(event))
		_striker = null
	if not RESULTS_OF_INSTINCT.has(event.kind):
		for actor in actors:
			if actor.portrait.pose == &"instinct":
				actor.hold(&"")


## Everything is added to the tween, whose steps run side by side, and is over within
## these seconds.
func _show_event(event: BattleEvent, tween: Tween, seconds: float) -> void:
	var side := event.side
	var card := cards[side]
	var actor := actors[side]
	var data := event.data
	match event.kind:
		&"entered":
			var creature: CreatureInstance = _parties[side][data.index]
			var stood := fought if side == PLAYER else faced
			if not stood.has(creature):
				stood.append(creature)
			card.show_creature(creature, data.hp, data.status)
			card.set_fresh(data.get("fresh", false))
			_show_left(side)
			card.show()
			actor.stand(creature)
			_bring_in(side, tween)
		&"left":
			actor.leave(tween)
		&"move":
			actor.take_stance("waiting" if data.kind == OpponentChoice.GUARD else "ready")
			if data.kind == OpponentChoice.STRIKE:
				actor.strike(tween, seconds)
				_striker = actor
				card.set_fresh(false)
			else:
				actor.hold(&"instinct")
				if actor.stance != "waiting":
					actor.hop(tween)
		&"damage":
			_hit(actor, event, tween)
			_move_hp(card, data.hp, tween, _stop_of(event))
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
			actor.faint(tween, seconds)
			_left[side] -= 1
			_show_left(side)
		&"offered":
			if data.accepted:
				actor.hop(tween)
		&"ended":
			if _kind == BattleState.Kind.RIVAL:
				_show_rival(tween)


## Against one alone nobody counts, also when the card counted in the battle before.
func _show_left(side: int) -> void:
	cards[side].set_left(_left[side], _parties[side].size() if _shows_left else 0)


static func _able(creatures: Array[CreatureInstance]) -> int:
	return creatures.filter(func(creature: CreatureInstance) -> bool: return not creature.is_fainted()).size()


## A friend knows its tag and leaps to where it lands. Nobody calls a wild creature.
func _bring_in(side: int, tween: Tween) -> void:
	var actor := actors[side]
	if side == PLAYER or _kind == BattleState.Kind.RIVAL:
		_throw_tag(0.0, side)
		_tag.show()
		tween.tween_method(_throw_tag.bind(side), 0.0, 1.0, TAG_SECONDS)
		tween.tween_callback(_tag.hide).set_delay(TAG_SECONDS)
		actor.enter(tween, TAG_SECONDS, LEAPS_FROM_TAG)
	elif _kind == BattleState.Kind.GUARDIAN:
		actor.enter(tween, 0.0, LEAPS_AS_GUARDIAN)
		tween.tween_callback(_shake_view).set_delay(BattleActor.LEAP_SECONDS)
	else:
		actor.enter(tween, 0.0, LEAPS_FROM_WILD)


## It turns twice on its way.
func _throw_tag(progress: float, side: int) -> void:
	var at := _layout.tag_from[side].lerp(actors[side].position - Vector2(0, 8), progress) - Vector2(0, TAG_HEIGHT * sin(PI * progress))
	_tag.position = (at - _tag.scale * TAG_SIZE / 2).round()
	(_tag.texture as AtlasTexture).region = Rect2(TAG_SIZE * (int(progress * 8) % 4), 0, TAG_SIZE, TAG_SIZE)


## A status hurts without a blow, so nothing pushes the creature then.
func _hit(actor: BattleActor, event: BattleEvent, tween: Tween) -> void:
	var stop := _stop_of(event)
	actor.hold(&"hit")
	actor.shine(BattleActor.STRUCK)
	if ContentCatalog.move(event.data.cause) != null:
		var impact := impact_of(event)
		actor.recoil(tween, impact, stop)
		if not impact.is_empty():
			actor.play_impact(impact)
		if impact == BattleActor.STRONG:
			_shake_view()
	# Whoever has no HP left does not stand up again.
	if event.data.hp > 0:
		tween.tween_callback(actor.hold.bind(&"")).set_delay(stop + BattleActor.RECOIL_SECONDS)


## How well the hit works: BattleActor.STRONG, WEAK or "".
static func impact_of(event: BattleEvent) -> String:
	if event.kind != &"damage" or event.data.effectiveness == 1.0:
		return ""
	return BattleActor.STRONG if event.data.effectiveness > 1.0 else BattleActor.WEAK


static func _stop_of(event: BattleEvent) -> float:
	return BattleActor.STOP_SECONDS if impact_of(event) == BattleActor.STRONG else 0.0


func _move_hp(card: BattleCard, hp: int, tween: Tween, delay := 0.0) -> void:
	tween.tween_method(card.set_hp, card.hp_bar.hp, float(hp), HP_SECONDS).set_delay(delay)


## Keeps its own time, like the light on a creature, so that hurrying never makes it
## tremble.
func _shake_view() -> void:
	if not Settings.shaking_and_flashes or (_shake_tween != null and _shake_tween.is_running()):
		return
	_shake_tween = create_tween()
	_shake_tween.tween_method(_shake_by, 0.0, 1.0, SHAKE_SECONDS)
	_shake_tween.tween_interval(SHAKE_PAUSE - SHAKE_SECONDS)


## Left, right, left, and less each time.
func _shake_by(progress: float) -> void:
	_shake = Vector2(roundf(-SHAKE * sin(3 * PI * progress) * (1.0 - progress)), 0)


func _process(delta: float) -> void:
	if visible:
		_fit_view()
		_keep_marked()
	_settling = maxf(0.0, _settling - delta)
	_unread = maxf(0.0, _unread - delta)
	if _tween != null and _tween.is_valid():
		_tween.set_speed_scale(HURRY if _is_hurried() else 1.0)
		if _skips:
			_skips = false
			# Longer than any event. The next one begins at once.
			_tween.custom_step(60.0)


func _is_hurried() -> bool:
	return HeldKeys.is_held(&"interact") or HeldKeys.is_held(&"ui_accept") or HeldKeys.is_mouse_held()


# --- Choosing ---


func _open_commands(focused := "") -> void:
	_open_menu(_open_commands)
	_show_intent()
	var actions := state.available_actions(PLAYER)
	var creature := state.active(PLAYER)
	var status := ContentCatalog.status(creature.status)
	var is_held := status != null and status.blocks_switch
	var is_wild := _kind == BattleState.Kind.WILD
	var instinct := _instinct_of(creature)
	var instinct_action := _find(actions, BattleAction.Kind.MOVE, instinct.id if instinct != null else &"")

	var places := _layout.wild_commands if is_wild else _layout.commands
	var techniques := _add_command("Techniques", "techniques", places[0])
	techniques.hint = "Choose one of %s's techniques." % creature.nickname
	if cards[PLAYER].is_fresh:
		techniques.hint = "%s is fresh: its first technique hits harder." % creature.nickname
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
	switch.hint = "Uses the turn. Who comes in is fresh: hurt less now, and hits harder at first."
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
	if focused.is_empty():
		focused = _first_command()
	(menu.get_node(focused) as BattleButton).grab_focus()


## The one that is marked. A guardian that holds still waits for a blow, so then it is
## not the one that strikes.
func _first_command() -> String:
	if _kind == BattleState.Kind.GUARDIAN and state.enemy_intent() == OpponentChoice.GUARD:
		for id: String in ["Instinct", "Switch"]:
			if not (menu.get_node(id) as BattleButton).disabled:
				return id
	return "Techniques"


func _open_techniques() -> void:
	_open_menu(_open_techniques)
	_show_intent()
	var row := _layout.technique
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
		BattleArt.text(button.content, move.description, Vector2(36, 22), BattleArt.MINT, row.size - Vector2(48, 26))
		button.pressed.connect(_chosen.emit.bind(action))
		row.position.y += _layout.technique_step
	_add_back("Techniques")
	(menu.get_child(0) as BattleButton).grab_focus()


## Starts at the creature that is in, so that the same keys always lead to the same one.
func _open_party() -> void:
	_open_menu(_open_party)
	_show_intent()
	var actions := state.available_actions(PLAYER)
	_add_party(func(index: int) -> bool: return actions.any(BattleAction.switch_to(index).equals))
	_add_back("Switch")
	var present: BattleButton = menu.get_node("Party%d" % _parties[PLAYER].find(state.active(PLAYER)))
	present.focus_mode = FOCUS_ALL
	present.grab_focus()


## After a faint somebody has to come in, so there is no way back. The question is only
## words: whoever taps it would think the game does not answer.
func _open_replacements() -> void:
	_open_menu(_open_replacements)
	_add_party(func(index: int) -> bool: return not _parties[PLAYER][index].is_fainted(), _layout.asked_step)
	var question := BattleArt.text(menu, QUESTION, _layout.question.position, BattleArt.CREAM, _layout.question.size)
	question.add_theme_font_size_override("font_size", BattleArt.TEXT_SIZE * _layout.words)
	if _layout == BattleLayout.wide_large:
		# A caption below the ring, with no button frame or focus.
		var ground := StyleBoxFlat.new()
		ground.bg_color = BattleArt.INK
		question.add_theme_stylebox_override("normal", ground)
		question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.name = "Question"


## The whole party, at most six, `lower` further down. Only those for whom `can_enter` is
## true can be chosen, and the first of them gets the focus.
func _add_party(can_enter: Callable, lower := 0.0) -> void:
	var first: BattleButton
	for index in _parties[PLAYER].size():
		var creature: CreatureInstance = _parties[PLAYER][index]
		var place := _layout.friend
		place.position += _layout.friend_step * Vector2(index % 2, index / 2) + Vector2(0, lower)
		var button := _add_button("Party%d" % index, "switch", place, can_enter.call(index))
		_fill_party_button(button.content, creature)
		button.pressed.connect(func() -> void: _chosen.emit(BattleAction.switch_to(index)))
		if first == null and not button.disabled:
			first = button
	first.grab_focus()


func _fill_party_button(content: Control, creature: CreatureInstance) -> void:
	var width := _layout.friend.size.x
	var affinities := creature.definition.affinities()
	for place in affinities.size():
		var y := 15.0 if affinities.size() == 1 else 6.0 + 17 * place
		BattleArt.picture(content, BattleArt.affinity_texture(affinities[place]), Vector2(10, y))
	BattleArt.text(content, creature.nickname, Vector2(31, 6), BattleArt.CREAM)
	BattleArt.text_right(content, "Lv. %d" % creature.level, Vector2(width - 12, 6), BattleArt.CREAM)
	if creature.is_fainted():
		BattleArt.text(content, "Fainted", Vector2(31, 22), BattleArt.BRASS)
		return
	var bar := BattleHpBar.new(Rect2(31, 25, width - 129, BattleHpBar.HEIGHT))
	bar.max_hp = creature.max_hp()
	bar.hp = creature.current_hp
	content.add_child(bar)
	BattleArt.text(content, "%d / %d" % [creature.current_hp, creature.max_hp()], Vector2(width - 93, 22), BattleArt.MINT)
	if not creature.status.is_empty():
		BattleArt.picture(content, BattleArt.texture("status_" + creature.status), Vector2(width - 28, 22))


func _add_back(command: String) -> void:
	_go_back = _open_commands.bind(command)
	var button := _add_button("Back", "withdraw", _layout.back)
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


## `again` opens the same choice once more, see _open_again.
func _open_menu(again: Callable) -> void:
	_close_menu()
	_open_again = again
	HeldKeys.let_go_first()


func _close_menu() -> void:
	_go_back = Callable()
	_open_again = Callable()
	_hint.hide()
	_bubble.hide()
	for child in menu.get_children():
		# Out of the tree at once, so that nothing can be chosen twice.
		menu.remove_child(child)
		child.queue_free()


func _show_hint(words: String) -> void:
	_label_of(_hint).text = "%s\n%s" % [BattleText.intent(state.enemy_intent(), _names[OPPONENT]), words]
	_fit_words(_hint)


## The kind of move the opponent is about to make, over its head. When it will
## miss its turn, the status that is to blame.
func _show_intent() -> void:
	var intent := state.enemy_intent()
	var actor := actors[OPPONENT]
	var picture := "intent_" + intent if not intent.is_empty() else "status_" + state.active(OPPONENT).status
	_bubble_icon.texture = BattleArt.texture(picture)
	var at := actor.position + Vector2(minf(actor.reach.x, 90) - 4, -actor.reach.y - 18)
	_bubble.position = at.clamp(Vector2.ZERO, _layout.view - BUBBLE).round()
	_bubble.show()
	# Whoever knows the field journal sees it before choosing, not only after.
	actor.take_stance("waiting" if intent == OpponentChoice.GUARD else "ready")


## Keys and gamepad buttons work the same on every button, and at once when
## pressed: whoever keeps holding the key hurries the turn that follows.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if menu.get_child_count() == 0:
		if _is_skip(event):
			_skips = true
			if HeldKeys.is_tap(event):
				_note_tap(_place_of(event))
			if not _spoken.is_empty() and Narration.name_of(_label_of(_message).text) == _spoken:
				Sound.stop_speaking()
			# Whoever has gone on by themselves knows it now.
			teaches_pace = false
		return
	if _taps_on(event) or (_settling > 0.0 and _is_skip(event)):
		get_viewport().set_input_as_handled()
		return
	_keep_marked()
	var focused := get_viewport().gui_get_focus_owner() as BattleButton
	if event.is_action_pressed("ui_cancel") and _go_back.is_valid():
		_go_back.call()
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		if focused != null and not focused.disabled:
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


## Whether this tap still goes on through the text that was there before the menu: it is where
## the text was tapped, and nobody has had the time to read. It only marks the command that
## lies there, which says what it does. A tap or the mouse anywhere else ends this.
func _taps_on(event: InputEvent) -> bool:
	var is_mouse_moving := event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION
	if not HeldKeys.is_tap(event) and not is_mouse_moving:
		return false
	var place := _place_of(event)
	var is_same := _unread > 0.0 and _tapped.any(_is_near.bind(place))
	if is_mouse_moving or not is_same:
		# One finger too many in the first moment says nothing about the others.
		if not is_same and (is_mouse_moving or _settling == 0.0):
			_tapped.clear()
		return false
	_unread = READ_SECONDS
	_note_tap(place)
	for child in menu.get_children():
		if child is BattleButton and not child.disabled and child.get_rect().has_point(place):
			child.grab_focus()
	return true


## The newest tap stands for those beside it, so the place goes along with the finger.
func _note_tap(place: Vector2) -> void:
	_tapped = _tapped.filter(func(other: Vector2) -> bool: return not _is_near(other, place))
	_tapped.append(place)


static func _is_near(one: Vector2, other: Vector2) -> bool:
	return one.distance_to(other) <= SAME_PLACE


func _place_of(event: InputEvent) -> Vector2:
	return _view.make_input_local(event).position


## While a choice is open, one of its buttons always has the focus. Whatever else takes it,
## or a button that is taken away, gives it back to the first that can be chosen, so keys
## and the pad never press nothing.
func _keep_marked() -> void:
	if menu.get_child_count() == 0:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused is BattleButton and focused.get_parent() == menu and focused.focus_mode != FOCUS_NONE:
		return
	for child in menu.get_children():
		if child is BattleButton and not child.disabled and not child.is_queued_for_deletion():
			child.grab_focus()
			return


## A new press while events are played. Touch can also send an emulated mouse press.
func _is_skip(event: InputEvent) -> bool:
	return (
		event.is_action_pressed("interact")
		or event.is_action_pressed("ui_accept")
		or event.is_action_pressed("ui_cancel")
		or (event is InputEventScreenTouch and event.pressed)
		or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed)
	)


# --- Building ---


func _build() -> void:
	# Nothing behind the battle can be clicked.
	mouse_filter = MOUSE_FILTER_STOP
	var night := ColorRect.new()
	night.color = NIGHT
	night.mouse_filter = MOUSE_FILTER_IGNORE
	night.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(night)
	_view = Control.new()
	_view.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_view)
	_field = Control.new()
	_field.clip_contents = true
	_field.mouse_filter = MOUSE_FILTER_IGNORE
	_view.add_child(_field)
	_backdrop = BattleBackdrop.new(_layout.feet_in_picture())
	_field.add_child(_backdrop)
	for side in [PLAYER, OPPONENT]:
		actors.append(BattleActor.new(side, _layout.feet[side]))
		cards.append(BattleCard.new(side, _layout.cards[side]))
		cards[side].place_tags(_layout.tag_rooms[side], _layout.tags_up[side])
	for side in [OPPONENT, PLAYER]:
		_view.add_child(actors[side])
	_tag = BattleArt.picture(_view, AtlasTexture.new(), Vector2.ZERO)
	(_tag.texture as AtlasTexture).atlas = load(BattleArt.EFFECT_FOLDER + "name_tag.png")
	_tag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tag.size = Vector2.ONE * TAG_SIZE
	_tag.scale = Vector2.ONE * BattleActor.PIXEL / BattleActor.VIEW_SCALE
	_tag.hide()
	for card in cards:
		_view.add_child(card)
	_rival = BattleArt.frame(_view, "card_opponent", _layout.rival)
	var portrait := BattleArt.picture(_rival, load(RIVAL_PICTURE), Vector2(5, 5))
	portrait.scale = Vector2.ONE * BattleActor.PIXEL / BattleActor.VIEW_SCALE
	_bubble = BattleArt.picture(_view, BattleArt.texture("intent_bubble"), Vector2.ZERO)
	_bubble_icon = BattleArt.picture(_bubble, null, Vector2(6, 5))
	_hint = _add_text_box(_layout.hint)
	_message = _add_text_box(_layout.message)
	_label_of(_message).vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sign = BattleArt.prompt(_message, BattleArt.BRASS)
	_show_sign()
	_lesson = BattleArt.frame(_view, "card_opponent", _layout.lesson)
	var lesson := BattleArt.prompt(_lesson, BattleArt.CREAM)
	lesson.position = Vector2(12, 15)
	lesson.show_prompt("Read on with {interact}, or hold it to hurry.", "", "Tap to read on, or hold to hurry.")
	_lesson.hide()
	menu = Control.new()
	menu.mouse_filter = MOUSE_FILTER_IGNORE
	_view.add_child(menu)


## Another shape of the window, or another size of the words in it.
func _arrange(_upright := false) -> void:
	_layout = BattleLayout.for_window(PixelView.window_size(get_viewport()))
	_view.size = _layout.view
	for box: NinePatchRect in [_hint, _message]:
		_label_of(box).add_theme_font_size_override("font_size", BattleArt.TEXT_SIZE * _layout.words)
	var lesson: Label = _lesson.get_child(0)
	for label: Label in [_sign, lesson]:
		label.add_theme_font_size_override("font_size", BattleArt.TEXT_SIZE * _layout.words)
	# Large, the lesson takes two lines.
	lesson.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if _layout.words > 1 else TextServer.AUTOWRAP_OFF
	lesson.position = Vector2(12, 5 if _layout.words > 1 else 15)
	_backdrop.stand(_layout.feet_in_picture())
	for side in [PLAYER, OPPONENT]:
		actors[side].position = _layout.feet[side]
		cards[side].arrange(_layout.cards[side], _layout.words)
		cards[side].place_tags(_layout.tag_rooms[side], _layout.tags_up[side])
	_rival.position = _layout.rival.position
	_place_text_box(_hint, _layout.hint)
	_place_message()
	_lesson.position = _layout.lesson.position
	_lesson.size = _layout.lesson.size
	if _open_again.is_valid():
		var focused := get_viewport().gui_get_focus_owner()
		var id := String(focused.name) if focused is BattleButton else ""
		_open_again.call()
		var button := menu.get_node_or_null(id) as BattleButton if not id.is_empty() else null
		if button != null and not button.disabled:
			button.grab_focus()


## `room` is what the window has beside the view. What was cut off fills it, and there is
## always a little more than the view, for when it shakes.
func _show_field(room: float) -> void:
	var rest := minf(_layout.cut, BattleLayout.BACKDROP.x - _layout.cut - _layout.field.size.x)
	var more := ceilf(clampf(room, SHAKE, maxf(SHAKE, rest)))
	_field.position = _layout.field.position - Vector2(more, 0)
	_field.size = _layout.field.size + Vector2(2 * more, 0)
	_backdrop.position = Vector2(more - _layout.cut, 0)


## Beside the lesson the events have less room in some layouts.
func _place_message() -> void:
	_place_text_box(_message, _layout.message_taught if _lesson.visible else _layout.message)
	_label_of(_message).size.x -= SIGN_WIDTH * _layout.words
	_place_sign()


func _place_text_box(box: NinePatchRect, rect: Rect2) -> void:
	box.position = rect.position
	box.size = rect.size
	_label_of(box).size = rect.size - Vector2(24, 9)


func _add_text_box(rect: Rect2) -> NinePatchRect:
	var box := BattleArt.frame(_view, "card_opponent", rect)
	BattleArt.text(box, "", Vector2(12, 5), BattleArt.CREAM, rect.size - Vector2(24, 9))
	return box


func _size_words() -> void:
	var lesson: Label = _lesson.get_child(0)
	if _layout.words == 1:
		if lesson.size != lesson.get_minimum_size():
			lesson.size = Vector2.ZERO
	elif lesson.size != _layout.lesson.size - Vector2(24, 9):
		lesson.size = _layout.lesson.size - Vector2(24, 9)
	_place_sign()
	for box: NinePatchRect in [_hint, _message]:
		_fit_words(box)


## Where the words are drawn larger, a line too long for its box is drawn as small as elsewhere.
func _fit_words(box: NinePatchRect) -> void:
	var label := _label_of(box)
	var large := BattleArt.TEXT_SIZE * _layout.words
	var room := box.size - Vector2(24, 9)
	var lines := BattleArt.font().get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, label.size.x, large)
	var letters := large if large == BattleArt.TEXT_SIZE or lines.y <= room.y else BattleArt.TEXT_SIZE
	if label.get_theme_font_size("font_size") != letters:
		label.add_theme_font_size_override("font_size", letters)


func _show_sign() -> void:
	_sign.show_prompt("{interact} →", "", "TAP →")
	_place_sign()


## At the top, where no command opens under the finger that follows the arrow. A sign wider
## than its room would cover the first line there, so it goes beside the last one.
func _place_sign() -> void:
	_sign.reset_size()
	var top := 6.0 if _sign.size.x <= SIGN_WIDTH * _layout.words else _message.size.y - _sign.size.y - 6
	_sign.position = Vector2(_message.size.x - _sign.size.x - LEAF, top)


func _label_of(box: NinePatchRect) -> Label:
	return box.get_child(0) as Label
