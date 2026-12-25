class_name BattleFighter
extends RefCounted
## A creature and what the battle remembers about it. Only BattleState changes it.

var creature: CreatureInstance

# These stay while the creature is on the bench.

## Turns until its status ends by itself; 0 when it does not.
var status_turns_left := 0
## How many times the status has taken HP.
var status_hp_turns := 0
## Statuses that its trait was seen to block.
var seen_blocking: Array[StringName] = []

# These last until it leaves the field.

## Stage of attack, defense and speed; absent is 0.
var stages: Dictionary[String, int] = {}
## The move it used last.
var last_move: StringName
## How often it has used an Instinct.
var instincts_used := 0
## The part of maximum HP restored at the end of each of `heal_turns` turns.
var heal_amount := 0.0
var heal_turns := 0
var heal_cause: StringName
## Its next technique deals this many times the damage.
var charge := 1.0
## Its next technique comes before everything else.
var is_hurrying := false
## It came in and its trait has not yet looked at who stands opposite.
var is_new := false

# These last for one turn, so they are never saved.

## Damage taken is multiplied by this.
var guard := 1.0
## What `charge` becomes if a technique hits it this turn; 0 without a counter.
var counter := 0.0
## Whether this turn is one of the status's turns.
var status_turn_counts := false


func _init(fighting_creature: CreatureInstance) -> void:
	creature = fighting_creature
	var status := status_definition()
	if status != null:
		status_turns_left = status.turns


func can_fight() -> bool:
	return not creature.is_fainted()


## Null when it has none.
func status_definition() -> StatusDefinition:
	return ContentCatalog.status(creature.status)


## Null when its species has none.
func trait_definition() -> TraitDefinition:
	return ContentCatalog.creature_trait(creature.definition.trait_id)


## Its trait if it has this hook and works at the present HP, otherwise null.
func working_trait(hook: TraitDefinition.Hook) -> TraitDefinition:
	var definition := trait_definition()
	if definition == null or definition.hook != hook or not is_hp_at_most(definition.hp_at_most):
		return null
	return definition


func is_hp_at_most(part: float) -> bool:
	return creature.is_hp_at_most(part)


func stage(stat: String) -> int:
	return stages.get(stat, 0)


## How much harder techniques of this affinity hit because of its status.
func status_factor_against(affinity: StringName) -> float:
	var status := status_definition()
	return status.weak_factor if status != null and status.weak_to == affinity else 1.0


func attack_factor() -> float:
	var status := status_definition()
	return BattleRules.stage_factor(stage("attack")) * (status.attack_factor if status != null else 1.0)


func defense_factor() -> float:
	return BattleRules.stage_factor(stage("defense"))


## Whose move is higher goes first.
func priority_of(move: MoveDefinition) -> int:
	return BattleRules.HURRY_PRIORITY if is_hurrying and not move.is_instinct else move.priority


## Like attack and defense, speed grows with the level.
func speed() -> float:
	var status := status_definition()
	var factor := status.speed_factor if status != null else 1.0
	return (creature.definition.speed + creature.level) * BattleRules.stage_factor(stage("speed")) * factor


func set_status(status: StatusDefinition, turns: int) -> void:
	creature.status = status.id
	status_turns_left = turns if turns > 0 else status.turns
	status_hp_turns = 0
	status_turn_counts = false


func clear_status() -> void:
	creature.status = &""
	status_turns_left = 0
	status_hp_turns = 0
	status_turn_counts = false


## Forget everything that ends when it leaves the field.
func leave_field() -> void:
	stages.clear()
	last_move = &""
	instincts_used = 0
	heal_amount = 0.0
	heal_turns = 0
	heal_cause = &""
	charge = 1.0
	is_hurrying = false
	is_new = false
	end_turn()


## Forget everything that ends with the turn.
func end_turn() -> void:
	guard = 1.0
	counter = 0.0
	status_turn_counts = false


## Everything but the creature itself, for a turn that has not begun.
func to_dict() -> Dictionary:
	return {
		"status_turns_left": status_turns_left,
		"status_hp_turns": status_hp_turns,
		"seen_blocking": seen_blocking.map(func(id: StringName) -> String: return String(id)),
		"stages": stages.duplicate(),
		"last_move": String(last_move),
		"instincts_used": instincts_used,
		"heal_amount": heal_amount,
		"heal_turns": heal_turns,
		"heal_cause": String(heal_cause),
		"charge": charge,
		"is_hurrying": is_hurrying,
		"is_new": is_new,
	}


static func from_dict(data: Dictionary, fighting_creature: CreatureInstance) -> BattleFighter:
	var fighter := BattleFighter.new(fighting_creature)
	fighter.status_turns_left = int(data["status_turns_left"])
	fighter.status_hp_turns = int(data["status_hp_turns"])
	for id: String in data["seen_blocking"]:
		fighter.seen_blocking.append(StringName(id))
	for stat: String in data["stages"]:
		fighter.stages[stat] = int(data["stages"][stat])
	fighter.last_move = StringName(data["last_move"])
	fighter.instincts_used = int(data["instincts_used"])
	fighter.heal_amount = data["heal_amount"]
	fighter.heal_turns = int(data["heal_turns"])
	fighter.heal_cause = StringName(data["heal_cause"])
	fighter.charge = data["charge"]
	fighter.is_hurrying = data["is_hurrying"]
	fighter.is_new = data["is_new"]
	return fighter
