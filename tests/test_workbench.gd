extends SceneTree
## The workbench for the maker of creatures. In a temporary folder it writes a new
## creature, checks it and battles with it. Then every page is opened for everybody, and a
## battle is played through its buttons. No saved game may change.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Player := preload("res://tests/fixtures/battle_player.gd")
const Checks := preload("res://workbench/creature_checks.gd")
const Maker := preload("res://workbench/creature_maker.gd")
const Stand := preload("res://workbench/stand.gd")
const Workbench := preload("res://workbench/workbench.gd")
const SMALL_SPRITE := "res://assets/gen/mossling_idle_0.png"
const LARGE_SPRITE := "res://assets/creatures/srmimilghel/battle.png"
## Nobody can know these but the maker, so a new creature says that they are missing.
const TO_DO: Array[String] = [
	"no words about it", "how it lives", "what it eats", "no habitat", "no place for a hat", "no place for a scarf",
	"no call", "nobody can meet it",
]

var failures := 0
var _folder: DirAccess
var _root: String
var _bench: Workbench


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_workbench_test")
	_root = _folder.get_current_dir()
	var saves := _saves()
	_test_new_creature()
	_test_every_affinity()
	_test_drawn_already()
	_test_refusals()
	_test_problems()
	_test_missing_file()
	await _test_pages()
	await _test_new_page()
	await _test_battle()
	_expect(_saves() == saves, "no saved game has changed")
	for path in Array(DirAccess.get_files_at("res://workbench")) + Array(DirAccess.get_files_at("res://workbench/pages")):
		if path.ends_with(".gd"):
			var file: String = "res://workbench/" + path if FileAccess.file_exists("res://workbench/" + path) else "res://workbench/pages/" + path
			_expect(not FileAccess.get_file_as_string(file).contains("SaveStore"), "%s knows no saved game" % path)
	_bench.free()
	_folder = null
	print("workbench: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- A new creature ---


## From a sprite to the end of a battle, without the editor and in another folder.
func _test_new_creature() -> void:
	var sprite := _root.path_join("drawn/small.png")
	DirAccess.make_dir_recursive_absolute(sprite.get_base_dir())
	DirAccess.copy_absolute(ProjectSettings.globalize_path(SMALL_SPRITE), sprite)
	var made := Maker.make("Testling", &"Water", sprite, _root + "/one")
	_expect(made.refusal.is_empty() and made.files.size() == 3, "a creature, its picture and its points: %s %s" % [made.refusal, made.files])
	var creature := Maker.open(made.creature_file)
	_expect(creature != null and creature.id == &"testling" and creature.species_name == "Testling", "it can be opened")
	_expect(FileAccess.get_sha256(_root + "/one/assets/creatures/testling/battle.png") == FileAccess.get_sha256(sprite), "with its sprite as it was")
	_expect(creature.battle_texture.get_size() == Vector2(32, 32), "which is shown")
	var problems := Checks.problems(creature)
	var to_do := TO_DO + (["it does not move at rest"] as Array[String])
	for pose in Checks.POSES:
		to_do.append("no picture for the pose %s" % pose)
	_expect_problems(problems, to_do)

	# It wins or loses by the rules, and against each of the others there is an end.
	var random := RandomNumberGenerator.new()
	random.seed = 1
	for other in ContentCatalog.creatures():
		var party: Array[CreatureInstance] = [CreatureInstance.new(creature, 5)]
		var against: Array[CreatureInstance] = [CreatureInstance.new(other, 5)]
		var result := Player.new(Player.Style.SENSIBLE, random).play(party, against, BattleState.Kind.WILD)
		_expect(result in [&"won", &"lost"], "it battles %s: %s" % [other.id, result])

	# A large picture is moved for its poses and rests on one frame.
	made = Maker.make("Test Giant", &"Earth", LARGE_SPRITE, _root + "/one")
	_expect(made.id == &"test_giant" and made.refusal.is_empty(), "a name of two words: %s" % made.refusal)
	_expect_problems(Checks.problems(Maker.open(made.creature_file)), TO_DO)


func _expect_problems(problems: Array[String], expected: Array[String]) -> void:
	for words in expected:
		_expect(problems.any(func(problem: String) -> bool: return problem.contains(words)), "it says '%s': %s" % [words, problems])
	_expect(problems.size() == expected.size(), "and nothing else: %s" % [problems])


## Every affinity gives moves and numbers that keep all rules, also one without any moves.
func _test_every_affinity() -> void:
	for id: StringName in Maker.affinity_ids():
		var made := Maker.make("Kind of %s" % id if id.length() < 5 else id + "x", id, SMALL_SPRITE, _root + "/kinds")
		_expect(made.refusal.is_empty(), "%s: %s" % [id, made.refusal])
		var creature := Maker.open(made.creature_file)
		_expect(Checks.numbers(creature).is_empty() and Checks.growth(creature).is_empty(), "%s: %s" % [id, Checks.numbers(creature)])
		_expect(creature.affinity == id and creature.recruitment != null, "%s can be befriended" % id)


## Pictures and a call that have its name are used where they are.
func _test_drawn_already() -> void:
	var root := _root + "/drawn_already"
	for file: String in ["assets/gen/%s_idle_0.png", "assets/gen/%s_idle_1.png", "assets/sound/calls/%s.wav"]:
		_copy(file % "mossling", root.path_join(file % "drawnling"))
	for pose in Checks.POSES:
		_copy("assets/gen/poses/mossling_%s.png" % pose, root.path_join("assets/gen/poses/drawnling_%s.png" % pose))
	var made := Maker.make("Drawnling", &"Plant", "assets/gen/drawnling_idle_0.png", root)
	_expect(made.files == [made.creature_file], "only its data is written: %s %s" % [made.refusal, made.files])
	var creature := Maker.open(made.creature_file)
	_expect(Checks.pictures(creature).is_empty(), "all pictures are there: %s" % [Checks.pictures(creature)])
	_expect(creature.battle_idle.get_frame_count(&"idle") == 2 and creature.battle_poses.size() == 5, "two frames and five poses")
	_expect(creature.voice != null, "and a call")


func _copy(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to.get_base_dir())
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://" + from), to)


func _test_refusals() -> void:
	var root := _root + "/one"
	for wrong: Array in [
		["", &"Fire", SMALL_SPRITE, "needs a name"],
		["Averylongname", &"Fire", SMALL_SPRITE, "at most 12"],
		["../Escape", &"Fire", SMALL_SPRITE, "begins with a letter"],
		["Familiar", &"Fire", SMALL_SPRITE, "stands for"],
		["Another", &"Smoke", SMALL_SPRITE, "no affinity 'Smoke'"],
		["Another", &"Fire", root + "/nothing.png", "no picture"],
		["Another", &"Fire", "res://project.godot", "no picture"],
		["Testling", &"Fire", SMALL_SPRITE, "is there already"],
	]:
		var made := Maker.make(wrong[0], wrong[1], wrong[2], root)
		_expect(made.refusal.contains(wrong[3]) and made.files.is_empty(), "%s: %s" % [wrong[0], made.refusal])
	# Not only its data: a picture that is there stays as well, and nothing is half written.
	_copy("assets/gen/gloamoth_idle_0.png", root + "/assets/creatures/other/battle.png")
	var before := _contents(root)
	var other := Maker.make("Other", &"Fire", SMALL_SPRITE, root)
	_expect(other.refusal.contains("other/battle.png is there already"), other.refusal)
	_expect(_contents(root) == before, "nothing was written")
	# The game's own creatures.
	_expect(Maker.make("Mossling", &"Fire", SMALL_SPRITE).refusal.contains("is there already"), "Mossling stays")


## Path -> fingerprint of everything in this folder.
func _contents(folder: String) -> Dictionary:
	var result := {}
	for file in DirAccess.get_files_at(folder):
		result[folder.path_join(file)] = FileAccess.get_sha256(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		result.merge(_contents(folder.path_join(inner)))
	return result


# --- What is wrong ---


## Each mistake is named, in words that say what to do.
func _test_problems() -> void:
	for creature in ContentCatalog.creatures():
		_expect(Checks.problems(creature).is_empty(), "%s: %s" % [creature.id, Checks.problems(creature)])
	var mossling := ContentCatalog.creature(&"mossling")
	for mistake: Array in [
		["battle_poses", _without_pose(mossling, &"hit"), "no picture for the pose hit"],
		["battle_poses", _with_pose(mossling, &"hit", mossling.battle_texture), "the pose hit looks like the resting picture"],
		["battle_texture", null, "no picture: battle_texture is empty"],
		["battle_idle", null, "it does not move at rest"],
		["voice", null, "no call"],
		["voice", ContentCatalog.creature(&"gloamoth").voice, "its call is 'calls/gloamoth'"],
		["species_name", "Gloamoth", "gloamoth is called Gloamoth too"],
		["trait_id", &"nothing", "no trait"],
		["affinity", &"Smoke", "there is no affinity 'Smoke'"],
		["base_exp", 100, "base_exp is 100"],
		["learnset", {&"leaf_flick": 1} as Dictionary[StringName, int], "knows 1 and 0"],
		["evolves_to", &"nobody", "it evolves into 'nobody'"],
		["evolution_level", 0, "evolution_level is 0"],
		["id", &"mosling", "its ID is 'mosling', but its file is mossling.tres"],
	]:
		var changed: CreatureDefinition = mossling.duplicate()
		# For the check of its file name; the cache keeps the real one.
		changed.set_path_cache(mossling.resource_path)
		changed.set(mistake[0], mistake[1])
		var problems := Checks.problems(changed)
		_expect(problems.any(func(problem: String) -> bool: return problem.contains(mistake[2])), "%s: %s" % [mistake[2], problems])


func _without_pose(creature: CreatureDefinition, pose: StringName) -> Dictionary[StringName, Texture2D]:
	var poses := creature.battle_poses.duplicate()
	poses.erase(pose)
	return poses


func _with_pose(creature: CreatureDefinition, pose: StringName, picture: Texture2D) -> Dictionary[StringName, Texture2D]:
	var poses := creature.battle_poses.duplicate()
	poses[pose] = picture
	return poses


func _test_missing_file() -> void:
	var made := Maker.make("Lostling", &"Fire", _root + "/drawn/small.png", _root + "/lost")
	DirAccess.remove_absolute(_root + "/lost/assets/creatures/lostling/battle.png")
	_expect(Maker.open(made.creature_file) == null, "it cannot be opened")
	_expect(Checks.missing_files(made.creature_file).size() == 1 and Checks.missing_files(made.creature_file)[0].contains("lostling/battle.png is missing"), "and the missing file is named")


# --- The scene ---


func _test_pages() -> void:
	root.size = Vector2i(1280, 720)
	_bench = load("res://workbench/workbench.tscn").instantiate()
	root.add_child(_bench)
	await _settle()
	_expect(_bench._rows.size() == ContentCatalog.creatures().size() and _bench._broken.is_empty(), "everybody is in the list")
	for creature in ContentCatalog.creatures():
		_bench.open(creature.id)
		for page: String in Workbench.PAGES:
			_bench.open_page(page)
			await _settle()
			_check_fit("%s, %s" % [creature.id, page])
		_expect(_bench._problems_title.text == "Nothing is wrong or missing.", "nothing is wrong with %s" % creature.id)
	# A file that names a missing picture has no pages, only its problem.
	var lost := _root + "/lost/src/data/creatures/lostling.tres"
	# Nor has a copy that still has the ID of the other one.
	var copied := lost.get_base_dir() + "/zcopy.tres"
	DirAccess.copy_absolute(_root + "/one/src/data/creatures/testling.tres", lost.get_base_dir() + "/testling.tres")
	DirAccess.copy_absolute(lost.get_base_dir() + "/testling.tres", copied)
	_expect(_bench._load_folder(lost.get_base_dir() + "/").keys() == [&"testling"], "one of three can be shown")
	_expect(_bench._broken.keys() == [lost, copied], "two files are broken: %s" % [_bench._broken])
	_expect(_bench._broken[copied][0].contains("its ID is 'testling', like that of testling.tres"), "the ID that is there twice: %s" % [_bench._broken])
	_bench._fill_list()
	_bench._rows[lost].pressed.emit()
	_bench._tabs["MOVES"].pressed.emit()
	await _settle()
	_expect(_bench._title.text == "lostling.tres" and _bench._problems.get_child_count() == 1, "the broken file is named: %s" % _bench._title.text)
	_expect(_bench._pages.values().all(func(page: Control) -> bool: return not page.visible), "and nobody else is shown for it")
	_bench._broken.clear()
	_bench._fill_list()
	_bench.open(&"mossling")
	_bench.open_page("LOOKS")
	await _settle()
	var stands := _stands()
	_expect(stands.size() == 4 * 6, "at rest and five poses, on both sides, in both sizes: %d" % stands.size())
	for stand: Stand in stands:
		_expect(stand.actor.portrait.size * stand.actor.scale in [Vector2(128, 128), Vector2(64, 64)], "whole pixels: %s" % stand.actor.portrait.size)
	_bench.open_page("OUTFITS")
	await _settle()
	stands = _stands()
	_expect(stands.size() == 1 + AttachmentPoints.accessory_ids().size() + 6, "the points, each cosmetic, and a dressed one in each pose: %d" % stands.size())
	_expect(stands.slice(1).all(func(stand: Stand) -> bool: return not stand.actor.portrait.cosmetic_layer.rects().is_empty()), "everybody wears something")
	# The mark is where the point of the picture is on the screen: head [15, 9] of a 32 x 32 picture.
	var feet := ContentCatalog.creature(&"mossling").battle_texture.get_image().get_used_rect()
	var expected := Vector2(15.5 - (feet.position.x + feet.size.x / 2), 9.5 - feet.end.y) * 4
	_expect((stands[0].place_of(&"head") as Vector2).distance_to(expected) < 1.0, "the mark is on the head: %s, %s" % [stands[0].place_of(&"head"), expected])
	_bench.open(&"frazel")
	_bench.open_page("LOOKS")
	await _settle()
	stands = _stands().slice(0, 6)
	_expect(stands.all(func(stand: Stand) -> bool: return stand.position.y == stands[0].position.y), "all poses stand in one row")
	_bench.open_page("OUTFITS")
	# A cosmetic makes a place only as much larger as it stands out.
	_bench.open(&"ampust")
	await _settle()
	for stand: Stand in _stands():
		_expect(stand.size.y < 250, "Ampust and its hat fill their place: %s" % stand.size)
	_bench.open(&"mossling")
	_bench.open_page("NUMBERS")
	await _settle()
	var numbers := _bench._pages["NUMBERS"]
	numbers._charts[0].level_pointed_at.emit(12)
	_expect(numbers.numbers_at(ContentCatalog.creature(&"mossling"), 12)[0] == 28 + 24 and numbers._title.text.begins_with("At level 12"), "the level that is pointed at")
	_expect(numbers._table.get_child_count() == 6 * (1 + ContentCatalog.creatures().size()), "a row for everybody")
	# Its growth can be changed here; a wrong sum is not written.
	var mossling := ContentCatalog.creature(&"mossling")
	var growth := mossling.growth()
	_expect(numbers.growth_boxes.size() == 4 and numbers.growth_boxes[3].value == mossling.speed_growth, "a box for each growth")
	_expect(not numbers.write_button.disabled and numbers.growth_words.text == FieldJournal.growth_words(mossling), "a right sum can be written")
	numbers.growth_boxes[3].value = mossling.speed_growth + 4
	_expect(mossling.speed_growth == growth[3] + 4 and numbers.numbers_at(mossling, 10)[3] == mossling.speed + growth[3] + 4, "the pictures follow it")
	_expect(numbers.write_button.disabled and numbers.growth_words.text.contains("Together 54"), "a wrong one cannot: %s" % numbers.growth_words.text)
	_expect(not numbers.write_growth(), "and is not")
	_expect(Checks.numbers(mossling).any(func(problem: String) -> bool: return problem.contains("comes to 54")), "the checks say so")
	numbers.growth_boxes[0].value = mossling.hp_growth - 4
	_expect(not numbers.write_button.disabled and FileAccess.get_file_as_string(mossling.resource_path).contains("hp_growth = %d\n" % growth[0]), "right again, and the file is as it was")
	for index in growth.size():
		numbers.growth_boxes[index].value = growth[index]
	_expect(mossling.growth() == growth, "as it was")


## The words are not cut, and lie in the window.
func _check_fit(what: String) -> void:
	for label: Label in _bench.find_children("*", "Label", true, false):
		if not label.is_visible_in_tree() or label.text.is_empty():
			continue
		_expect(label.get_visible_line_count() == label.get_line_count(), "%s: all lines of '%s'" % [what, label.text])
		var rect := label.get_global_rect()
		_expect(rect.position.x >= 0 and rect.end.x <= 1280, "%s: '%s' at %s" % [what, label.text, rect])
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
			_expect(label.get_minimum_size().x <= label.size.x + 1, "%s: '%s' has room" % [what, label.text])
	for panel: PanelContainer in _bench.find_children("*", "PanelContainer", true, false):
		if panel.is_visible_in_tree() and panel.get_parent_control() is not VBoxContainer:
			_expect(Rect2(0, 0, 1280, 720).encloses(panel.get_global_rect()), "%s: a frame at %s" % [what, panel.get_global_rect()])


func _stands() -> Array:
	return _bench._pages[_bench.page].content.find_children("*", "Control", true, false).filter(
		func(node: Node) -> bool: return node is Stand
	)


## Its button writes a creature, here into the temporary folder.
func _test_new_page() -> void:
	_bench.open_page("NEW")
	var page := _bench._pages["NEW"]
	page.root = _root + "/by_button"
	page.species_name.text = "Buttonling"
	page.picture.text = SMALL_SPRITE
	page._make()
	_expect(page._answer.text.contains("affinity first"), "an affinity is needed")
	page._choose(&"Bug")
	page._make()
	await _settle()
	_expect(page._answer.text.begins_with("Written:"), page._answer.text)
	_expect(FileAccess.file_exists(_root + "/by_button/src/data/creatures/buttonling.tres"), "the file is there")
	page._make()
	_expect(page._answer.text.contains("is there already"), "and only once: %s" % page._answer.text)


## The new creature against another one, through the buttons of the real battle screen.
func _test_battle() -> void:
	_bench.creature = Maker.open(_root + "/one/src/data/creatures/testling.tres")
	_bench.open_page("BATTLE")
	var page := _bench._pages["BATTLE"]
	page.opponent = ContentCatalog.creatures().find(ContentCatalog.creature(&"cindervole"))
	page.own_level = 9
	page.its_level = 1
	page.show_creature(_bench.creature)
	Engine.time_scale = 30.0
	(page.content.get_node("Battle") as Button).pressed.emit()
	await _settle()
	_expect(_bench.battle.visible, "the battle begins")
	_expect(_bench.battle.state.active(0).definition.id == &"testling" and _bench.battle.state.active(0).level == 9, "with the new one at level 9")
	_expect(_bench.battle.state.active(1).definition.id == &"cindervole" and _bench.battle.state.active(1).level == 1, "against the chosen one at level 1")
	for frame in 5000:
		if not _bench.battle.visible:
			break
		var menu := _bench.battle.menu
		if menu.has_node("Techniques"):
			(menu.get_node("Techniques") as Button).pressed.emit()
			(menu.get_child(0) as Button).pressed.emit()
		await process_frame
	Engine.time_scale = 1.0
	await _settle()
	_expect(not _bench.battle.visible and page.result.contains("Testling at level 9 won against Cindervole at level 1"), "and tells how it ended: %s" % page.result)


# --- Helpers ---


## What lies in the folder of the saved games, and when it was written.
func _saves() -> Dictionary:
	var result := {}
	for file in DirAccess.get_files_at("user://"):
		if file.begins_with("save"):
			result[file] = FileAccess.get_modified_time("user://" + file)
	return result


func _settle() -> void:
	for frame in 3:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
