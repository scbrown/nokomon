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
##
## A rival also calls back somebody who is badly matched, once in a battle, see
## better_partner().
##
## When an Instinct helps, and what a technique is worth beside its power, depends on the
## temper of its species, a TemperDefinition.

const STRIKE := &"strike"
const GUARD := &"guard"
const HINDER := &"hinder"
const RECOVER := &"recover"
## No move: it goes back, and another comes in.
const SWITCH := &"switch"

const MOST_INSTINCTS := 3
const LOW_HP := 0.5
## Whoever has no more than this stays and goes on as long as it can.
const TIRED_HP := 0.34
## The other one has to suit so many times better.
const CLEARLY_BETTER := 2.0
## Whoever suits less than this is lost there: anybody who suits clearly better is welcome.
const HOPELESS := 0.5
## How the tests' players count a status or a lowered stage. Opponents have their temper.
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


## What the species of this creature counts for how much.
static func temper_of(creature: CreatureInstance) -> TemperDefinition:
	return ContentCatalog.temper(creature.definition.temper)


## The move ID, or empty when there is none to choose from.
static func choose(me: BattleFighter, foe: BattleFighter, move_ids: Array[StringName], is_wild := false) -> StringName:
	var temper := temper_of(me.creature)
	var best: StringName
	var best_worth := -INF
	for id in move_ids:
		var move := ContentCatalog.move(id)
		if move.is_instinct:
			if _may_use_instinct(id, me, temper, is_wild) and _instinct_helps(move, me, foe, temper):
				return id
			continue
		var worth := move.power * BattleRules.effectiveness_against(move.affinity, foe.creature.definition)
		worth *= foe.status_factor_against(move.affinity)
		if move.effects.any(func(effect: MoveEffect) -> bool: return _hinders(effect, foe)):
			worth += temper.weak_hinder_worth if me.is_hp_at_most(LOW_HP) else temper.hinder_worth
		worth -= temper.cost_worth * move.effects.filter(_costs).size()
		if id == me.last_move:
			worth += temper.repeat_worth
		if worth > best_worth:
			best = id
			best_worth = worth
	return best


## The place in the party of whoever suits best against `foe`, for one who has the worse of
## it, or -1 if nobody is worth the turn: that is somebody who has the better of `foe`, or for
## a hopeless one anybody who suits clearly better.
static func better_partner(party: Array, active: int, foe: BattleFighter) -> int:
	var me: BattleFighter = party[active]
	var mine := BattleRules.advantage(me.creature, foe.creature)
	if mine >= 1.0 or me.is_hp_at_most(TIRED_HP):
		return -1
	var best := -1
	var best_advantage := 0.0
	for index in party.size():
		var other: BattleFighter = party[index]
		if index == active or other.is_hp_at_most(TIRED_HP):
			continue
		var advantage := BattleRules.advantage(other.creature, foe.creature)
		var is_worth_it := advantage > 1.0 or (mine < HOPELESS and advantage >= CLEARLY_BETTER * mine)
		if is_worth_it and advantage > best_advantage:
			best = index
			best_advantage = advantage
	return best


static func _may_use_instinct(id: StringName, me: BattleFighter, temper: TemperDefinition, is_wild: bool) -> bool:
	if me.is_hp_at_most(temper.instincts_above):
		return false
	if is_wild and kind_of(ContentCatalog.move(id)) == RECOVER:
		return false
	return id != me.last_move and me.instincts_used < MOST_INSTINCTS


static func _instinct_helps(
	move: MoveDefinition, me: BattleFighter, foe: BattleFighter, temper: TemperDefinition
) -> bool:
	match kind_of(move):
		RECOVER:
			var heals := move.has_effect(MoveEffect.Kind.HEAL) and me.heal_turns == 0
			var cleanses := move.has_effect(MoveEffect.Kind.CLEANSE)
			return (heals and me.is_hp_at_most(temper.heals_from)) or (cleanses and not me.creature.status.is_empty())
		HINDER:
			return move.effects.any(func(effect: MoveEffect) -> bool: return _hinders(effect, foe))
	if move.has_effect(MoveEffect.Kind.GUARD):
		return me.is_hp_at_most(temper.guards_from)
	if move.has_effect(MoveEffect.Kind.COUNTER):
		return me.is_hp_at_most(temper.guards_from) and me.charge == 1.0
	# It only raises stages. Once is enough, and only while it is healthy.
	return not me.is_hp_at_most(LOW_HP) and move.effects.any(
		func(effect: MoveEffect) -> bool: return effect.kind == MoveEffect.Kind.STAGE and me.stage(effect.stat) == 0
	)


## Whether a technique with this effect leaves its user worse off.
static func _costs(effect: MoveEffect) -> bool:
	return effect.on_self and effect.kind == MoveEffect.Kind.STAGE and effect.amount < 0.0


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
