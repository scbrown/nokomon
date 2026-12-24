class_name ContentCatalog
extends RefCounted
## Every authored creature, item and region, by stable ID. Save data names
## content only by these IDs, so content added to the game belongs here too.

const CREATURES: Array[CreatureDefinition] = [
	preload("res://src/data/creatures/ampust.tres"),
	preload("res://src/data/creatures/brackenewt.tres"),
	preload("res://src/data/creatures/cindervole.tres"),
	preload("res://src/data/creatures/gloamoth.tres"),
	preload("res://src/data/creatures/mossling.tres"),
	preload("res://src/data/creatures/srmimilghel.tres"),
]

## In satchel order.
const ITEMS: Array[InventoryItemDefinition] = [
	preload("res://src/data/items/field_journal.tres"),
	preload("res://src/data/items/wayfinder_compass.tres"),
	preload("res://src/data/items/signal_whistle.tres"),
	preload("res://src/data/items/railway_pass.tres"),
	preload("res://src/data/items/clinic_letter.tres"),
	preload("res://src/data/items/moss_biscuit.tres"),
	preload("res://src/data/items/honeyed_seed.tres"),
	preload("res://src/data/items/copper_goggles.tres"),
	preload("res://src/data/items/green_neckerchief.tres"),
	preload("res://src/data/items/copper_scrap.tres"),
	preload("res://src/data/items/ghostcap_spores.tres"),
]

const REGIONS: Array[StringName] = [&"brassleaf_fernwood"]


static func creature(id: StringName) -> CreatureDefinition:
	for definition in CREATURES:
		if definition.id == id:
			return definition
	return null


static func item(id: StringName) -> InventoryItemDefinition:
	for definition in ITEMS:
		if definition.id == id:
			return definition
	return null
