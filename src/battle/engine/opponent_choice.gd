class_name OpponentChoice
extends RefCounted
## How the opponent chooses its move. It knows what a player could see: both
## creatures' affinities, HP, statuses and stages, its own moves, and which
## statuses the other creature was seen to resist. It does not know the player's
## moves or choice, so its intent can be shown first.
##
## 1. It uses its Instinct when that helps now, but never twice in a row and at
##    most three times on the field: a creature that kept healing could hold out
##    for ever, because moves do not run out. Wild ones do not recover at all, so
##    that their battles stay short.
## 2. Otherwise it uses the technique with the most power, counting affinity and a
##    status that makes it worse, such as Soaked against Electric, and counting a
##    status or lowered stage that would work as a little more power.
## On a tie it takes the move that comes first.

const STRIKE := &"strike"
const GUARD := &"guard"
const HINDER := &"hinder"
const RECOVER := &"recover"

const MOST_INSTINCTS := 3
const LOW_HP := 0.5
const EFFECT_WORTH := 4.0


## The kind of a move that the player is shown. Every technique is a strike.
## Raising its own stages counts as guarding: it prepares and harms nobody.
static func kind_of(move: MoveDefinition) -> StringName:
	if not move.is_instinct:
		return STRIKE
	if move.has_effect(MoveEffect.Kind.HEAL) or move.has_effect(MoveEffect.Kind.CLEANSE):
		return RECOVER
	for effect in move.effects:
		if not effect.on_self:
			return HINDER
	return GUARD


## The move ID, or empty when there is none to choose from.
static func choose(me: BattleFighter, foe: BattleFighter, move_ids: Array[StringName], is_wild := false) -> StringName:
	var best: StringName
	var best_worth := -1.0
	for id in move_ids:
		var move := ContentCatalog.move(id)
		if move.is_instinct:
			if _may_use_instinct(id, me, is_wild) and _instinct_helps(move, me, foe):
				return id
			continue
		var worth := move.power * BattleRules.effectiveness_against(move.affinity, foe.creature.definition)
		worth *= foe.status_factor_against(move.affinity)
		if move.effects.any(func(effect: MoveEffect) -> bool: return _hinders(effect, foe)):
			worth += EFFECT_WORTH
		if worth > best_worth:
			best = id
			best_worth = worth
	return best


static func _may_use_instinct(id: StringName, me: BattleFighter, is_wild: bool) -> bool:
	if is_wild and kind_of(ContentCatalog.move(id)) == RECOVER:
		return false
	return id != me.last_move and me.instincts_used < MOST_INSTINCTS


static func _instinct_helps(move: MoveDefinition, me: BattleFighter, foe: BattleFighter) -> bool:
	var is_low := me.is_hp_at_most(LOW_HP)
	match kind_of(move):
		RECOVER:
			var heals := move.has_effect(MoveEffect.Kind.HEAL) and me.heal_turns == 0
			var cleanses := move.has_effect(MoveEffect.Kind.CLEANSE)
			return (heals and is_low) or (cleanses and not me.creature.status.is_empty())
		HINDER:
			return move.effects.any(func(effect: MoveEffect) -> bool: return _hinders(effect, foe))
	if move.has_effect(MoveEffect.Kind.GUARD):
		return is_low
	if move.has_effect(MoveEffect.Kind.COUNTER):
		return is_low and me.charge == 1.0
	# It only raises stages. Once is enough, and only while it is healthy.
	return not is_low and move.effects.any(
		func(effect: MoveEffect) -> bool: return effect.kind == MoveEffect.Kind.STAGE and me.stage(effect.stat) == 0
	)


## Whether this effect would do something bad to `foe` now.
static func _hinders(effect: MoveEffect, foe: BattleFighter) -> bool:
	if effect.on_self:
		return false
	if effect.kind == MoveEffect.Kind.STAGE:
		return effect.amount < 0.0 and foe.stage(effect.stat) >= 0
	if effect.kind != MoveEffect.Kind.STATUS or foe.seen_blocking.has(effect.status):
		return false
	var present := foe.creature.status
	return present.is_empty() or ContentCatalog.status(effect.status).ends.has(present)
