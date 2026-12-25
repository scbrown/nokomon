class_name BattleRules
extends RefCounted
## The sums of a battle. Nothing here is random or knows about turns.

const MAX_STAGE := 3
## Whoever is sent in by choice is fresh: in that turn blows do so much of their damage, and
## its first technique does so many times its own.
const FRESH_GUARD := 0.25
const FRESH_CHARGE := 1.5
## Of a technique that HURRY has made ready. No move has more.
const HURRY_PRIORITY := 10


## `multiplier` is affinity and everything else that scales the result. The two
## factors are stages and statuses. The one for attack multiplies the damage and
## the one for defense divides it, never the statistic: so a stage is worth the
## same share of every technique, where a scaled statistic would leave almost
## nothing of a weak one.
static func technique_damage(
	power: int,
	attacker: CreatureInstance,
	defender: CreatureInstance,
	multiplier := 1.0,
	attack_factor := 1.0,
	defense_factor := 1.0
) -> int:
	var attack := power + attacker.definition.attack + attacker.level
	var base := maxi(1, attack - defender.definition.defense - defender.level)
	return maxi(1, roundi(base * attack_factor / defense_factor * multiplier))


## What a statistic is multiplied by at this stage, from -3 to +3.
static func stage_factor(stage: int) -> float:
	var steps := clampi(stage, -MAX_STAGE, MAX_STAGE)
	return (2.0 + steps) / 2.0 if steps >= 0 else 2.0 / (2.0 - steps)


## Double if the attacking affinity is strong against the defending one, half if
## the defending one resists the attacking one. Both can apply.
static func effectiveness(attack_affinity: StringName, defense_affinity: StringName) -> float:
	var attacking := ContentCatalog.affinity(attack_affinity)
	var defending := ContentCatalog.affinity(defense_affinity)
	var result := 1.0
	if attacking != null and attacking.strong_against.has(defense_affinity):
		result *= 2.0
	if defending != null and defending.resists.has(attack_affinity):
		result *= 0.5
	return result


static func effectiveness_against(attack_affinity: StringName, defender: CreatureDefinition) -> float:
	var result := 1.0
	for defense_affinity in defender.affinities():
		result *= effectiveness(attack_affinity, defense_affinity)
	return result


## How `creature` and `foe` suit each other by affinity alone, which everybody can see: the
## best that it can do, compared with the best that it has to fear. 1 is even.
static func advantage(creature: CreatureInstance, foe: CreatureInstance) -> float:
	return _best_effect(creature, foe) / _best_effect(foe, creature)


static func _best_effect(attacker: CreatureInstance, target: CreatureInstance) -> float:
	var best := 0.0
	for affinity in attacker.definition.affinities():
		best = maxf(best, effectiveness_against(affinity, target.definition))
	return best


## HP lost to a status at the end of a turn. `turn` is 1 on the first one.
static func status_hp_loss(status: StatusDefinition, max_hp: int, turn: int) -> int:
	if status.hp_loss <= 0:
		return 0
	var parts := mini(status.hp_loss + status.hp_loss_growth * (turn - 1), status.hp_loss_most)
	return maxi(1, max_hp * parts / status.hp_loss_of)
