extends SceneTree
## What the tests of old saves have in common: a game that an older version has saved goes on
## in this one with everybody in the party, all that is known, somewhere to go next, and a way
## back to the town. Each of those tests says in _saves() which ones it tries.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Player := preload("res://tests/play/player.gd")
const Story := preload("res://tests/play/story.gd")
const BattleMind := preload("res://tests/play/battle_mind.gd")
const FamiliarFeature := preload("res://src/world/features/familiar.gd")

const FOLDER := "res://tests/fixtures/old_saves/"
const TOWN := Vector2(430, 500)


## Whatever the engine has to complain about, but not what this test says itself.
class Complaints:
	extends Logger
	var said: PackedStringArray = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if not rationale.begins_with("FAIL: ") and not code.begins_with("FAIL: "):
			said.append("%s:%d %s: %s %s" % [file, line, function, code, rationale])


## Walks and sees every battle and talk on the way through.
class Walker:
	extends "res://tests/play/player.gd"

	func report(_what: Dictionary) -> void:
		pass

	func see() -> Image:
		await hands.frame()
		return Image.create(8, 8, false, Image.FORMAT_RGB8)


var failures := 0
var _folder: DirAccess
var _path: String
var _name := ""
var _main: Main
var _complaints := Complaints.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.size = Vector2i(1280, 720)
	OS.add_logger(_complaints)
	_folder = DirAccess.create_temp("nokomon_old_saves")
	_path = _folder.get_current_dir().path_join("save.json")
	var saves := _saves()
	for save in saves:
		_name = save
		await _goes_on(saves[save])
	await _more()
	OS.remove_logger(_complaints)
	_folder = null
	print("old saves: %d failure(s)" % failures)
	quit(1 if failures else 0)


## The saves, and where the guide leads from there today.
func _saves() -> Dictionary[String, StringName]:
	return {}


## Whatever else a test wants to look at.
func _more() -> void:
	pass


func _goes_on(goal: StringName) -> void:
	var old := _read(FOLDER + _name + ".json")
	DirAccess.copy_absolute(FOLDER + _name + ".json", _path)
	await _start()
	_nothing_is_lost(old)
	_expect(StoryGuide.step(_main.session.party, _main.session.world_state) == goal, "the guide leads to %s, not %s" % [goal, StoryGuide.step(_main.session.party, _main.session.world_state)])
	_nobody_begins_again()

	# Saving and loading once more changes nothing.
	_expect(_main.session.save(), "it can be saved")
	var saved := _read(_path)
	_main.free()
	await _start()
	_expect(_main.session.save(), "and again")
	_expect(_without_time(_read(_path)) == _without_time(saved), "and is the same then:\n%s\n%s" % [saved, _read(_path)])

	_look_into_everything()
	await _walk_to_town()
	_main.free()
	_expect(_complaints.said.is_empty(), "nothing is wrong in the output: %s" % [_complaints.said])
	_complaints.said.clear()


## Every species grows in its own way now. Whoever had all its health when every level gave two
## has all of it, and whoever had less has as much, unless that is more than all.
static func _with_health_of_now(creatures: Variant) -> Variant:
	if not creatures is Array:
		return creatures
	var result: Array = creatures.duplicate(true)
	for creature in result:
		if creature is Dictionary and creature.has("hp"):
			var definition := ContentCatalog.creature(StringName(creature.species))
			var level := int(creature.level)
			var most := definition.max_hp_at(level)
			creature.hp = float(most if creature.hp == definition.base_max_hp + 2 * level else mini(creature.hp, most))
	return result


func _nothing_is_lost(old: Dictionary) -> void:
	_expect(_main.notice.text.begins_with("Welcome back"), "it goes on: %s" % _main.notice.text)
	var now: Dictionary = JSON.parse_string(JSON.stringify(_main.session._make_save().encode()))
	for part: String in ["party", "sanctuary", "inventory"]:
		_expect(now[part] == _with_health_of_now(old[part]), "the same %s:\n%s\n%s" % [part, old[part], now[part]])
	for fact: String in old.world:
		_expect(fact == "clock_seconds" or now.world.get(fact) == old.world[fact], "%s is still %s: %s" % [fact, old.world[fact], now.world.get(fact)])
	var journal := _main.session.journal
	for species in ContentCatalog.creatures():
		_expect(journal.has_seen(species.id) == old.world.has("journal_seen_%s" % species.id), "whether %s was seen" % species.id)
		_expect(journal.has_befriended(species.id) == old.world.has("journal_friend_%s" % species.id), "whether %s is a friend" % species.id)


func _nobody_begins_again() -> void:
	_expect(not _main.dialogue.visible and _main.world.player.input_enabled, "nobody talks, and the player may walk")
	_expect(not _main.world.get_node("FirstFriend").is_waiting(), "the first friend does not introduce itself again")


## Every screen that shows what the save holds.
func _look_into_everything() -> void:
	_main._open_inventory()
	_main._on_item_action_requested(FieldJournal.ITEM)
	_expect(_main.journal.visible, "the journal opens")
	_main._close_journal()
	_main._close_inventory()
	_main.party_screen.open_party()
	_main._close_party()
	_main._open_sanctuary()
	_main._close_party()


## With the keys, as a player would.
func _walk_to_town() -> void:
	var world := _main.world
	var place := world.player.position
	_expect(world._inside_world(place, place) == place and not world._is_blocked(place), "the player stands in the open: %s" % place)
	var walker := Walker.new()
	walker.order = {"part": "story"}
	root.add_child(walker)
	walker.hands = walker._hands()
	walker.mind = BattleMind.new(walker.hands)
	walker.story = Story.new(walker)
	walker.hands.on_battle = walker._fight
	var heard: Array[String] = []
	walker.hands.on_seen = func() -> void: heard.append(_main.dialogue._message.text)
	walker.hands.enter(_main)
	walker.hands.deadline = roundi(120.0 / walker.Hands.FRAME)
	if _name.ends_with("/in_the_icehouse"):
		# Right before its door, up leads in again and down leads to the pond.
		walker.hands._hold(Vector2.RIGHT)
		await walker.hands.wait(0.4)
		walker.hands.let_go()
	_expect(await walker.hands.walk_to(TOWN, 24.0), "there is a way from %s to the town, not only to %s" % [place, world.player.position])
	var beginning := Array(FamiliarFeature.FOUND + FamiliarFeature.about_first_friend(_main.session.party[0].nickname))
	beginning.append_array([FamiliarFeature.COMES_DOWN, FamiliarFeature.with_you(_main.session.party[0].nickname)])
	_expect(not heard.any(func(line: String) -> bool: return line in beginning), "nobody hears the beginning again: %s" % [heard])
	walker.free()


func _start() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_path)
	root.add_child(_main)
	for frame in 2:
		await physics_frame


func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


## The clock goes on by a moment between two saves.
func _without_time(save: Dictionary) -> Dictionary:
	save.world.erase("clock_seconds")
	return save


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: %s: %s" % [_name, label])
