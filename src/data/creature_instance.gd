class_name CreatureInstance
extends RefCounted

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
## Worn cosmetics: attachment point -> accessory item id. Stat-neutral.
var cosmetics: Dictionary = {}


func _init(creature_definition: CreatureDefinition, creature_level: int, given_name := "") -> void:
	definition = creature_definition
	level = creature_level
	nickname = given_name if not given_name.is_empty() else definition.species_name
	current_hp = max_hp()
	known_moves = definition.moves_by(level)
	equipped_moves = _latest_moves()


func max_hp() -> int:
	return definition.base_max_hp + level * 2


func is_fainted() -> bool:
	return current_hp <= 0


func receive_damage(amount: int) -> int:
	var previous := current_hp
	current_hp = maxi(0, current_hp - maxi(amount, 0))
	return previous - current_hp


## A full rest: HP and status.
func heal() -> void:
	current_hp = max_hp()
	status = &""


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


## Can this creature wear the accessory? It needs the accessory's point.
func can_wear(accessory_id: StringName) -> bool:
	var point_name := AttachmentPoints.accessory_point(accessory_id)
	return (
		not point_name.is_empty()
		and AttachmentPoints.point(definition.id, &"idle", 0, point_name) != null
	)


## Wear the accessory, replacing any on the same point.
func wear(accessory_id: StringName) -> bool:
	if not can_wear(accessory_id):
		return false
	cosmetics[AttachmentPoints.accessory_point(accessory_id)] = accessory_id
	return true


## Take off what it wears on this attachment point.
func take_off(point_name: StringName) -> bool:
	return cosmetics.erase(point_name)
