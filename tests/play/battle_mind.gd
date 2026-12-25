extends RefCounted
## Sees a battle through with sensible choices, as a player who reads the screen
## would make them. It asks the battle screen for its state and chooses with the
## keys on the buttons that are there, wherever they are.

const Hands := preload("hands.gd")

enum Goal { WIN, BEFRIEND }

## More turns than this and the battle leads nowhere.
const MOST_TURNS := 80
## The kinds of choices.
const MOVE := &"move"
const SWITCH := &"switch"
const OFFER := &"offer"
const WITHDRAW := &"withdraw"

var hands: Hands
var screen: BattleScreen:
	get:
		return hands.main.battle
var session: GameSession:
	get:
		return hands.main.session
## Called when the player may choose for the first time in a battle.
var on_first_turn: Callable
## Called with every new line of the battle.
var on_line: Callable
## Called when the techniques to choose from are open.
var on_techniques: Callable
## Called while a move of the player's own creature gives HP back.
var on_healing: Callable
## A battle that takes longer leads nowhere.
var most_turns := MOST_TURNS

## What the player has done with their creatures so far, by move ID.
var techniques_used: Dictionary[StringName, bool] = {}
var instincts_used: Dictionary[StringName, bool] = {}
## HP that moves of the player's own creatures gave back.
var healed_by_moves := 0
var switches := 0
## Strikes with any technique and thinks of nothing else: no Instinct, no change of
## places, no retreat.
var is_careless := false
## Healing twice in a row only gives the opponent time.
var _has_just_healed := false
## The same choices in every run.
var _dice := RandomNumberGenerator.new()


func _init(story_hands: Hands) -> void:
	hands = story_hands
	_dice.seed = 1


## Fight to the end. Returns what happened, for the report.
func fight(goal: Goal) -> Dictionary:
	var report := {"turns": 0, "result": "stuck", "foes": []}
	while screen.visible and not hands.is_late() and report.turns < most_turns:
		if not await hands.until(func() -> bool: return _may_choose() or not screen.visible, 60.0) or not screen.visible:
			break
		var foe := opponent()
		var foe_name := "%s %d" % [foe.definition.species_name, foe.level]
		if not report.foes.has(foe_name):
			report.foes.append(foe_name)
		if report.turns == 0:
			report.leader = "%s %d" % [mine().nickname, mine().level]
			report.hp = "%d/%d" % [mine().current_hp, mine().max_hp()]
			report.kind = _kind()
			await on_first_turn.call(foe)
		if _needs_replacement():
			await _send_in(_best_member())
			continue
		report.turns += 1
		if not await _take(_choose(goal, report.turns)):
			if not hands.is_late() and screen.visible:
				await _give_up()
			break
	if not screen.state.result().is_empty():
		report.result = String(screen.state.result())
	report.last = "%s %d" % [mine().nickname, mine().level]
	report.hp_left = "%d/%d" % [mine().current_hp, mine().max_hp()]
	return report


## The battle takes no choice. When it offers no other either, there is no way
## out of it but to close the game.
func _give_up() -> void:
	for attempt in 3:
		await hands.press(KEY_ENTER)
		await hands.press(KEY_ESCAPE)
	var usable := screen.find_children("*", "Button", true, false).filter(
		func(button: Button) -> bool: return button.is_visible_in_tree() and not button.disabled
	)
	if usable.is_empty() and _may_choose() and not hands.are_tied:
		hands.dead_end = "a battle asks for a command, but every button is switched off"


# --- Reading the screen ---


func mine() -> CreatureInstance:
	return screen.state.active(0)


func opponent() -> CreatureInstance:
	return screen.state.active(1)


func _kind() -> String:
	return ["wild", "rival", "guardian"][screen.state._kind]


func _may_choose() -> bool:
	return screen.visible and screen.menu.get_child_count() > 0 and screen._settling == 0.0


func _needs_replacement() -> bool:
	return screen.state.needs_replacement()


## The moves that can be chosen now.
func _moves() -> Array[MoveDefinition]:
	var result: Array[MoveDefinition] = []
	for action: BattleAction in screen.state.available_actions(0):
		if action.kind == BattleAction.Kind.MOVE:
			result.append(ContentCatalog.move(action.move_id))
	return result


## Not in a trainer's battle, and not for somebody who is Rooted.
func _may_withdraw() -> bool:
	return screen.state.available_actions(0).any(func(action: BattleAction) -> bool: return action.kind == BattleAction.Kind.WITHDRAW)


func _benched() -> Array[int]:
	var result: Array[int] = []
	for action: BattleAction in screen.state.available_actions(0):
		if action.kind == BattleAction.Kind.SWITCH:
			result.append(action.party_index)
	return result


## What the screen shows over the opponent's head.
func _intent() -> StringName:
	return screen.state.enemy_intent()


func _has_treat() -> bool:
	return screen.treat_to_offer() != null


# --- Deciding ---


static func damage(move: MoveDefinition, from: CreatureInstance, to: CreatureInstance) -> int:
	return BattleRules.technique_damage(
		move.power, from, to, BattleRules.effectiveness_against(move.affinity, to.definition)
	)


## The hardest hit that `from` has for `to`.
static func hardest_hit(from: CreatureInstance, to: CreatureInstance) -> int:
	var result := 1
	for id in from.equipped_moves:
		var move := ContentCatalog.move(id)
		if not move.is_instinct:
			result = maxi(result, damage(move, from, to))
	return result


static func heal_part(move: MoveDefinition) -> float:
	var result := 0.0
	for effect in move.effects:
		if effect.kind == MoveEffect.Kind.HEAL:
			result += effect.amount * maxi(effect.turns, 1)
	return result


## Whether a wild creature would take food now.
static func would_eat(foe: CreatureInstance) -> bool:
	var condition := foe.definition.recruitment
	if condition == null:
		return false
	if condition.kind == RecruitmentCondition.Kind.TREAT:
		return true
	return (
		condition.kind == RecruitmentCondition.Kind.CALM_THEN_TREAT
		and foe.current_hp <= foe.max_hp() * condition.calm_hp
	)


func _choose(goal: Goal, turn: int) -> Dictionary:
	var me := mine()
	var foe := opponent()
	var is_wild := _kind() == "wild"
	if goal == Goal.BEFRIEND and is_wild and would_eat(foe) and _has_treat():
		return {"kind": OFFER}

	var strikes: Array[MoveDefinition] = []
	var instinct: MoveDefinition
	for move in _moves():
		if move.is_instinct:
			instinct = move
		else:
			strikes.append(move)
	if is_careless:
		return {"kind": MOVE, "move": strikes[_dice.randi_range(0, strikes.size() - 1)]}
	strikes.sort_custom(func(left: MoveDefinition, right: MoveDefinition) -> bool:
		return damage(left, me, foe) > damage(right, me, foe)
	)
	var best := strikes[0]
	var ends_it := damage(best, me, foe) >= foe.current_hp
	var danger := hardest_hit(foe, me) if _intent() == &"strike" else 0
	var heal := roundi(heal_part(instinct) * me.max_hp()) if instinct != null else 0

	if goal == Goal.BEFRIEND and is_wild:
		# The hardest hit that leaves it standing.
		for move in strikes:
			if damage(move, me, foe) < foe.current_hp:
				best = move
				ends_it = false
				break
	elif _kind() == "guardian" and _intent() == &"guard" and not ends_it:
		# The journal has warned of this: a blow would come back three times as hard.
		if instinct != null:
			return {"kind": MOVE, "move": instinct}
		if not _benched().is_empty():
			return {"kind": SWITCH, "index": _best_member()}
		return {"kind": MOVE, "move": strikes[-1]}

	if not ends_it:
		if me.current_hp <= danger:
			var friend := _best_member()
			if friend >= 0 and session.party[friend].current_hp > hardest_hit(foe, session.party[friend]) * 2:
				return {"kind": SWITCH, "index": friend}
			if is_wild and heal <= danger and _may_withdraw():
				return {"kind": WITHDRAW}
		if heal > danger and me.current_hp <= me.max_hp() * 0.6 and not _has_just_healed:
			return {"kind": MOVE, "move": instinct}
		if heal > 0 and danger == 0 and me.current_hp <= me.max_hp() * 0.7:
			return {"kind": MOVE, "move": instinct}
		if turn == 1 and instinct != null and heal == 0 and foe.current_hp > damage(best, me, foe) * 2:
			return {"kind": MOVE, "move": instinct}
	return {"kind": MOVE, "move": best}


## Who on the bench does best against the opponent, or -1.
func _best_member() -> int:
	var able: Array = _benched()
	if _needs_replacement():
		able = range(session.party.size()).filter(
			func(index: int) -> bool: return not session.party[index].is_fainted()
		)
	if is_careless:
		return able[0] if not able.is_empty() else -1
	var best := -1
	var best_worth := -INF
	for index: int in able:
		var friend := session.party[index]
		var worth := float(hardest_hit(friend, opponent())) / hardest_hit(opponent(), friend) * friend.current_hp
		if worth > best_worth:
			best = index
			best_worth = worth
	return best


# --- Pressing the buttons ---


## Carry out a choice and wait until the turn is over.
func _take(choice: Dictionary) -> bool:
	var me := mine()
	var before := me.current_hp
	var pressed := false
	match choice.kind:
		OFFER:
			pressed = await _press("offer")
		WITHDRAW:
			pressed = await _press("withdraw")
		SWITCH:
			switches += 1
			pressed = await _press("Switch") and await _send_in(choice.index)
		MOVE:
			var move: MoveDefinition = choice.move
			(instincts_used if move.is_instinct else techniques_used)[move.id] = true
			pressed = await _press("Instinct" if move.is_instinct else "Techniques")
			if pressed and not move.is_instinct:
				await on_techniques.call()
				pressed = await _press(move.display_name)
	if not pressed:
		return false
	var is_healing: bool = choice.kind == MOVE and heal_part(choice.move) > 0.0
	_has_just_healed = is_healing
	var is_over := await _watch_turn(before if is_healing else -1)
	if is_healing:
		healed_by_moves += maxi(me.current_hp - before, 0)
	return is_over


## Read along until the next choice or the end. `hp_before` is given when the
## player's creature is about to heal.
func _watch_turn(hp_before: int) -> bool:
	var line := ""
	var end := hands.frames + 60 * 60
	while not _may_choose() and screen.visible:
		if hands.is_late() or hands.frames >= end:
			return false
		var words: String = screen._label_of(screen._message).text
		if words != line:
			line = words
			await on_line.call()
		if screen._sign.text.contains("GO ON"):
			# A refusal waits until it has been read.
			await hands.press(KEY_F)
		if hp_before >= 0 and screen.cards[0].hp_bar.hp > hp_before + 1:
			hp_before = -1
			await on_healing.call()
		await hands.frame()
	return true


func _send_in(index: int) -> bool:
	return await _press("Party%d" % index)


func _press(text: String) -> bool:
	if not await hands.until(_may_choose, 5.0):
		return false
	var button := hands.button_with(screen, text)
	return button != null and await hands.push(button)
