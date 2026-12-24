class_name ProgressRules
extends RefCounted
## EXP, levels, moves and evolution. Nothing here knows about screens or saves.

## EXP for defeating or befriending a creature, for each of its levels.
const EXP_PER_LEVEL := 170
## In halves: 1x, 1.5x and 2x.
const KIND_HALVES: Dictionary[BattleState.Kind, int] = {
	BattleState.Kind.WILD: 2,
	BattleState.Kind.RIVAL: 3,
	BattleState.Kind.GUARDIAN: 4,
}


## What evolving changed besides the species.
class Evolution:
	extends RefCounted
	var new_moves: Array[StringName] = []
	## Accessory IDs the new form cannot wear.
	var taken_off: Array[StringName] = []


## EXP for a creature that fought. Defeating and befriending count the same.
static func award(opponents: Array[CreatureInstance], kind: BattleState.Kind) -> int:
	var levels := 0
	for opponent in opponents:
		levels += opponent.level
	return EXP_PER_LEVEL * levels * KIND_HALVES[kind] / 2


## Give the whole party its EXP: all of it to those who fought, half to the
## rest, none to the fainted. A friend made in this battle is left out.
static func share(
	party: Array[CreatureInstance],
	fighters: Array[CreatureInstance],
	opponents: Array[CreatureInstance],
	kind: BattleState.Kind
) -> Array[ProgressGain]:
	var full := award(opponents, kind)
	var result: Array[ProgressGain] = []
	for creature in party:
		if opponents.has(creature):
			continue
		var amount := full if fighters.has(creature) else full / 2
		result.append(gain(creature, 0 if creature.is_fainted() else amount))
	return result


## Add EXP, and every level that comes with it.
static func gain(creature: CreatureInstance, amount: int) -> ProgressGain:
	var result := ProgressGain.new()
	result.creature = creature
	result.experience = maxi(amount, 0)
	var left := result.experience
	while true:
		var needed := creature.experience_to_next_level()
		var before := creature.experience
		creature.experience += left
		if creature.experience < needed:
			result.steps.append(ProgressGain.Step.new(creature.level, needed, before, creature.experience))
			return result
		result.steps.append(ProgressGain.Step.new(creature.level, needed, mini(before, needed), needed))
		left = creature.experience - needed
		creature.experience = 0
		_level_up(creature, result)
	return result


static func _level_up(creature: CreatureInstance, result: ProgressGain) -> void:
	var added := -creature.max_hp()
	creature.level += 1
	added += creature.max_hp()
	if not creature.is_fainted():
		creature.current_hp += added
		result.hp += added
	for move_id in creature.definition.moves_at(creature.level):
		if creature.learn(move_id):
			result.new_moves.append(move_id)


## The equipped moves a new one could take the place of: the techniques for a
## technique, the Instinct for an Instinct.
static func replaceable_moves(creature: CreatureInstance, new_move: StringName) -> Array[StringName]:
	var is_instinct := ContentCatalog.move(new_move).is_instinct
	var result: Array[StringName] = []
	for move_id in creature.equipped_moves:
		if ContentCatalog.move(move_id).is_instinct == is_instinct:
			result.append(move_id)
	return result


## Equip a known move in the place of another one of its kind.
static func replace_move(creature: CreatureInstance, old_move: StringName, new_move: StringName) -> bool:
	var moves := creature.equipped_moves.duplicate()
	var index := moves.find(old_move)
	if index < 0:
		return false
	moves[index] = new_move
	return creature.equip(moves)


## The form this creature may grow into now, or null.
static func next_form(creature: CreatureInstance) -> CreatureDefinition:
	var species := creature.definition
	if species.evolves_to.is_empty() or creature.level < species.evolution_level:
		return null
	return ContentCatalog.creature(species.evolves_to)


## What it wears now and could still wear as `form`.
static func worn_as(creature: CreatureInstance, form: CreatureDefinition) -> Dictionary:
	var result := {}
	for point_name: StringName in creature.cosmetics:
		if AttachmentPoints.point(form.id, &"idle", 0, point_name) != null:
			result[point_name] = creature.cosmetics[point_name]
	return result


## Become `form`. A given name, the share of HP, the EXP and all moves are kept,
## and it learns what the new form knows at this level.
static func evolve(creature: CreatureInstance, form: CreatureDefinition) -> Evolution:
	var result := Evolution.new()
	var worn := worn_as(creature, form)
	for point_name: StringName in creature.cosmetics:
		if not worn.has(point_name):
			result.taken_off.append(creature.cosmetics[point_name])
	creature.cosmetics = worn
	# Without a name of its own it goes by its species.
	if creature.nickname == creature.definition.species_name:
		creature.nickname = form.species_name
	var hp_share := float(creature.current_hp) / creature.max_hp()
	var fainted := creature.is_fainted()
	creature.definition = form
	if not fainted:
		creature.current_hp = clampi(roundi(hp_share * creature.max_hp()), 1, creature.max_hp())
	for move_id in form.moves_by(creature.level):
		if creature.learn(move_id):
			result.new_moves.append(move_id)
	return result
