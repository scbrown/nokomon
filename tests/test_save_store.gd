extends SceneTree
## Save format and save file rules, in a temporary folder.

var failures := 0
var _folder: DirAccess
var _next_file := 0


func _init() -> void:
	_folder = DirAccess.create_temp("nokomon_save_test")
	_test_catalog_is_complete()
	_test_round_trip()
	_test_missing()
	_test_unusable_saves_are_kept_aside()
	_test_asides_do_not_replace_each_other()
	_test_clamping()
	_test_interrupted_write()
	_test_failed_write()
	_test_save_that_cannot_be_moved()
	_test_migration()
	_folder = null
	print("save store: %d failure(s)" % failures)
	quit(1 if failures else 0)


## A resource missing from the catalog would make every save naming it unusable.
func _test_catalog_is_complete() -> void:
	for file in ResourceLoader.list_directory("res://src/data/creatures"):
		var creature: CreatureDefinition = load("res://src/data/creatures/" + file)
		_expect(ContentCatalog.creature(creature.id) == creature, "%s is in the catalog" % file)
	for file in ResourceLoader.list_directory("res://src/data/items"):
		var item: InventoryItemDefinition = load("res://src/data/items/" + file)
		_expect(ContentCatalog.item(item.id) == item, "%s is in the catalog" % file)
	_expect(ContentCatalog.REGIONS.has(ExplorationWorld.REGION_ID), "the world's region is in the catalog")


func _test_round_trip() -> void:
	var store := _new_store()
	_expect(store.write(_sample()), "a save is written")
	_expect(not FileAccess.file_exists(store.path + ".tmp"), "no temporary file is left")
	var save := SaveStore.new(store.path).load_save()
	_expect(save != null, "the save loads")
	if save == null:
		return
	_expect(save.party.size() == 2, "both creatures load")
	_expect(save.party[0].definition.id == &"ampust" and save.party[0].nickname == "Ampust", "unnamed creature")
	_expect(save.party[0].level == 5 and save.party[0].current_hp == 0, "a fainted creature stays fainted")
	_expect(save.party[1].definition.id == &"brackenewt" and save.party[1].nickname == "Ferń \"Q\"", "given name")
	_expect(save.party[1].level == 4 and save.party[1].current_hp == 9, "level and HP")
	_expect(save.party[1].cosmetics == {&"head": &"copper_goggles"}, "cosmetics")
	_expect(save.inventory.size() == 2, "satchel size")
	_expect(save.inventory[0].definition.id == &"moss_biscuit" and save.inventory[0].quantity == 3, "first item")
	_expect(save.inventory[1].definition.id == &"clinic_letter" and save.inventory[1].quantity == 1, "satchel order")
	_expect(save.region == ExplorationWorld.REGION_ID, "region")
	_expect(save.player_position == Vector2(812.25, 333.1), "position")
	_expect(_sample().encode()["party"][0]["given_name"] == "", "a species name is not stored as a given name")


func _test_missing() -> void:
	var store := _new_store()
	_expect(store.load_save() == null and store.notice.is_empty(), "a missing save is a quiet new game")
	_expect(store.write(_sample()), "a new game can be saved")


func _test_unusable_saves_are_kept_aside() -> void:
	var whole := JSON.stringify(_sample().encode())
	_expect_kept_aside("truncated", whole.left(whole.length() / 2), "could not be read")
	_expect_kept_aside("empty", "", "could not be read")
	_expect_kept_aside("not an object", "[1, 2]", "could not be read")
	_expect_kept_aside("no version", "{}", "could not be read")
	_expect_kept_aside("too old", _changed(["version"], 0), "could not be read")
	_expect_kept_aside("newer", _changed(["version"], SaveData.VERSION + 1), "newer version")
	_expect_kept_aside("newer, other shape", '{"version": 99, "party": "?"}', "newer version")
	_expect_kept_aside("unknown species", _changed(["party", 1, "species"], "robot"), "does not know")
	_expect_kept_aside("unknown item", _changed(["inventory", 0, "item"], "potion"), "does not know")
	_expect_kept_aside("unknown cosmetic", _changed(["party", 1, "cosmetics", "head"], "crown"), "does not know")
	_expect_kept_aside("unknown region", _changed(["player", "region"], "moon"), "does not know")
	_expect_kept_aside("empty party", _changed(["party"], []), "could not be read")
	_expect_kept_aside("wrong party type", _changed(["party"], {}), "could not be read")
	_expect_kept_aside("wrong creature type", _changed(["party", 0], 7), "could not be read")
	_expect_kept_aside("wrong level", _changed(["party", 0, "level"], 0), "could not be read")
	_expect_kept_aside("fractional HP", _changed(["party", 0, "hp"], 1.5), "could not be read")
	_expect_kept_aside("wrong name type", _changed(["party", 0, "given_name"], null), "could not be read")
	_expect_kept_aside("cosmetic on the wrong point", _changed(["party", 1, "cosmetics"], {"neck": "copper_goggles"}), "could not be read")
	_expect_kept_aside("cosmetic that does not fit", _changed(["party", 0, "cosmetics"], {"head": "copper_goggles"}), "could not be read")
	_expect_kept_aside("repeated item", _changed(["inventory", 1, "item"], "moss_biscuit"), "could not be read")
	_expect_kept_aside("wrong position", _changed(["player", "position"], [1]), "could not be read")
	_expect_kept_aside("endless position", whole.replace("812.25", "1e300"), "could not be read")


func _expect_kept_aside(label: String, text: String, reason: String) -> void:
	var store := _new_store()
	_write_text(store.path, text)
	_expect(store.load_save() == null, "%s: starts a new game" % label)
	_expect(store.notice.contains(reason), "%s: notice says it %s, got '%s'" % [label, reason, store.notice])
	_expect(store.write(_sample()), "%s: the new game can be saved" % label)
	_expect(FileAccess.get_file_as_string(_aside(store, 1)) == text, "%s: the old file is unchanged" % label)
	_expect(store.load_save() != null and store.notice.is_empty(), "%s: the new save loads" % label)


func _test_asides_do_not_replace_each_other() -> void:
	var store := _new_store()
	for text in ["first", "second"]:
		_write_text(store.path, text)
		store.load_save()
	_expect(FileAccess.get_file_as_string(_aside(store, 1)) == "first", "the first aside is kept")
	_expect(FileAccess.get_file_as_string(_aside(store, 2)) == "second", "the second aside is kept")


func _test_clamping() -> void:
	var raw: Dictionary = _sample().encode()
	raw["party"][0]["hp"] = 9999
	raw["party"][1]["hp"] = -5
	raw["inventory"] = [
		{"item": "clinic_letter", "quantity": 50},
		{"item": "copper_scrap", "quantity": -1},
	]
	var save := SaveData.decode(raw)
	_expect(save.problem == SaveData.Problem.NONE, "out-of-range numbers still load")
	_expect(save.party[0].current_hp == save.party[0].max_hp(), "HP is clamped to the maximum")
	_expect(save.party[1].current_hp == 0, "HP is clamped to zero")
	_expect(save.inventory.size() == 1, "an item with nothing left is dropped")
	_expect(save.inventory[0].quantity == 1, "quantity is clamped to the stack limit")


func _test_interrupted_write() -> void:
	# Stopped while writing: the previous save is untouched.
	var store := _new_store()
	store.write(_sample())
	_write_text(store.path + ".tmp", '{"version": 1, "par')
	var save := store.load_save()
	_expect(save != null and save.party.size() == 2 and store.notice.is_empty(), "the previous save loads")
	_expect(store.write(_sample()) and store.load_save() != null, "the next write succeeds")

	# Stopped between removing the old save and renaming the new one.
	store = _new_store()
	_write_text(store.path + ".tmp", JSON.stringify(_sample().encode()))
	_expect(store.load_save() != null and store.notice.is_empty(), "a finished temporary file is used")

	# Stopped during the first write ever.
	store = _new_store()
	_write_text(store.path + ".tmp", "{")
	_expect(store.load_save() == null and FileAccess.file_exists(_aside(store, 1)), "a lone partial file is kept aside")


func _test_failed_write() -> void:
	var store := SaveStore.new(_folder.get_current_dir().path_join("no_such_folder/save.json"))
	_expect(not store.write(_sample()) and not store.notice.is_empty(), "a failed write is reported")


func _test_save_that_cannot_be_moved() -> void:
	var store := _new_store()
	_write_text(store.path, "damaged")
	# A folder in the way makes the rename fail.
	DirAccess.make_dir_absolute(_aside(store, 1))
	_expect(store.load_save() == null and store.notice.contains("saving is off"), "the notice says saving is off")
	_expect(not store.write(_sample()), "nothing is written over it")
	_expect(FileAccess.get_file_as_string(store.path) == "damaged", "the old file is unchanged")


## Version 1 is the first real format, so the example step upgrades a made-up
## version 0 that called the party "companions" and had no cosmetics.
func _test_migration() -> void:
	var old: Dictionary = _sample().encode()
	old["version"] = 0
	old["companions"] = old["party"]
	old.erase("party")
	for creature in old["companions"]:
		creature.erase("cosmetics")
	var store := _new_store()
	_write_text(store.path, JSON.stringify(old))

	SaveMigrations.steps[0] = func(data: Dictionary) -> Dictionary:
		data["party"] = data["companions"]
		data.erase("companions")
		for creature in data["party"]:
			creature["cosmetics"] = {}
		return data
	var save := store.load_save()
	SaveMigrations.steps.erase(0)

	_expect(save != null and store.notice.is_empty(), "an old save is upgraded")
	if save != null:
		_expect(save.party.size() == 2 and save.party[1].current_hp == 9, "the upgraded party is complete")
		_expect(save.party[1].cosmetics.is_empty(), "the new field has its default")
		_expect(save.encode()["version"] == SaveData.VERSION, "it is saved again in the current version")
	for version in range(1, SaveData.VERSION):
		_expect(SaveMigrations.steps.has(version), "there is a step from version %d" % version)


func _sample() -> SaveData:
	var save := SaveData.new()
	var ampust := CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Ampust")
	ampust.current_hp = 0
	var newt := CreatureInstance.new(ContentCatalog.creature(&"brackenewt"), 4, "Ferń \"Q\"")
	newt.current_hp = 9
	newt.wear(&"copper_goggles")
	save.party = [ampust, newt]
	save.inventory = [
		InventoryEntry.new(ContentCatalog.item(&"moss_biscuit"), 3),
		InventoryEntry.new(ContentCatalog.item(&"clinic_letter"), 1),
	]
	save.region = ExplorationWorld.REGION_ID
	save.player_position = Vector2(812.25, 333.1)
	return save


## The sample save as JSON, with the value at `keys` replaced.
func _changed(keys: Array, value: Variant) -> String:
	var raw: Dictionary = _sample().encode()
	var parent: Variant = raw
	for key in keys.slice(0, -1):
		parent = parent[key]
	parent[keys[-1]] = value
	return JSON.stringify(raw)


func _new_store() -> SaveStore:
	_next_file += 1
	return SaveStore.new(_folder.get_current_dir().path_join("save%d.json" % _next_file))


func _aside(store: SaveStore, number: int) -> String:
	return "%s.aside-%d.json" % [store.path.get_basename(), number]


func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
