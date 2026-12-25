class_name SaveData
extends RefCounted
## What a save holds, and its conversion to and from a plain dictionary.
##
## Content is stored by stable ID. Nothing here knows about scenes or files.

enum Problem { NONE, UNREADABLE, NEWER_VERSION, UNKNOWN_ID }

const VERSION := 2
const MAX_PARTY_SIZE := 6
## JSON numbers are doubles; whole numbers are exact only up to here.
const MAX_WHOLE_NUMBER := 9007199254740992.0

## The first creature is the one that battles.
var party: Array[CreatureInstance] = []
## Friends who stay beside the clinic.
var sanctuary: Array[CreatureInstance] = []
var inventory: Array[InventoryEntry] = []
var world := WorldState.new()
var region: StringName
var player_position := Vector2.ZERO
## The packs that were on: ID -> name. Only for the player to know. What a pack changes is not in a save.
var packs: Dictionary[String, String] = {}
## Why decode() failed. The other fields are meaningless unless this is NONE.
var problem := Problem.NONE


func encode() -> Dictionary:
	var items := []
	for entry in inventory:
		items.append({"item": String(entry.definition.id), "quantity": entry.quantity})
	var result := {
		"version": VERSION,
		"party": party.map(_encode_creature),
		"sanctuary": sanctuary.map(_encode_creature),
		"inventory": items,
		"player": {
			"region": String(region),
			"position": [player_position.x, player_position.y],
		},
		"world": world.encode(),
	}
	if not packs.is_empty():
		result["packs"] = packs
	return result


static func _encode_creature(creature: CreatureInstance) -> Dictionary:
	var cosmetics := {}
	for point_name in creature.cosmetics:
		cosmetics[String(point_name)] = String(creature.cosmetics[point_name])
	var given_name := creature.nickname
	return {
		"species": String(creature.definition.id),
		# Empty when unnamed, so a species can be renamed later.
		"given_name": "" if given_name == creature.definition.species_name else given_name,
		"level": creature.level,
		"experience": creature.experience,
		"hp": creature.current_hp,
		"status": String(creature.status),
		"tended": creature.has_tended,
		"known_moves": creature.known_moves.map(func(id: StringName) -> String: return String(id)),
		"equipped_moves": creature.equipped_moves.map(func(id: StringName) -> String: return String(id)),
		"cosmetics": cosmetics,
	}


## Read parsed JSON of any schema version. Check `problem` on the result.
static func decode(raw: Variant) -> SaveData:
	var save := SaveData.new()
	save.problem = save._decode(raw)
	return save


func _decode(raw: Variant) -> Problem:
	if not raw is Dictionary:
		return Problem.UNREADABLE
	var version = _whole_number(raw.get("version"))
	if version == null:
		return Problem.UNREADABLE
	if version > VERSION:
		return Problem.NEWER_VERSION
	var data := SaveMigrations.upgrade(raw, version, VERSION)

	var creatures = data.get("party")
	var friends = data.get("sanctuary")
	var items = data.get("inventory")
	var player = data.get("player")
	var facts = data.get("world")
	if not creatures is Array or not friends is Array or not items is Array:
		return Problem.UNREADABLE
	if not player is Dictionary or not facts is Dictionary:
		return Problem.UNREADABLE
	if creatures.is_empty() or creatures.size() > MAX_PARTY_SIZE:
		return Problem.UNREADABLE
	for value in creatures:
		var creature_problem := _decode_creature(value, party)
		if creature_problem != Problem.NONE:
			return creature_problem
	for value in friends:
		var friend_problem := _decode_creature(value, sanctuary)
		if friend_problem != Problem.NONE:
			return friend_problem
	for value in items:
		var item_problem := _decode_item(value)
		if item_problem != Problem.NONE:
			return item_problem
	world = WorldState.decode(facts)
	_decode_packs(data.get("packs"))
	return _decode_player(player)


func _decode_creature(value: Variant, into: Array[CreatureInstance]) -> Problem:
	if not value is Dictionary:
		return Problem.UNREADABLE
	var species = value.get("species")
	var given_name = value.get("given_name")
	var level = _whole_number(value.get("level"))
	var hp = _whole_number(value.get("hp"))
	var experience = _whole_number(value.get("experience"))
	var status = value.get("status")
	var cosmetics = value.get("cosmetics")
	# Not in saves from before friends could tend each other.
	var has_tended = value.get("tended", false)
	if not has_tended is bool:
		return Problem.UNREADABLE
	if not species is String or not given_name is String or not cosmetics is Dictionary:
		return Problem.UNREADABLE
	if level == null or level < 1 or hp == null or experience == null or not status is String:
		return Problem.UNREADABLE
	var definition := ContentCatalog.creature(StringName(species))
	if definition == null:
		return Problem.UNKNOWN_ID
	if not status.is_empty() and ContentCatalog.status(StringName(status)) == null:
		return Problem.UNKNOWN_ID
	var creature := CreatureInstance.new(definition, level, given_name)
	creature.current_hp = clampi(hp, 0, creature.max_hp())
	creature.experience = maxi(experience, 0)
	creature.status = StringName(status)
	creature.has_tended = has_tended
	var move_problem := _decode_moves(value, creature)
	if move_problem != Problem.NONE:
		return move_problem
	for point_name in cosmetics:
		var accessory = cosmetics[point_name]
		if not accessory is String:
			return Problem.UNREADABLE
		var expected_point := AttachmentPoints.accessory_point(StringName(accessory))
		if expected_point.is_empty():
			return Problem.UNKNOWN_ID
		if String(expected_point) != point_name or not creature.wear(StringName(accessory)):
			return Problem.UNREADABLE
	into.append(creature)
	return Problem.NONE


## What a creature knows is kept as saved, even if its species no longer
## teaches it.
func _decode_moves(value: Dictionary, creature: CreatureInstance) -> Problem:
	var lists: Array[Array] = []
	for key in ["known_moves", "equipped_moves"]:
		var saved = value.get(key)
		if not saved is Array:
			return Problem.UNREADABLE
		var ids: Array[StringName] = []
		for id in saved:
			if not id is String or ids.has(StringName(id)):
				return Problem.UNREADABLE
			if ContentCatalog.move(StringName(id)) == null:
				return Problem.UNKNOWN_ID
			ids.append(StringName(id))
		lists.append(ids)
	creature.known_moves = lists[0]
	return Problem.NONE if creature.equip(lists[1]) else Problem.UNREADABLE


func _decode_item(value: Variant) -> Problem:
	if not value is Dictionary:
		return Problem.UNREADABLE
	var id = value.get("item")
	var quantity = _whole_number(value.get("quantity"))
	if not id is String or quantity == null:
		return Problem.UNREADABLE
	var definition := ContentCatalog.item(StringName(id))
	if definition == null:
		return Problem.UNKNOWN_ID
	for entry in inventory:
		if entry.definition == definition:
			return Problem.UNREADABLE
	# InventoryEntry clamps to the authored stack limit.
	var entry := InventoryEntry.new(definition, quantity)
	if entry.quantity > 0:
		inventory.append(entry)
	return Problem.NONE


## Not in every save, and no reason to refuse one.
func _decode_packs(value: Variant) -> void:
	if value is Dictionary:
		for id: Variant in value:
			if id is String and value[id] is String:
				packs[id] = value[id].left(PackFile.LONGEST_NAME)


func _decode_player(value: Dictionary) -> Problem:
	var region_id = value.get("region")
	var position = value.get("position")
	if not region_id is String or not position is Array or position.size() != 2:
		return Problem.UNREADABLE
	for coordinate in position:
		if not coordinate is float and not coordinate is int:
			return Problem.UNREADABLE
	region = StringName(region_id)
	if not ContentCatalog.REGIONS.has(region):
		return Problem.UNKNOWN_ID
	player_position = Vector2(position[0], position[1])
	return Problem.NONE if player_position.is_finite() else Problem.UNREADABLE


## The value as an int, or null if it is not an exact whole number.
static func _whole_number(value: Variant) -> Variant:
	if value is int:
		return value
	if value is float and absf(value) <= MAX_WHOLE_NUMBER and value == floorf(value):
		return int(value)
	return null
