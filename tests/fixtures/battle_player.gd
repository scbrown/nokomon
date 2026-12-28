extends RefCounted
## Somebody who plays battles, for the tests that measure how hard the game is.

enum Style {
	## Changes places when somebody else has clearly the better prospects, see _is_worth_it(),
	## heals and guards when low, and holds back when the guardian waits for a blow.
	SENSIBLE,
	## The same, but strikes the guardian while it waits.
	HEEDLESS,
	## Like SENSIBLE, but never changes places while somebody can still battle.
	STEADY,
	## Like SENSIBLE, but changes places in every turn in which it can.
	RESTLESS,
	## The same, but only in every second turn; in the others it makes a move.
	FIDGETING,
	## Strikes with any technique, whatever stands opposite, and never thinks of
	## its Instinct or of changing places.
	CARELESS,
	## Presses anything.
	RANDOM,
}

const MOST_TURNS := 200
## Whoever gets nowhere for so long lets somebody else try, and again after a while.
const LONG := 60
const TRY_FOR := 15
## Prospects have to be so many times better for a change of places to be worth the turn.
const CLEARLY_BETTER := 2.0
## Whoever has less HP than this has nothing left to be spared for.
const SPENT_HP := 0.15

## What the last battle came to.
var turns := 0
var events := 0
var fought: Array[CreatureInstance] = []
## How often the player has changed places by choice.
var switches := 0
## How often each move of the player's side was used.
var used: Dictionary[StringName, int] = {}
var _last_faint_turn := 0
var _style: Style
var _random: RandomNumberGenerator


func _init(style: Style, random: RandomNumberGenerator) -> void:
	_style = style
	_random = random


## Play to the end and return the result, or nothing if there is no end to it.
## With `wants_friend` food is offered as soon as it would be taken.
func play(
	party: Array[CreatureInstance], opponents: Array[CreatureInstance], kind: BattleState.Kind, wants_friend := false
) -> StringName:
	var battle := BattleState.create(party, opponents, kind)
	turns = 0
	_last_faint_turn = 0
	events = battle.opening_events().size()
	fought.clear()
	switches = 0
	while battle.result().is_empty() and turns < MOST_TURNS:
		if battle.needs_replacement():
			events += battle.replace_fainted(_next_partner(battle, party)).size()
			continue
		_note_fighter(battle)
		var action := _choose(battle, party, wants_friend)
		switches += int(action.kind == BattleAction.Kind.SWITCH)
		if action.kind == BattleAction.Kind.MOVE:
			used[action.move_id] = used.get(action.move_id, 0) + 1
		var played := battle.submit(action)
		events += played.size()
		turns += 1
		for event in played:
			if event.kind == &"fainted":
				_last_faint_turn = turns
		_note_fighter(battle)
	return battle.result()


func _note_fighter(battle: BattleState) -> void:
	if not fought.has(battle.active(BattleState.PLAYER)):
		fought.append(battle.active(BattleState.PLAYER))


func _choose(battle: BattleState, party: Array[CreatureInstance], wants_friend: bool) -> BattleAction:
	var actions := battle.available_actions(BattleState.PLAYER)
	if wants_friend and _would_eat(battle):
		return BattleAction.offer()
	match _style:
		Style.RANDOM:
			return actions[_random.randi_range(0, actions.size() - 1)]
		Style.CARELESS:
			var strikes := actions.filter(func(action: BattleAction) -> bool:
				return action.kind == BattleAction.Kind.MOVE and not ContentCatalog.move(action.move_id).is_instinct
			)
			return strikes[_random.randi_range(0, strikes.size() - 1)]
	# Nothing changes until the turn is played, so each of these is worked out once.
	var intent := battle.enemy_intent()
	if _style != Style.STEADY:
		var change: BattleAction
		var best := 0.0
		for action in actions:
			if action.kind == BattleAction.Kind.SWITCH:
				var worth := prospects(battle, action.party_index, intent)
				if change == null or worth > best:
					change = action
					best = worth
		if change != null and _is_worth_it(battle, best, intent):
			return change
	return BattleAction.use_move(_best_move(battle, actions, wants_friend, intent))


## Whether to change places now, for the other one with the prospects `theirs`. A sensible
## player does when those are clearly better. While the opponent does not strike, the turn
## costs little, so it is enough that they are no worse. Whoever can end it with one blow
## stays, and so does whoever is spent.
func _is_worth_it(battle: BattleState, theirs: float, intent: StringName) -> bool:
	if _style == Style.RESTLESS or (_style == Style.FIDGETING and turns % 2 == 1):
		return true
	if turns >= LONG and turns % TRY_FOR == 0:
		return true
	var me := battle._fighter(BattleState.PLAYER)
	var foe := battle._fighter(BattleState.OPPONENT)
	if me.is_hp_at_most(SPENT_HP) or _hardest(me, foe) * me.charge >= foe.creature.current_hp:
		return false
	var enough := CLEARLY_BETTER if intent == OpponentChoice.STRIKE else 1.0
	return theirs >= enough * prospects(battle, battle._active[BattleState.PLAYER], intent)


## How many of the opponent's hardest blows this one of the party can take, for each of its own
## hardest that the opponent can. Whoever would come in now has to take the first one already.
static func prospects(battle: BattleState, index: int, intent: StringName) -> float:
	var one: BattleFighter = battle._parties[BattleState.PLAYER][index]
	var foe := battle._fighter(BattleState.OPPONENT)
	var takes := _hardest(foe, one)
	var hp := float(one.creature.current_hp)
	if index != battle._active[BattleState.PLAYER] and intent == OpponentChoice.STRIKE:
		hp = maxf(0.0, hp - takes * BattleRules.FRESH_GUARD)
	return hp / takes / (foe.creature.current_hp / _hardest(one, foe))


static func _hardest(user: BattleFighter, target: BattleFighter) -> float:
	var hardest := 1.0
	for id in user.creature.equipped_moves:
		var move := ContentCatalog.move(id)
		if not move.is_instinct:
			hardest = maxf(hardest, damage(move, user, target))
	return hardest


## The same condition as in BattleState, which the creature's hints describe.
func _would_eat(battle: BattleState) -> bool:
	var foe := battle.active(BattleState.OPPONENT)
	var condition := foe.definition.recruitment
	if condition == null:
		return false
	match condition.kind:
		RecruitmentCondition.Kind.TREAT:
			return true
		RecruitmentCondition.Kind.CALM_THEN_TREAT:
			return foe.current_hp <= foe.max_hp() * condition.calm_hp
	return false


## Strikes with whatever takes the most HP, or with what punishes a change of places when one
## is announced, and uses the Instinct when that helps,
## but not twice in a row. Whoever wants a friend avoids the last blow.
func _best_move(battle: BattleState, actions: Array[BattleAction], wants_friend: bool, intent: StringName) -> StringName:
	var me := battle._fighter(BattleState.PLAYER)
	var foe := battle._fighter(BattleState.OPPONENT)
	var best: StringName
	var best_worth := -INF
	var instinct: StringName
	for action in actions:
		if action.kind != BattleAction.Kind.MOVE:
			continue
		var move := ContentCatalog.move(action.move_id)
		if move.is_instinct:
			instinct = move.id
			continue
		var worth := float(damage(move, me, foe))
		if intent == OpponentChoice.SWITCH:
			worth *= 2.0 if move.has_effect(MoveEffect.Kind.PUNISH_SWITCH) else BattleRules.FRESH_GUARD
		if worth < foe.creature.current_hp:
			for effect in move.effects:
				worth += OpponentChoice.EFFECT_WORTH if OpponentChoice._hinders(effect, foe) else 0.0
		elif wants_friend:
			worth = -worth
		if worth > best_worth:
			best = move.id
			best_worth = worth
	# Rest can give back just as much as the opponent takes. Keep striking
	# until somebody on either side faints and the odds change.
	if _style == Style.SENSIBLE and turns - _last_faint_turn >= LONG:
		return best
	if instinct.is_empty() or best_worth >= foe.creature.current_hp:
		return best
	var waits := foe.creature.definition.id == &"antlermoth" and intent == OpponentChoice.GUARD
	if waits:
		return best if _style == Style.HEEDLESS else instinct
	if me.last_move != instinct and _instinct_helps(ContentCatalog.move(instinct), me, foe):
		return instinct
	return best


## Heals from half HP down, ends a status that takes HP, hinders whoever can be
## hindered, and raises its own stages once while it is healthy.
func _instinct_helps(move: MoveDefinition, me: BattleFighter, foe: BattleFighter) -> bool:
	var is_low := me.is_hp_at_most(OpponentChoice.LOW_HP)
	var status := me.status_definition()
	for effect in move.effects:
		match effect.kind:
			MoveEffect.Kind.HEAL:
				if is_low and me.heal_turns == 0:
					return true
			MoveEffect.Kind.CLEANSE:
				if status != null and status.hp_loss > 0:
					return true
			MoveEffect.Kind.HURRY:
				if is_low and not me.is_hurrying and me.speed() < foe.speed():
					return true
			MoveEffect.Kind.STATUS:
				if OpponentChoice._hinders(effect, foe):
					return true
			MoveEffect.Kind.STAGE:
				if effect.on_self and not is_low and me.stage(effect.stat) == 0:
					return true
	return false


static func damage(move: MoveDefinition, user: BattleFighter, target: BattleFighter) -> int:
	return BattleRules.technique_damage(
		move.power, user.creature, target.creature,
		BattleRules.effectiveness_against(move.affinity, target.creature.definition)
		* target.status_factor_against(move.affinity),
		user.attack_factor(), target.defense_factor()
	)


func _next_partner(battle: BattleState, party: Array[CreatureInstance]) -> int:
	if _style != Style.CARELESS:
		return best_partner(battle, party)
	return party.find_custom(func(creature: CreatureInstance) -> bool: return not creature.is_fainted())


## The one on the bench that suits best, or -1.
static func best_partner(battle: BattleState, party: Array[CreatureInstance]) -> int:
	var best := -1
	for index in party.size():
		if party[index].is_fainted() or party[index] == battle.active(BattleState.PLAYER):
			continue
		var foe := battle.active(BattleState.OPPONENT)
		if best < 0 or BattleRules.advantage(party[index], foe) > BattleRules.advantage(party[best], foe):
			best = index
	return best


## Between battles: everybody who can tends whoever has lost the greatest share of HP.
## Returns how often that was.
static func tend_each_other(party: Array[CreatureInstance]) -> int:
	var times := 0
	for healer in party:
		var patient: CreatureInstance = null
		for creature in party:
			if creature.is_fainted() or creature.current_hp * 4 > creature.max_hp() * 3:
				continue
			if patient == null or creature.current_hp * patient.max_hp() < patient.current_hp * creature.max_hp():
				patient = creature
		if patient != null and Tending.tend(healer, patient) > 0:
			times += 1
	return times
