class_name ContentCatalog
extends RefCounted
## Every authored piece of content, by stable ID. Saves and other content name
## content only by these IDs.
##
## Content is found by listing its folder, so a new file needs no entry here. In
## an exported game the folders hold converted, remapped files; ResourceLoader
## still lists and loads them by their original names, DirAccess does not.

const DATA_FOLDER := "res://src/data/"
const REGIONS: Array[StringName] = [&"brassleaf_fernwood"]

## In satchel order.
static var ITEMS: Array[InventoryItemDefinition]:
	get:
		return items()

## Folder name -> { ID -> resource }, filled on first use.
static var _folders: Dictionary[String, Dictionary] = {}


static func affinity(id: StringName) -> AffinityDefinition:
	return _folder("affinities").get(id)


static func move(id: StringName) -> MoveDefinition:
	return _folder("moves").get(id)


static func status(id: StringName) -> StatusDefinition:
	return _folder("statuses").get(id)


## Not called "trait", which GDScript reserves.
static func creature_trait(id: StringName) -> TraitDefinition:
	return _folder("traits").get(id)


static func temper(id: StringName) -> TemperDefinition:
	return _folder("tempers").get(id)


static func creature(id: StringName) -> CreatureDefinition:
	return _folder("creatures").get(id)


static func adaptation(id: StringName) -> AdaptationDefinition:
	return _folder("adaptations").get(id)


static func spirit(id: StringName) -> SpiritDefinition:
	return _folder("spirits").get(id)


static func item(id: StringName) -> InventoryItemDefinition:
	return _folder("items").get(id)


static func encounter(id: StringName) -> EncounterDefinition:
	return _folder("encounters").get(id)


static func spawn(id: StringName) -> SpawnDefinition:
	return _folder("spawns").get(id)


static func affinities() -> Array[AffinityDefinition]:
	return Array(_folder("affinities").values(), TYPE_OBJECT, &"Resource", AffinityDefinition)


static func moves() -> Array[MoveDefinition]:
	return Array(_folder("moves").values(), TYPE_OBJECT, &"Resource", MoveDefinition)


static func statuses() -> Array[StatusDefinition]:
	return Array(_folder("statuses").values(), TYPE_OBJECT, &"Resource", StatusDefinition)


static func creature_traits() -> Array[TraitDefinition]:
	return Array(_folder("traits").values(), TYPE_OBJECT, &"Resource", TraitDefinition)


static func tempers() -> Array[TemperDefinition]:
	return Array(_folder("tempers").values(), TYPE_OBJECT, &"Resource", TemperDefinition)


static func creatures() -> Array[CreatureDefinition]:
	return Array(_folder("creatures").values(), TYPE_OBJECT, &"Resource", CreatureDefinition)


static func recruitment_conditions() -> Array[RecruitmentCondition]:
	return Array(_folder("recruitment").values(), TYPE_OBJECT, &"Resource", RecruitmentCondition)


static func adaptations() -> Array[AdaptationDefinition]:
	return Array(_folder("adaptations").values(), TYPE_OBJECT, &"Resource", AdaptationDefinition)


static func encounters() -> Array[EncounterDefinition]:
	return Array(_folder("encounters").values(), TYPE_OBJECT, &"Resource", EncounterDefinition)


static func spawns() -> Array[SpawnDefinition]:
	return Array(_folder("spawns").values(), TYPE_OBJECT, &"Resource", SpawnDefinition)


## In the order of the story.
static func decisions() -> Array[DecisionDefinition]:
	var result := Array(_folder("decisions").values(), TYPE_OBJECT, &"Resource", DecisionDefinition)
	result.sort_custom(
		func(left: DecisionDefinition, right: DecisionDefinition) -> bool:
			return left.sort_order < right.sort_order
	)
	return result


## In the order in which they can be met.
static func spirits() -> Array[SpiritDefinition]:
	var result := Array(_folder("spirits").values(), TYPE_OBJECT, &"Resource", SpiritDefinition)
	result.sort_custom(
		func(left: SpiritDefinition, right: SpiritDefinition) -> bool:
			return left.sort_order < right.sort_order
	)
	return result


static func items() -> Array[InventoryItemDefinition]:
	var result := Array(_folder("items").values(), TYPE_OBJECT, &"Resource", InventoryItemDefinition)
	result.sort_custom(
		func(left: InventoryItemDefinition, right: InventoryItemDefinition) -> bool:
			return left.sort_order < right.sort_order
	)
	return result


## Everything in this folder of src/data/, by ID.
static func folder(name: String) -> Dictionary:
	return _folder(name)


## The content of one folder in file name order.
static func _folder(folder: String) -> Dictionary:
	if _folders.has(folder):
		return _folders[folder]
	var path := DATA_FOLDER + folder + "/"
	var files := ResourceLoader.list_directory(path)
	files.sort()
	var result := {}
	for file in files:
		if file.get_extension() != "tres":
			continue
		var resource := load(path + file)
		if resource == null or result.has(resource.id):
			push_error("%s does not load or repeats an ID" % (path + file))
			continue
		result[resource.id] = resource
	_folders[folder] = result
	return result
