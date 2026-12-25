class_name CreatureInstance
extends Wearer

const MAX_TECHNIQUES := 3

var definition: CreatureDefinition
var nickname: String
var level: int
var current_hp: int
## EXP gathered since reaching this level.
var experience := 0
## MoveDefinition IDs, in the order they were learned.
var known_moves: Array[StringName] = []
## The moves for battle: up to three techniques, then one Instinct. Change them
## with equip().
var equipped_moves: Array[StringName] = []
## A StatusDefinition ID, or empty.
var status: StringName
## It has tended somebody since the last rest, see Tending.
var has_tended := false


func _init(creature_definition: CreatureDefinition, creature_level: int, given_name := "") -> void:
	definition = creature_definition
	level = creature_level
	nickname = given_name if not given_name.is_empty() else definition.species_name
	current_hp = max_hp()
	known_moves = definition.moves_by(level)
	equipped_moves = _latest_moves()


func max_hp() -> int:
	return definition.max_hp_at(level)


## Attack, defense and speed at its level, as CreatureDefinition grows them.
func attack() -> int:
	return definition.attack_at(level)


func defense() -> int:
	return definition.defense_at(level)


func speed() -> int:
	return definition.speed_at(level)


func is_fainted() -> bool:
	return current_hp <= 0


func is_hp_at_most(part: float) -> bool:
	# The margin is for products such as 0.7 * 70, which come out just too small.
	return current_hp <= max_hp() * part + 0.001


func receive_damage(amount: int) -> int:
	var previous := current_hp
	current_hp = maxi(0, current_hp - maxi(amount, 0))
	return previous - current_hp


## A full rest: HP and status, and it can tend again.
func heal() -> void:
	current_hp = max_hp()
	status = &""
	has_tended = false


## EXP needed to leave the present level.
func experience_to_next_level() -> int:
	return definition.base_exp + 250 * (level - 1)


## Learn a move. It is equipped only if there is a free place for it.
func learn(move_id: StringName) -> bool:
	if ContentCatalog.move(move_id) == null or known_moves.has(move_id):
		return false
	known_moves.append(move_id)
	equip(equipped_moves + ([move_id] as Array[StringName]))
	return true


## Equip these moves instead of the present ones. They must be known and
## different: one to three techniques and exactly one Instinct, in any order.
func equip(move_ids: Array[StringName]) -> bool:
	var techniques: Array[StringName] = []
	var instincts: Array[StringName] = []
	for move_id in move_ids:
		var move := ContentCatalog.move(move_id)
		if move == null or not known_moves.has(move_id) or move_ids.count(move_id) > 1:
			return false
		if move.is_instinct:
			instincts.append(move_id)
		else:
			techniques.append(move_id)
	if techniques.is_empty() or techniques.size() > MAX_TECHNIQUES or instincts.size() != 1:
		return false
	equipped_moves = techniques + instincts
	return true


## The last three techniques and the last Instinct it learned.
func _latest_moves() -> Array[StringName]:
	var techniques: Array[StringName] = []
	var instincts: Array[StringName] = []
	for move_id in known_moves:
		var move := ContentCatalog.move(move_id)
		if move != null:
			(instincts if move.is_instinct else techniques).append(move_id)
	return techniques.slice(-MAX_TECHNIQUES) + instincts.slice(-1)


func called() -> String:
	return nickname


func has_place(point_name: StringName) -> bool:
	return AttachmentPoints.point(definition.id, &"idle", 0, point_name) != null
