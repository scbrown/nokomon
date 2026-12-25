extends SceneTree
## Save format and save file rules, in a temporary folder.

var failures := 0
var _folder: DirAccess
var _next_file := 0


func _init() -> void:
	_folder = DirAccess.create_temp("nokomon_save_test")
	_test_round_trip()
	_test_missing()
	_test_unusable_saves_are_kept_aside()
	_test_asides_do_not_replace_each_other()
	_test_clamping()
	_test_interrupted_write()
	_test_failed_write()
	_test_damaged_after_playing()
	_test_two_tabs()
	_test_browser_without_storage()
	_test_backup()
	_test_save_that_cannot_be_moved()
	_test_save_without_tending()
	_test_migration()
	_test_version_1_file()
	_test_first_version_2_file()
	_test_damaged_letters()
	_folder = null
	print("save store: %d failure(s)" % failures)
	quit(1 if failures else 0)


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
	_expect(save.party[1].experience == 321 and save.party[1].status == &"poisoned", "EXP and status")
	_expect(save.party[1].known_moves == _sample().party[1].known_moves, "known moves, in order")
	_expect(save.party[1].equipped_moves == [&"undertow", &"pond_slap", &"still_pool"], "equipped moves, in order")
	_expect(save.party[1].has_tended and not save.party[0].has_tended, "who has tended somebody")
	_expect(save.party[0].experience == 0 and save.party[0].status.is_empty(), "no EXP and no status")
	_expect(save.sanctuary.size() == 1 and save.sanctuary[0].nickname == "Button", "the sanctuary")
	_expect(save.sanctuary[0].definition.id == &"mossling" and save.sanctuary[0].experience == 5, "a friend there")
	_expect(save.world.encode() == {"familiar_name": "Wick", "pool_snags_cleared": 2, "rival_beaten": true}, "world facts")
	_expect(save.encode() == _sample().encode(), "saving it again gives the same save")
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
	var guardian := _with(_sample().encode(), ["party", 0, "species"], "antlermoth")
	_expect_kept_aside("cosmetic that does not fit", JSON.stringify(_with(guardian, ["party", 0, "cosmetics"], {"head": "copper_goggles"})), "could not be read")
	_expect_kept_aside("repeated item", _changed(["inventory", 1, "item"], "moss_biscuit"), "could not be read")
	_expect_kept_aside("unknown move", _changed(["party", 1, "known_moves", 0], "laser"), "does not know")
	_expect_kept_aside("unknown status", _changed(["party", 1, "status"], "rusty"), "does not know")
	_expect_kept_aside("unknown species in the sanctuary", _changed(["sanctuary", 0, "species"], "robot"), "does not know")
	_expect_kept_aside("wrong EXP", _changed(["party", 1, "experience"], "many"), "could not be read")
	_expect_kept_aside("wrong status type", _changed(["party", 1, "status"], 3), "could not be read")
	_expect_kept_aside("wrong tending type", _changed(["party", 1, "tended"], 1), "could not be read")
	_expect_kept_aside("wrong moves type", _changed(["party", 1, "known_moves"], null), "could not be read")
	_expect_kept_aside("wrong move type", _changed(["party", 1, "known_moves", 0], 3), "could not be read")
	_expect_kept_aside("repeated move", _changed(["party", 1, "known_moves", 0], "reed_lash"), "could not be read")
	_expect_kept_aside("equipped move it does not know", _changed(["party", 1, "equipped_moves", 0], "ember_nip"), "could not be read")
	_expect_kept_aside("no Instinct equipped", _changed(["party", 1, "equipped_moves"], ["pond_slap"]), "could not be read")
	_expect_kept_aside("wrong sanctuary type", _changed(["sanctuary"], {}), "could not be read")
	_expect_kept_aside("wrong world type", _changed(["world"], []), "could not be read")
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


## A file can be cut or damaged after it was written. The game as it was when it
## was last opened is still there.
func _test_damaged_after_playing() -> void:
	var store := _new_store()
	store.write(_sample())
	store.load_save()
	var later := _sample()
	later.party[1].level = 9
	store.write(later)
	var whole := FileAccess.get_file_as_string(store.path)
	for text: String in ["", whole.left(whole.length() / 2), whole.replace("{", "[")]:
		_write_text(store.path, text)
		var save := store.load_save()
		_expect(save != null and save.encode() == _sample().encode(), "the game as it was last opened")
		_expect(store.notice.contains("could not be read") and store.notice.contains("last opened"), "and the player is told")
		_expect(store.load_save() != null and store.notice.is_empty(), "it is the save from now on")
	_expect(FileAccess.get_file_as_string(_aside(store, 2)) == whole.left(whole.length() / 2), "the damaged file is kept")

	# A save from a newer version is not damaged, and nothing older takes its place.
	_write_text(store.path, _changed(["version"], SaveData.VERSION + 1))
	_expect(store.load_save() == null and store.notice.contains("newer version"), "no older game in place of a newer one")


## What two tabs of a browser share, without a browser.
class SharedMark:
	extends SaveTabs
	static var mark := ""

	func _read() -> String:
		return mark

	func _store(new_mark: String) -> void:
		mark = new_mark


func _test_two_tabs() -> void:
	var first := _new_store()
	first.tabs = SharedMark.new()
	first.write(_sample())
	var second := SaveStore.new(first.path)
	second.tabs = SharedMark.new()
	second.load_save()
	_expect(second.write(_sample()) and second.write(_sample()), "the tab that was opened last saves")
	var before := FileAccess.get_file_as_string(first.path)
	var other := _sample()
	other.party[0].level = 1
	_expect(not first.write(other) and first.notice.contains("Another tab"), "the other one does not, and says why")
	_expect(not first.keep_backup() and FileAccess.get_file_as_string(first.path) == before, "nor does it begin a new game")
	first.tabs = SharedMark.new()
	_expect(first.load_save() != null and first.write(_sample()), "after a reload it saves again")
	_expect(not second.write(_sample()), "and the second one is behind")


class ForgetfulStore:
	extends SaveStore

	func _keeps_files() -> bool:
		return false


func _test_browser_without_storage() -> void:
	var store := ForgetfulStore.new(_new_store().path)
	_expect(store.load_save() == null and store.notice.contains("keeps no files"), "the player is told before playing")


## Before a new game the present save moves out of the way, each into its own file.
func _test_backup() -> void:
	var store := _new_store()
	for number: int in [1, 2]:
		store.write(_sample())
		var before := FileAccess.get_file_as_string(store.path)
		# Left by a write that was interrupted; it must not turn up as a save.
		_write_text(store.path + ".tmp", before)
		_expect(store.keep_backup(), "backup %d is made" % number)
		_expect(store.load_save() == null and store.notice.is_empty(), "then there is no save")
		var backup := "%s.backup-%d.json" % [store.path.get_basename(), number]
		_expect(FileAccess.get_file_as_string(backup) == before, "backup %d holds it" % number)
	_write_text(store.path + ".tmp", JSON.stringify(_sample().encode()))
	_expect(store.keep_backup() and store.load_save() == null, "a save that is only a finished temporary file is kept, too")


## A save of this version from before friends could tend each other.
func _test_save_without_tending() -> void:
	var raw: Dictionary = _sample().encode()
	for creature: Dictionary in raw["party"] + raw["sanctuary"]:
		creature.erase("tended")
	var save := SaveData.decode(raw)
	_expect(save.problem == SaveData.Problem.NONE and save.party.size() == 2, "it still loads")
	_expect(save.party.all(func(creature: CreatureInstance) -> bool: return not creature.has_tended), "nobody has tended")


func _test_save_that_cannot_be_moved() -> void:
	var store := _new_store()
	_write_text(store.path, "damaged")
	# A folder in the way makes the rename fail.
	DirAccess.make_dir_absolute(_aside(store, 1))
	_expect(store.load_save() == null and store.notice.contains("saving is off"), "the notice says saving is off")
	_expect(not store.write(_sample()), "nothing is written over it")
	_expect(FileAccess.get_file_as_string(store.path) == "damaged", "the old file is unchanged")


## Steps run one after another. The example starts at a made-up version 0 that
## called the party "companions" and had no cosmetics.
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


## tests/fixtures/save_v1.json was written by the last build with version 1:
## a hurt Ampust, and a Mossling named Button wearing goggles.
func _test_version_1_file() -> void:
	var text := FileAccess.get_file_as_string("res://tests/fixtures/save_v1.json")
	var store := _new_store()
	_write_text(store.path, text)
	var save := store.load_save()
	_expect(save != null and store.notice.is_empty(), "a version 1 save loads")
	if save == null:
		return
	_expect(save.party.size() == 2, "its whole party")
	var ampust := save.party[0]
	_expect(ampust.definition.id == &"ampust" and ampust.level == 5 and ampust.current_hp == 33, "Ampust as it was")
	_expect(ampust.equipped_moves == [&"wraith_pounce", &"locust_rasp", &"tomb_dust", &"shed_husk"], "with the moves it used")
	var button := save.party[1]
	_expect(button.nickname == "Button" and button.level == 4 and button.current_hp == 36, "Button as it was")
	_expect(button.cosmetics == {&"head": &"copper_goggles"}, "still wearing the goggles")
	_expect(button.known_moves == button.definition.moves_by(4) and button.equipped_moves.size() == 4, "with moves for its level")
	_expect(button.experience == 0 and button.status.is_empty(), "no EXP and no status")
	_expect(save.sanctuary.is_empty() and save.world.encode().is_empty(), "an empty sanctuary and no facts")
	_expect(save.inventory.size() == 11 and save.inventory[5].quantity == 7, "the satchel")
	_expect(save.player_position == Vector2(1400.5, 610.25), "the position")

	_expect(store.write(save), "it is saved again")
	var again := store.load_save()
	_expect(again != null and again.encode() == save.encode(), "as the same game")
	_expect(JSON.parse_string(FileAccess.get_file_as_string(store.path))["version"] == SaveData.VERSION, "in the present version")

	# Damaged version 1 files must not stop the step.
	for damage: Array in [
		[["party"], 3], [["party", 0], 7], [["party", 0, "level"], "x"], [["party", 0, "species"], null],
	]:
		var raw: Dictionary = JSON.parse_string(text)
		_expect(SaveData.decode(_with(raw, damage[0], damage[1])).problem != SaveData.Problem.NONE, "damaged %s" % [damage[0]])


## tests/fixtures/save_v2_first.json was written by the first build with version 2,
## which knew no familiar, no sanctuary screen and no water: every species of that
## time at a high level, dressed where it can be.
func _test_first_version_2_file() -> void:
	var text := FileAccess.get_file_as_string("res://tests/fixtures/save_v2_first.json")
	var store := _new_store()
	_write_text(store.path, text)
	var save := store.load_save()
	_expect(save != null and store.notice.is_empty(), "the first version 2 save loads: " + store.notice)
	if save != null:
		# Nobody could tend a friend then, and HP above what a species has today is lost. Whoever
		# had all its HP when every level gave two has all of it in version 3.
		var now: Dictionary = JSON.parse_string(JSON.stringify(save.encode()))
		var then: Dictionary = JSON.parse_string(text)
		then["version"] = SaveData.VERSION
		for group: String in ["party", "sanctuary"]:
			for index in then[group].size():
				var creature: Dictionary = then[group][index]
				var most: int = save.get(group)[index].max_hp()
				var old_most: int = save.get(group)[index].definition.base_max_hp + 2 * int(creature["level"])
				creature["tended"] = false
				creature["hp"] = float(most) if creature["hp"] == old_most else minf(creature["hp"], most)
		for key: String in then:
			_expect(now[key] == then[key], "its %s is the same: %s, was %s" % [key, now[key], then[key]])


## One wrong letter anywhere: the save loads or is refused, without an error.
func _test_damaged_letters() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 1
	var whole := JSON.stringify(_sample().encode())
	var letters := "0123456789abcxyz\"{}[]:,.- "
	var loaded := 0
	for attempt in 2000:
		var text := whole
		text[random.randi_range(0, text.length() - 1)] = letters[random.randi_range(0, letters.length() - 1)]
		var json := JSON.new()
		var save := SaveData.decode(json.data if json.parse(text) == OK else null)
		if save.problem != SaveData.Problem.NONE:
			continue
		loaded += 1
		_expect(SaveData.decode(save.encode()).problem == SaveData.Problem.NONE, "what loads can be saved and loaded: " + text)
		StoryGuide.line(save.party, save.world)
		WaterDecision.familiar_name(save.world)
		StartMenu.describe(save)
		Familiar.new(save.world)
	_expect(loaded > 100 and loaded < 1900, "some load, some do not: %d" % loaded)


func _sample() -> SaveData:
	var save := SaveData.new()
	var ampust := CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Ampust")
	ampust.current_hp = 0
	var newt := CreatureInstance.new(ContentCatalog.creature(&"brackenewt"), 4, "Ferń \"Q\"")
	newt.current_hp = 9
	newt.wear(&"copper_goggles")
	newt.learn(&"undertow")
	newt.equip([&"undertow", &"pond_slap", &"still_pool"])
	newt.experience = 321
	newt.status = &"poisoned"
	newt.has_tended = true
	save.party = [ampust, newt]
	var mossling := CreatureInstance.new(ContentCatalog.creature(&"mossling"), 6, "Button")
	mossling.experience = 5
	save.sanctuary = [mossling]
	save.world.set_fact(&"familiar_name", "Wick")
	save.world.set_fact(&"pool_snags_cleared", 2)
	save.world.set_fact(&"rival_beaten", true)
	save.inventory = [
		InventoryEntry.new(ContentCatalog.item(&"moss_biscuit"), 3),
		InventoryEntry.new(ContentCatalog.item(&"clinic_letter"), 1),
	]
	save.region = ExplorationWorld.REGION_ID
	save.player_position = Vector2(812.25, 333.1)
	return save


## The sample save as JSON, with the value at `keys` replaced.
func _changed(keys: Array, value: Variant) -> String:
	return JSON.stringify(_with(_sample().encode(), keys, value))


func _with(raw: Dictionary, keys: Array, value: Variant) -> Dictionary:
	var parent: Variant = raw
	for key in keys.slice(0, -1):
		parent = parent[key]
	parent[keys[-1]] = value
	return raw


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
