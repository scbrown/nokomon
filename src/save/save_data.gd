class_name SaveData
extends RefCounted
## What a save holds, and its conversion to and from a plain dictionary.
##
## Content is stored by stable ID. Nothing here knows about scenes or files.

enum Problem { NONE, UNREADABLE, NEWER_VERSION, UNKNOWN_ID }

const VERSION := 1
const MAX_PARTY_SIZE := 6
## JSON numbers are doubles; whole numbers are exact only up to here.
const MAX_WHOLE_NUMBER := 9007199254740992.0

## The first creature is the one that battles.
var party: Array[CreatureInstance] = []
var inventory: Array[InventoryEntry] = []
var region: StringName
var player_position := Vector2.ZERO
## Why decode() failed. The other fields are meaningless unless this is NONE.
var problem := Problem.NONE


func encode() -> Dictionary:
	var creatures := []
	for creature in party:
		var cosmetics := {}
		for point_name in creature.cosmetics:
			cosmetics[String(point_name)] = String(creature.cosmetics[point_name])
		var given_name := creature.nickname
		creatures.append({
			"species": String(creature.definition.id),
			# Empty when unnamed, so a species can be renamed later.
			"given_name": "" if given_name == creature.definition.species_name else given_name,
			"level": creature.level,
			"hp": creature.current_hp,
			"cosmetics": cosmetics,
		})
	var items := []
	for entry in inventory:
		items.append({"item": String(entry.definition.id), "quantity": entry.quantity})
	return {
		"version": VERSION,
		"party": creatures,
		"inventory": items,
		"player": {
			"region": String(region),
			"position": [player_position.x, player_position.y],
		},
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
	var items = data.get("inventory")
	var player = data.get("player")
	if not creatures is Array or not items is Array or not player is Dictionary:
		return Problem.UNREADABLE
	if creatures.is_empty() or creatures.size() > MAX_PARTY_SIZE:
		return Problem.UNREADABLE
	for value in creatures:
		var creature_problem := _decode_creature(value)
		if creature_problem != Problem.NONE:
			return creature_problem
	for value in items:
		var item_problem := _decode_item(value)
		if item_problem != Problem.NONE:
			return item_problem
	return _decode_player(player)


func _decode_creature(value: Variant) -> Problem:
	if not value is Dictionary:
		return Problem.UNREADABLE
	var species = value.get("species")
	var given_name = value.get("given_name")
	var level = _whole_number(value.get("level"))
	var hp = _whole_number(value.get("hp"))
	var cosmetics = value.get("cosmetics")
	if not species is String or not given_name is String or not cosmetics is Dictionary:
		return Problem.UNREADABLE
	if level == null or level < 1 or hp == null:
		return Problem.UNREADABLE
	var definition := ContentCatalog.creature(StringName(species))
	if definition == null:
		return Problem.UNKNOWN_ID
	var creature := CreatureInstance.new(definition, level, given_name)
	creature.current_hp = clampi(hp, 0, creature.max_hp())
	for point_name in cosmetics:
		var accessory = cosmetics[point_name]
		if not accessory is String:
			return Problem.UNREADABLE
		var expected_point := AttachmentPoints.accessory_point(StringName(accessory))
		if expected_point.is_empty():
			return Problem.UNKNOWN_ID
		if String(expected_point) != point_name or not creature.wear(StringName(accessory)):
			return Problem.UNREADABLE
	party.append(creature)
	return Problem.NONE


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
