class_name BattleState
extends RefCounted
## A whole battle between two parties, one turn at a time. The rules are in
## docs/book/src/making/battle-rules.md. There is no chance in it: the same choices give the
## same events.
##
## It works on the creatures it is given, so HP and lasting statuses are already
## theirs when the battle ends.
##
## A turn: the player withdraws, offers food or switches; then a trained opponent may
## be called back for another, once in a battle; then the moves, by
## priority and speed; then the end of the turn, the player's creature first:
## healing, then what the status takes. A fainted opponent is replaced at once,
## the player chooses with replace_fainted().

enum Kind { WILD, RIVAL, GUARDIAN }

const PLAYER := 0
const OPPONENT := 1

var _kind := Kind.WILD
## For each side its BattleFighters, in party order.
var _parties: Array[Array] = [[], []]
## For each side the place of the creature on the field.
var _active: Array[int] = [0, 0]
var _result: StringName
## The rival has called somebody back, which happens once.
var _has_called_back := false
## For each side what waits for whoever comes in next, as a WELCOME left it: amount and
## cause, or nothing.
var _welcomes: Array[Dictionary] = [{}, {}]
## The events of the turn that is being resolved.
var _events: Array[BattleEvent] = []
var _opening: Array[BattleEvent] = []


## The first creature of each party that can battle goes to the field.
static func create(
	player_party: Array[CreatureInstance], enemy_party: Array[CreatureInstance], kind: Kind
) -> BattleState:
	var state := BattleState.new()
	state._kind = kind
	state._set_parties(player_party, enemy_party)
	for side in [PLAYER, OPPONENT]:
		var first := state._next_able(side)
		if first >= 0:
			state._enter(side, first)
	if not state._check_over():
		state._look_at_each_other()
	state._opening = state._take_events()
	return state


## What happened before the first turn: who came in, and what their traits did.
## Empty after from_dict().
func opening_events() -> Array[BattleEvent]:
	return _opening


## The creature on the field. 0 is the player's side, 1 the opponent's.
func active(side: int) -> CreatureInstance:
	return _fighter(side).creature


## What this side may choose now: nothing once the battle is over or while a
## replacement is needed. The opponent only has moves here: whether it is called back is
## not its own choice, see _opponent_action().
func available_actions(side: int) -> Array[BattleAction]:
	var actions: Array[BattleAction] = []
	if not _result.is_empty() or needs_replacement():
		return actions
	for id in _usable_moves(side):
		actions.append(BattleAction.use_move(id))
	if side != PLAYER:
		return actions
	var is_held := _is_held(side)
	if not is_held:
		for index in _parties[side].size():
			if _can_enter(side, index):
				actions.append(BattleAction.switch_to(index))
	if _kind == Kind.WILD:
		actions.append(BattleAction.offer())
		if not is_held:
			actions.append(BattleAction.withdraw())
	return actions


## The kind of move the opponent makes this turn: strike, guard, hinder or
## recover, or switch when it is called back. Empty when it will do nothing, because its
## status makes it miss the turn, the battle is over or a replacement is needed.
func enemy_intent() -> StringName:
	var action := _opponent_action()
	if action != null and action.kind == BattleAction.Kind.SWITCH:
		return OpponentChoice.SWITCH
	var status := _fighter(OPPONENT).status_definition()
	var move := ContentCatalog.move(action.move_id) if action != null else null
	if move == null or (status != null and status.misses_turn):
		return &""
	return OpponentChoice.kind_of(move)


## Resolve the whole turn. An action that is not available changes nothing and
## gives no events.
func submit(player_action: BattleAction) -> Array[BattleEvent]:
	if not available_actions(PLAYER).any(player_action.equals):
		return []
	# Chosen before anything happens, so that it is what enemy_intent() showed.
	var answer := _opponent_action()
	var moves: Array[StringName] = [&"", answer.move_id]
	for side in [PLAYER, OPPONENT]:
		_fighter(side).status_turn_counts = true
	match player_action.kind:
		BattleAction.Kind.WITHDRAW:
			_finish(&"withdrawn")
		BattleAction.Kind.OFFER:
			_offer_food()
		BattleAction.Kind.SWITCH:
			_switch(PLAYER, player_action.party_index, moves)
		BattleAction.Kind.MOVE:
			moves[PLAYER] = player_action.move_id
	if answer.kind == BattleAction.Kind.SWITCH:
		_has_called_back = true
		_switch(OPPONENT, answer.party_index, moves)
	if _result.is_empty():
		for side in _move_order(moves):
			if not moves[side].is_empty() and _fighter(side).can_fight():
				_use_move(side, ContentCatalog.move(moves[side]))
	if not _check_over():
		_end_turn()
	if not _check_over():
		_replace_opponent()
	return _take_events()


## The player's creature has fainted and another can take its place.
func needs_replacement() -> bool:
	return _result.is_empty() and not _fighter(PLAYER).can_fight()


## Send in another creature without using a turn. One that cannot come in
## changes nothing and gives no events.
func replace_fainted(party_index: int) -> Array[BattleEvent]:
	if not needs_replacement() or not _can_enter(PLAYER, party_index):
		return []
	_enter(PLAYER, party_index)
	_look_at_each_other()
	return _take_events()


## Empty while the battle goes on, then won, lost, withdrawn or befriended.
func result() -> StringName:
	return _result


## The battle between two turns, as plain data that JSON can hold.
func to_dict() -> Dictionary:
	# SaveData already knows how to write and check creatures.
	var creatures := SaveData.new()
	creatures.party = _creatures(PLAYER)
	creatures.sanctuary = _creatures(OPPONENT)
	creatures.region = ContentCatalog.REGIONS[0]
	var fighters := _parties.map(func(party: Array) -> Array:
		return party.map(func(fighter: BattleFighter) -> Dictionary: return fighter.to_dict())
	)
	var welcomes := _welcomes.map(func(welcome: Dictionary) -> Dictionary:
		return {} if welcome.is_empty() else {"amount": welcome.amount, "cause": String(welcome.cause)}
	)
	return {
		"kind": _kind,
		"active": _active.duplicate(),
		"result": String(_result),
		"has_called_back": _has_called_back,
		"welcomes": welcomes,
		"creatures": creatures.encode(),
		"fighters": fighters,
	}


## The battle that to_dict() described, with its own copies of the creatures, or
## null if they cannot be read.
static func from_dict(data: Dictionary) -> BattleState:
	var creatures := SaveData.decode(data["creatures"])
	if creatures.problem != SaveData.Problem.NONE:
		return null
	var state := BattleState.new()
	state._kind = int(data["kind"]) as Kind
	state._result = StringName(data["result"])
	state._has_called_back = data["has_called_back"]
	state._set_parties(creatures.party, creatures.sanctuary)
	for side in [PLAYER, OPPONENT]:
		state._active[side] = int(data["active"][side])
		var welcome: Dictionary = data["welcomes"][side]
		if not welcome.is_empty():
			state._welcomes[side] = {"amount": float(welcome["amount"]), "cause": StringName(welcome["cause"])}
		var party := state._parties[side]
		for index in party.size():
			party[index] = BattleFighter.from_dict(data["fighters"][side][index], party[index].creature)
	return state


# --- Who is where ---


func _set_parties(player_party: Array[CreatureInstance], enemy_party: Array[CreatureInstance]) -> void:
	for creature in player_party:
		_parties[PLAYER].append(BattleFighter.new(creature))
	for creature in enemy_party:
		_parties[OPPONENT].append(BattleFighter.new(creature))


func _fighter(side: int) -> BattleFighter:
	return _parties[side][_active[side]]


func _creatures(side: int) -> Array[CreatureInstance]:
	var result: Array[CreatureInstance] = []
	for fighter: BattleFighter in _parties[side]:
		result.append(fighter.creature)
	return result


func _can_enter(side: int, index: int) -> bool:
	var party := _parties[side]
	return index >= 0 and index < party.size() and index != _active[side] and party[index].can_fight()


## The first creature in party order that can battle, or -1.
func _next_able(side: int) -> int:
	return _parties[side].find_custom(func(fighter: BattleFighter) -> bool: return fighter.can_fight())


## Its status lets it neither switch nor withdraw.
func _is_held(side: int) -> bool:
	var status := _fighter(side).status_definition()
	return status != null and status.blocks_switch


## Who comes in by choice `is_fresh`: blows hurt it less this turn, and its first technique
## hits harder. Nobody is who comes in for one that fell.
func _enter(side: int, index: int, is_fresh := false) -> void:
	_fighter(side).leave_field()
	_active[side] = index
	var fighter := _fighter(side)
	fighter.is_new = true
	if is_fresh:
		fighter.guard = BattleRules.FRESH_GUARD
		fighter.charge = BattleRules.FRESH_CHARGE
	_add(&"entered", side, {
		"index": index, "hp": fighter.creature.current_hp, "status": fighter.creature.status, "fresh": is_fresh,
	})
	var welcome := _welcomes[side]
	_welcomes[side] = {}
	if not welcome.is_empty() and fighter.creature.current_hp < fighter.creature.max_hp():
		_heal(side, welcome.amount, welcome.cause)


## Traits that work on entering. They wait until both sides have a creature
## standing, so nobody misses the one it was meant for.
func _look_at_each_other() -> void:
	if not _fighter(PLAYER).can_fight() or not _fighter(OPPONENT).can_fight():
		return
	for side in [PLAYER, OPPONENT]:
		var fighter := _fighter(side)
		if not fighter.is_new:
			continue
		fighter.is_new = false
		var enter_trait := fighter.working_trait(TraitDefinition.Hook.ENTER)
		if enter_trait != null:
			var target: int = side if enter_trait.on_self else 1 - side
			_change_stage(target, enter_trait.stat, int(enter_trait.amount), enter_trait.id)


## A creature of this side changes places. If the other side has chosen a move that
## punishes this, it strikes the one that leaves and has then used its move.
func _switch(side: int, index: int, moves: Array[StringName]) -> void:
	var other := 1 - side
	var move := ContentCatalog.move(moves[other])
	if move != null and move.has_effect(MoveEffect.Kind.PUNISH_SWITCH):
		moves[other] = &""
		_use_move(other, move, true)
	_add(&"left", side, {"index": _active[side]})
	_enter(side, index, true)
	_look_at_each_other()


func _replace_opponent() -> void:
	if not _fighter(OPPONENT).can_fight():
		_enter(OPPONENT, _next_able(OPPONENT))
		_look_at_each_other()


# --- Moves ---


## What it could use now. Drowsy ones are allowed to try.
func _usable_moves(side: int) -> Array[StringName]:
	var fighter := _fighter(side)
	var status := fighter.status_definition()
	var result: Array[StringName] = []
	for id in fighter.creature.equipped_moves:
		if not (status != null and status.blocks_instinct and ContentCatalog.move(id).is_instinct):
			result.append(id)
	return result


## A move, or whom the rival sends in instead. Depends only on the state between turns, so
## it stays the same until submit(). Null when nothing is to be chosen.
func _opponent_action() -> BattleAction:
	if not _result.is_empty() or needs_replacement():
		return null
	if _kind == Kind.RIVAL and not _has_called_back and not _is_held(OPPONENT):
		var better := OpponentChoice.better_partner(_parties[OPPONENT], _active[OPPONENT], _fighter(PLAYER))
		if better >= 0:
			return BattleAction.switch_to(better)
	return BattleAction.use_move(
		OpponentChoice.choose(_fighter(OPPONENT), _fighter(PLAYER), _usable_moves(OPPONENT), _kind == Kind.WILD)
	)


## The sides, first to move first. On an exact tie the player's.
func _move_order(moves: Array[StringName]) -> Array[int]:
	var player_move := ContentCatalog.move(moves[PLAYER])
	var opponent_move := ContentCatalog.move(moves[OPPONENT])
	var opponent_first := false
	if player_move != null and opponent_move != null:
		var haste: Array[int] = [
			_fighter(PLAYER).priority_of(player_move), _fighter(OPPONENT).priority_of(opponent_move),
		]
		if haste[PLAYER] != haste[OPPONENT]:
			opponent_first = haste[OPPONENT] > haste[PLAYER]
		else:
			opponent_first = _fighter(OPPONENT).speed() > _fighter(PLAYER).speed()
	return [OPPONENT, PLAYER] if opponent_first else [PLAYER, OPPONENT]


func _use_move(side: int, move: MoveDefinition, is_punishing := false) -> void:
	var user := _fighter(side)
	user.last_move = move.id
	if move.is_instinct:
		user.instincts_used += 1
	else:
		user.is_hurrying = false
	var status := user.status_definition()
	if status != null and (status.misses_turn or (status.blocks_instinct and move.is_instinct)):
		# It has cost a move, so the turn counts even if the status is new.
		user.status_turn_counts = true
		_add(&"missed", side, {"move": move.id, "status": status.id})
		return
	_add(&"move", side, {"move": move.id, "kind": OpponentChoice.kind_of(move)})
	if move.power > 0 and not move.is_instinct:
		_strike(side, move, is_punishing)
	for effect in move.effects:
		var target := side if effect.on_self else 1 - side
		if _fighter(target).can_fight():
			_apply(effect, target, move.id)


func _strike(side: int, move: MoveDefinition, is_punishing: bool) -> void:
	var user := _fighter(side)
	var target := _fighter(1 - side)
	var effectiveness := BattleRules.effectiveness_against(move.affinity, target.creature.definition)
	var multiplier := effectiveness * user.charge * target.guard
	user.charge = 1.0
	var dealt := user.working_trait(TraitDefinition.Hook.DAMAGE_DEALT)
	if dealt != null and (dealt.affinity.is_empty() or dealt.affinity == move.affinity):
		multiplier *= dealt.amount
	var taken := target.working_trait(TraitDefinition.Hook.DAMAGE_TAKEN)
	if taken != null and (taken.affinity.is_empty() or taken.affinity == move.affinity):
		multiplier *= taken.amount
	var is_weakened := target.status_factor_against(move.affinity) > 1.0
	multiplier *= target.status_factor_against(move.affinity)
	if is_punishing:
		for effect in move.effects:
			if effect.kind == MoveEffect.Kind.PUNISH_SWITCH:
				multiplier *= effect.amount
	var damage := BattleRules.technique_damage(
		move.power, user.creature, target.creature, multiplier, user.attack_factor(), target.defense_factor()
	)
	_lose_hp(1 - side, damage, move.id, effectiveness, target.creature.status if is_weakened else &"")
	if target.can_fight() and target.counter > 0.0:
		target.charge = maxf(target.charge, target.counter)
		target.counter = 0.0
		_add(&"counter_charged", 1 - side, {"factor": target.charge})


## One effect of the move `cause` on the creature of `side`.
func _apply(effect: MoveEffect, side: int, cause: StringName) -> void:
	var fighter := _fighter(side)
	match effect.kind:
		MoveEffect.Kind.STAGE:
			_change_stage(side, effect.stat, int(effect.amount), cause)
		MoveEffect.Kind.STATUS:
			_give_status(side, ContentCatalog.status(effect.status), effect.turns)
		MoveEffect.Kind.HEAL:
			if effect.turns == 0:
				_heal(side, effect.amount, cause)
			else:
				fighter.heal_amount = effect.amount
				fighter.heal_turns = effect.turns
				fighter.heal_cause = cause
				_add(&"recovering", side, {"turns": effect.turns})
		MoveEffect.Kind.CLEANSE:
			_end_status(side)
		MoveEffect.Kind.GUARD:
			fighter.guard *= effect.amount
			_add(&"guarded", side, {"factor": fighter.guard})
		MoveEffect.Kind.COUNTER:
			fighter.counter = effect.amount
			_add(&"counter_ready", side, {"factor": effect.amount})
		MoveEffect.Kind.PUNISH_SWITCH:
			pass # _switch() and _strike() have seen to it.
		MoveEffect.Kind.HURRY:
			fighter.is_hurrying = true
			_add(&"hurrying", side)
		MoveEffect.Kind.WELCOME:
			_welcomes[side] = {"amount": effect.amount, "cause": cause}
			_add(&"welcome_ready", side)


func _change_stage(side: int, stat: String, amount: int, cause: StringName) -> void:
	var fighter := _fighter(side)
	var before := fighter.stage(stat)
	var after := clampi(before + amount, -BattleRules.MAX_STAGE, BattleRules.MAX_STAGE)
	fighter.stages[stat] = after
	_add(&"stage", side, {"stat": stat, "change": after - before, "stage": after, "cause": cause})


func _give_status(side: int, status: StatusDefinition, turns: int) -> void:
	var fighter := _fighter(side)
	var immunity := fighter.working_trait(TraitDefinition.Hook.STATUS_IMMUNITY)
	if immunity != null and immunity.status == status.id:
		if not fighter.seen_blocking.has(status.id):
			fighter.seen_blocking.append(status.id)
		_add(&"status_blocked", side, {"status": status.id, "trait": immunity.id})
		return
	var present := fighter.creature.status
	if not present.is_empty():
		if not status.ends.has(present):
			_add(&"status_blocked", side, {"status": status.id, "trait": &""})
			return
		_end_status(side)
	fighter.set_status(status, turns)
	_add(&"status", side, {"status": status.id})


func _end_status(side: int) -> void:
	var fighter := _fighter(side)
	if fighter.creature.status.is_empty():
		return
	_add(&"status_ended", side, {"status": fighter.creature.status})
	fighter.clear_status()


func _lose_hp(side: int, amount: int, cause: StringName, effectiveness := 1.0, weakness := &"") -> void:
	var creature := active(side)
	var lost := creature.receive_damage(amount)
	_add(&"damage", side, {
		"amount": lost, "hp": creature.current_hp, "cause": cause, "effectiveness": effectiveness,
		"weakness": weakness,
	})
	if creature.is_fainted():
		_add(&"fainted", side)


## Restore this part of maximum HP, at least 1.
func _heal(side: int, part: float, cause: StringName) -> void:
	var creature := active(side)
	var amount := mini(maxi(1, roundi(creature.max_hp() * part)), creature.max_hp() - creature.current_hp)
	creature.current_hp += amount
	_add(&"heal", side, {"amount": amount, "hp": creature.current_hp, "cause": cause})


# --- Food, the end of a turn and of the battle ---


## Any treat will do; what counts is whether the creature is ready for one.
func _offer_food() -> void:
	var condition := active(OPPONENT).definition.recruitment
	var accepted := condition != null and condition.accepts_treat(active(OPPONENT))
	var hint := condition.hint if condition != null and not accepted else ""
	_add(&"offered", OPPONENT, {"accepted": accepted, "hint": hint})
	if accepted:
		_finish(&"befriended")


func _end_turn() -> void:
	for side in [PLAYER, OPPONENT]:
		var fighter := _fighter(side)
		if fighter.can_fight():
			_end_turn_healing(side)
			_end_turn_status(side)
		fighter.end_turn()


func _end_turn_healing(side: int) -> void:
	var fighter := _fighter(side)
	if fighter.heal_turns > 0:
		fighter.heal_turns -= 1
		_heal(side, fighter.heal_amount, fighter.heal_cause)
	var healing_trait := fighter.working_trait(TraitDefinition.Hook.TURN_END)
	if healing_trait != null and fighter.creature.current_hp < fighter.creature.max_hp():
		_heal(side, healing_trait.amount, healing_trait.id)


func _end_turn_status(side: int) -> void:
	var fighter := _fighter(side)
	var status := fighter.status_definition()
	if status == null:
		return
	if status.hp_loss > 0:
		fighter.status_hp_turns += 1
		_lose_hp(side, BattleRules.status_hp_loss(status, fighter.creature.max_hp(), fighter.status_hp_turns), status.id)
	if fighter.can_fight() and fighter.status_turns_left > 0 and fighter.status_turn_counts:
		fighter.status_turns_left -= 1
		if fighter.status_turns_left == 0:
			_end_status(side)


## Whether the battle is over, ending it if a whole party has fainted. If both
## have, the player has nobody left to go on with and has lost.
func _check_over() -> bool:
	if _result.is_empty():
		if _next_able(PLAYER) < 0:
			_finish(&"lost")
		elif _next_able(OPPONENT) < 0:
			_finish(&"won")
	return not _result.is_empty()


## Statuses that do not outlast a battle end here, without an event.
func _finish(battle_result: StringName) -> void:
	_result = battle_result
	for party in _parties:
		for fighter: BattleFighter in party:
			fighter.leave_field()
			var status := fighter.status_definition()
			if status != null and not status.lasts_after_battle:
				fighter.clear_status()
	_add(&"ended", PLAYER, {"result": battle_result})


func _add(kind: StringName, side: int, data := {}) -> void:
	_events.append(BattleEvent.new(kind, side, data))


func _take_events() -> Array[BattleEvent]:
	var taken := _events
	_events = []
	return taken
