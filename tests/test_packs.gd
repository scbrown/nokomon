extends SceneTree
## Packs: changes to the game in one file, see src/packs/. One with something of every kind is turned
## on and off again without a trace, a save made with it opens without it, and those that
## were made to deceive are refused while the game goes on.
##
## Without a screen the engine keeps no pixels. tests/tools/pack_build.py looks at the finished builds.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const PICTURE := "res://assets/gen/mossling_idle_0.png"
const FRAMES := "res://assets/gen/battle_motion/mossling_frames.tres"
const CREATURE := "res://src/data/creatures/mossling.tres"
const ADDED := "res://assets/gen/packed_moss.png"
const CALL := "res://assets/sound/calls/mossling.wav"
const NEVER_HERE: Array[String] = [
	"HTTP", "WebSocket", "TCP", "UDP", "PacketPeer", "StreamPeer", "fetch(", "XMLHttpRequest", "GDScript.new", "Expression",
	"str_to_var", "bytes_to_var", "load_resource_pack", "OS.execute", "OS.create_process", "set_script", "PackedScene",
]

var failures := 0
var _folder: DirAccess
var _save: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_packs_test")
	_save = _folder.get_current_dir().path_join("save.json")
	Packs.open(_save)
	_test_nothing_there()
	_test_on_and_off()
	_test_order()
	_test_saves()
	_test_deceivers()
	_test_values()
	_test_damaged_files()
	await _test_start_that_ended_badly()
	_test_only_reads()
	_folder = null
	print("packs: %d failure(s)" % failures)
	quit(mini(failures, 1))


func _test_nothing_there() -> void:
	Packs.look_again()
	_expect(Packs.all().is_empty() and Packs.names_on().is_empty(), "no packs")
	_expect(_folder.get_files().is_empty() and _folder.get_directories().is_empty(), "and nothing is written")


## All that a pack can change, as it is now.
func _present() -> Dictionary:
	var creature: CreatureDefinition = load(CREATURE)
	var result := {
		"picture": (load(PICTURE) as Texture2D).get_image().get_data(), "size": (load(PICTURE) as Texture2D).get_size(),
		"animations": _described(load(FRAMES)), "points": JSON.stringify(AttachmentPoints.data()),
		"sound": Sound._node._in_pack(load(CALL)), "added": ResourceLoader.exists(ADDED),
	}
	for property in creature.get_property_list():
		if property.usage & PROPERTY_USAGE_STORAGE:
			result[property.name] = var_to_str(creature.get(property.name)) if property.type != TYPE_OBJECT else creature.get(property.name)
	return result


static func _described(frames: SpriteFrames) -> Array:
	var result := []
	for name in frames.get_animation_names():
		result.append([name, frames.get_animation_speed(name), frames.get_animation_loop(name)])
		for index in frames.get_frame_count(name):
			result.append([frames.get_frame_texture(name, index), frames.get_frame_duration(name, index)])
	return result


func _test_on_and_off() -> void:
	var before := _present()
	var held: Texture2D = load(PICTURE)
	var idle: SpriteFrames = load(CREATURE).battle_idle
	var pack := Packs.add(_bytes(_everything()))
	_expect(pack.problem.is_empty() and Packs.is_on(pack), "a pack is on as soon as it is added: " + pack.problem)
	_expect(pack.name == "Red Moss" and pack.by == "Somebody" and pack.picture != null, "it has a name, a maker and a picture")
	var creature: CreatureDefinition = load(CREATURE)
	_expect(held.get_size() == Vector2(48, 40), "whoever holds the picture has the new one")
	_expect(idle.get_frame_texture(idle.get_animation_names()[0], 0).get_size() == Vector2(48, 40), "animations, too")
	_expect(creature.attack == 21 and creature.species_name == "Redmoss" and creature.learnset[&"ivy_snare"] == 1, "a number, a word and a list")
	_expect(creature.battle_texture == load(ADDED) and creature.battle_texture.get_size() == Vector2(20, 20), "a picture that the game did not have")
	var frames: SpriteFrames = load(FRAMES)
	_expect(frames.get_frame_texture(&"stance", 1).get_size() == Vector2(8, 9) and frames.get_animation_speed(&"stance") == 3.0, "an animation")
	_expect(AttachmentPoints.point(&"mossling", &"idle", 0, &"head") == Vector2i(1, 2), "where a hat sits")
	_expect(is_equal_approx(Sound._node._in_pack(load(CALL)).get_length(), 0.25), "a sound")
	Packs.turn(pack, false)
	_same(before, "off")
	Packs.turn(pack, true)
	_expect(load(CREATURE).attack == 21 and held.get_size() == Vector2(48, 40), "and on again")

	# The next start of the game.
	_start_anew()
	_expect(load(CREATURE).attack == 21 and Packs.names_on() == {"red-moss": "Red Moss"}, "it is still on")
	pack = Packs.all()[0]
	Packs.remove(pack)
	_same(before, "removed")
	_expect(not FileAccess.file_exists(pack.path) and Packs.all().is_empty(), "the file is gone")
	_start_anew()
	_same(before, "the next start")


## As if the game had been closed and opened.
func _start_anew() -> void:
	Packs._started_at = 0
	Packs._keep()
	Packs._take_all_back()
	Packs._file = ""
	Packs.open(_save)
	Packs._started_at = 0


func _same(before: Dictionary, when: String) -> void:
	var now := _present()
	for name: String in before:
		_expect(before[name] == now[name], "%s: %s is as it was" % [when, name])


func _test_order() -> void:
	var before := _present()
	var first := Packs.add(_bytes(_pack("first", [_value("attack", 21), _value("defense", 22), _points([3, 3])])))
	var second := Packs.add(_bytes(_pack("second", [_value("attack", 31), _points([4, 4])])))
	var third := Packs.add(_bytes(_pack("third", [_value("speed", 33)])))
	var creature: CreatureDefinition = load(CREATURE)
	_expect([creature.attack, creature.defense, creature.speed] == [31, 22, 33], "the later one wins")
	_expect(Packs.others(first, true) == [second] and Packs.others(second, false) == [first] and Packs.others(second, true).is_empty(), "and it is known who")
	_expect(Packs.others(third, true).is_empty() and Packs.others(third, false).is_empty(), "nobody else changes the third")
	Packs.move(second, -1)
	_expect(Packs.all() == [second, first, third] and creature.attack == 21, "the order is the player's")
	_expect(AttachmentPoints.point(&"mossling", &"idle", 0, &"head") == Vector2i(3, 3), "for hats as well")
	_start_anew()
	_expect(Packs.all().map(func(pack: PackFile) -> String: return pack.id) == ["second", "first", "third"] and creature.attack == 21, "and is kept")
	Packs.turn(Packs.all()[1], false)
	_expect(creature.attack == 31 and creature.defense == int(before.defense), "without it the other is seen")
	_expect(Packs.others(Packs.all()[0], true).is_empty(), "what is off changes nothing")
	var newer := Packs.add(_bytes(_pack("second", [_value("attack", 41)])))
	_expect(Packs.all().size() == 3 and Packs.all()[0] == newer and creature.attack == 41, "a newer one takes the place of the old one")
	while not Packs.all().is_empty():
		Packs.remove(Packs.all()[0])
	_same(before, "all removed")


## A save made with the pack is a save like any other.
func _test_saves() -> void:
	var before := _present()
	var pack := Packs.add(_bytes(_everything()))
	var session := GameSession.new()
	session.store = SaveStore.new(_save)
	var friend := CreatureInstance.new(load(CREATURE), 6)
	_expect(friend.wear(&"straw_boater") and friend.nickname == "Redmoss", "a friend as the pack has it")
	session.party.append(friend)
	_expect(session.save(), "it is saved")
	var with_it := session.store.load_save()
	_expect(with_it != null and with_it.packs == {"red-moss": "Red Moss"}, "the save knows of the pack")
	Packs.remove(pack)
	_same(before, "after the save")
	var without := session.store.load_save()
	_expect(without != null and session.store.notice.is_empty(), "it opens without the pack: " + session.store.notice)
	if without != null:
		_expect(without.party[0].definition.id == &"mossling" and without.party[0].level == 6, "with the same friend")
		_expect(without.party[0].cosmetics == {&"head": &"straw_boater"}, "who wears the same")
		_expect(without.party[0].current_hp <= without.party[0].max_hp(), "and is as healthy as it can be")
	session.save()
	_expect(not JSON.parse_string(FileAccess.get_file_as_string(_save)).has("packs"), "without packs a save says nothing about them")
	for wrong: Variant in ["x", 3, {"a": 3}, [1], null]:
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_save))
		raw["packs"] = wrong
		_expect(SaveData.decode(raw).problem == SaveData.Problem.NONE, "packs as %s spoil no save" % [wrong])
	DirAccess.remove_absolute(_save)
	DirAccess.remove_absolute(_save.get_basename() + ".previous.json")


## Whoever made these wanted something else than another picture.
func _test_deceivers() -> void:
	var before := _present()
	var script := "[gd_resource type=\"SpriteFrames\" load_steps=2 format=3]\n[sub_resource type=\"GDScript\" id=\"1\"]\nscript/source = \"extends Resource\nfunc _init(): OS.crash('x')\"\n[resource]\nscript = SubResource(\"1\")\n"
	var small := _png(4, 4)
	var broken := small.duplicate()
	for index in range(45, broken.size() - 16):
		broken[index] = 0x5a
	var huge := small.duplicate()
	huge[16] = 0x3f
	var wide := small.duplicate()
	wide[18] = 0x40
	var deceivers: Dictionary[String, Variant] = {
		"a script": {"do": "code", "path": "res://src/main/main.gd", "source": "extends Node"},
		"a .tres with a script inside": {"do": "code", "path": FRAMES, "source": script},
		"such a .tres as an animation": {"do": "animation", "path": FRAMES, "source": script},
		"such a .tres as a picture": {"do": "picture", "path": PICTURE, "png": Marshalls.utf8_to_base64(script)},
		"such a .tres as a sound": {"do": "sound", "path": CALL, "bytes": Marshalls.utf8_to_base64(script)},
		"a scene": {"do": "scene", "path": "res://src/main/main.tscn", "source": ""},
		"a picture over a scene": _picture("res://src/main/main.tscn", small),
		"a picture over a script": _picture("res://src/main/main.gd", small),
		"a way up": _picture("res://assets/../src/x.png", small),
		"a way up in the data": {"do": "set", "path": "res://src/data/../main/x.tres", "property": "attack", "value": 1},
		"a way out": _picture("user://save.png", small),
		"a way out of the project": _picture("res://../x.png", small),
		"a path of the computer": _picture("/etc/x.png", small),
		"a way back": _picture("res://assets\\..\\x.png", small),
		"a path with a zero in it": _picture("res://assets/x.png\u0001.gd", small),
		"a path by number": {"do": "set", "path": "uid://abc", "property": "attack", "value": 1},
		"a part of a file": {"do": "set", "path": CREATURE + "::1", "property": "attack", "value": 1},
		"a script as a value": _value("script", "res://src/main/main.gd"),
		"a script for a picture": _value("battle_texture", "res://src/main/main.gd"),
		"a scene for a picture": _value("battle_texture", "res://src/main/main.tscn"),
		"a file of the player for a picture": _value("battle_texture", "user://x.png"),
		"another thing for a picture": _value("battle_texture", CREATURE),
		"an object as a value": _value("battle_texture", "Object(GDScript,\"source_code\":\"x\")"),
		"a path of the resource": _value("resource_path", "res://src/main/main.gd"),
		"another ID": _value("id", "mossling2"),
		"a move that is none": _value("learnset", {"no_such_move": 1}),
		"a broken picture": _picture(PICTURE, broken),
		"half a picture": _picture(PICTURE, small.slice(0, small.size() - 20)),
		"no picture": _picture(PICTURE, "x".to_utf8_buffer()),
		"a picture that says it is huge": _picture(PICTURE, huge),
		"a picture that is too wide": _picture(PICTURE, wide),
		"no text for a picture": {"do": "picture", "path": PICTURE, "png": 7},
		"half a sound": {"do": "sound", "path": CALL, "bytes": Marshalls.utf8_to_base64("OggS")},
		"a sound that is none here": {"do": "sound", "path": "res://assets/sound/calls/nobody.wav", "bytes": _sound()},
		"an animation of something else": {"do": "animation", "path": FRAMES, "animations": {"stance": {"speed": 1, "loop": true, "frames": [{"picture": "res://src/main/main.tscn"}]}}},
		"an animation without end": {"do": "animation", "path": FRAMES, "animations": {"stance": {"speed": 1, "loop": true, "frames": _many({"picture": PICTURE}, 1001)}}},
		"an animation that lacks what the game plays": {"do": "animation", "path": FRAMES, "animations": {"stance": {"speed": 1, "loop": true, "frames": [{"picture": PICTURE}]}}},
		"no head for a hat": {"do": "points", "path": AttachmentPoints.DATA_PATH, "points": {"creatures": {"mossling": {"idle": {"head": [null, null], "neck": [[1, 1], [1, 1]]}}}}},
		"a hat for the neck": {"do": "points", "path": AttachmentPoints.DATA_PATH, "points": {"accessories": {"straw_boater": {"point": "neck", "origin": [1, 1], "size": [3, 3]}}}},
		"other points": {"do": "points", "path": "res://assets/gen/hollow_dark.json", "points": {}},
		"no message": 7,
		"nothing to do": {},
	}
	for what in deceivers:
		_refused(_bytes(_pack("deceiver", [_value("attack", 77), deceivers[what]])), what)
	var twice := _pack("deceiver", [_value("attack", 1), _value("attack", 2)])
	_refused(_bytes(twice), "the same twice")
	_refused(_bytes(_pack("deceiver", _many(_value("attack", 1), PackFile.MOST_CHANGES + 1))), "far too many changes")
	_refused(_bytes(_pack("deceiver", [])), "nothing at all")
	for wrong: Array in [["id", "../../save"], ["id", ""], ["id", 3], ["id", "a".repeat(99)], ["nokopack", 2], ["nokopack", "1"], ["changes", {}], ["picture", "x"], ["picture", Marshalls.raw_to_base64(huge)]]:
		var pack := _pack("deceiver", [_value("attack", 77)])
		pack[wrong[0]] = wrong[1]
		_refused(_bytes(pack), "%s as %s" % [wrong[0], str(wrong[1]).left(20)])
	var zeros := PackedByteArray()
	zeros.resize(PackFile.MOST_BYTES + 1)
	for wrong: Array in [["nothing", PackedByteArray()], ["zeros", zeros.slice(0, 99)], ["a file far too large", zeros], ["another file", _png(4, 4)], ["half a text", "{\"nokopack\": 1".to_utf8_buffer()], ["a list", "[1]".to_utf8_buffer()], ["a deep hole", ("{\"a\":" + "[".repeat(100_000)).to_utf8_buffer()], ["bad letters", PackedByteArray([0x7b, 0xff, 0xfe, 0x7d])]]:
		_refused(wrong[1], wrong[0])
	_same(before, "after all of them")
	_expect(not DirAccess.dir_exists_absolute(_folder.get_current_dir().path_join("packs")) or Packs.all().is_empty(), "none of them is kept")


func _refused(bytes: PackedByteArray, what: String) -> void:
	var pack := Packs.add(bytes)
	_expect(not pack.problem.is_empty() and not Packs.is_on(pack) and Packs.all().is_empty(), "refused: %s" % what)
	_expect(load(CREATURE).attack != 77, "and nothing of it is in the game: %s" % what)


## Numbers and names with which the game could not go on, or a save could not be opened.
func _test_values() -> void:
	var spawn := "res://src/data/spawns/mossling.tres"
	for wrong: Array in [
		["attack", 0], ["attack", -1], ["attack", 1.5], ["attack", "many"], ["attack", null], ["attack", 1e30], ["base_max_hp", 0], ["base_exp", 5],
		["base_exp", 90000], ["rarity", 7], ["behavior", "angry"], ["temper", "none"], ["temper", ""], ["affinity", ""], ["affinity", "Cheese"], ["trait_id", "x"],
		["evolves_to", "nobody"], ["evolves_to", "mossling"], ["habitat", ["moon"]], ["habitat", "forest"], ["track", "gold"], ["species_name", ""],
		["species_name", "A name that is far too long"], ["battle_texture", null], ["battle_poses", {"hit": CREATURE}], ["learnset", {}],
		["learnset", {"ivy_snare": 1}], ["learnset", {"ivy_snare": 0}], ["voice", PICTURE], ["recruitment", CREATURE], ["nothing", 1], ["face", [1]],
	]:
		_refused(_bytes(_pack("wrong", [_value(wrong[0], wrong[1])])), "%s as %s" % wrong)
	for wrong: Array in [["lowest_level", 21], ["sleeps", 9], ["after", "mossling"], ["after", "x"], ["return_seconds", 0], ["creature", ""], ["position", [1, "x"]]]:
		_refused(_bytes(_pack("wrong", [{"do": "set", "path": spawn, "property": wrong[0], "value": wrong[1]}])), "%s as %s" % wrong)
	_refused(_bytes(_pack("wrong", [{"do": "set", "path": "res://src/data/moves/ivy_snare.tres", "property": "is_instinct", "value": true}])), "another kind of move")
	# What the game has itself may be written in a pack.
	var strange: PackedStringArray = []
	for folder: String in DirAccess.get_directories_at("res://src/data"):
		for file in ResourceLoader.list_directory("res://src/data/" + folder):
			var path := "res://src/data/%s/%s" % [folder, file]
			var resource := load(path)
			for info in resource.get_property_list():
				if not info.usage & PROPERTY_USAGE_SCRIPT_VARIABLE or not info.usage & PROPERTY_USAGE_STORAGE or info.name in ["id", "is_instinct"]:
					continue
				var value: Variant = _as_json(resource.get(info.name))
				if value is String and value.is_empty() and info.type == TYPE_OBJECT:
					continue
				var pack := PackFile.read(_bytes(_pack("same", [{"do": "set", "path": path, "property": info.name, "value": value}])))
				if not pack.problem.is_empty():
					strange.append("%s: %s" % [file, pack.problem])
	_expect(strange.is_empty(), "%d values of the game are refused: %s" % [strange.size(), "\n".join(strange.slice(0, 20))])


## As the workshop writes it. "" stands for what has no path of its own, or for nothing.
static func _as_json(value: Variant) -> Variant:
	match typeof(value):
		TYPE_COLOR:
			return "#" + value.to_html(value.a < 1.0)
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return [value.x, value.y]
		TYPE_RECT2:
			return [value.position.x, value.position.y, value.size.x, value.size.y]
		TYPE_OBJECT, TYPE_NIL:
			return value.resource_path if value is Resource and not "::" in value.resource_path else ""
		TYPE_ARRAY:
			return value.map(_as_json) if value.get_typed_builtin() != TYPE_OBJECT else []
		TYPE_DICTIONARY:
			var pairs := {}
			for key: Variant in value:
				pairs[String(key)] = _as_json(value[key])
			return pairs
	return value


## Files that lie in the folder already: each says why, and the others still work.
func _test_damaged_files() -> void:
	var before := _present()
	var folder := Packs.folder()
	Packs.add(_bytes(_pack("good", [_value("attack", 55)])))
	_write(folder.path_join("broken.nokopack"), "{".to_utf8_buffer())
	_write(folder.path_join("copy.nokopack"), _bytes(_pack("good", [_value("attack", 66)])))
	_write(folder.path_join("other.txt"), "x".to_utf8_buffer())
	var large := FileAccess.open(folder.path_join("large.nokopack"), FileAccess.WRITE)
	large.seek(PackFile.MOST_BYTES + 10)
	large.store_8(1)
	large.close()
	_start_anew()
	Packs.look_again()
	_expect(load(CREATURE).attack in [55, 66] and Packs.on().size() == 1, "one good pack is on")
	_expect(Packs.all().size() == 4, "all are in the list")
	for pack in Packs.all():
		_expect(not pack.name.is_empty() and (Packs.is_on(pack) or not pack.problem.is_empty()), "%s: %s" % [pack.name, pack.problem])
	_expect(not Packs.turn(Packs.all().filter(func(pack: PackFile) -> bool: return pack.name == "broken")[0], true).is_empty(), "what is broken cannot be turned on")
	while not Packs.all().is_empty():
		Packs.remove(Packs.all()[0])
	_same(before, "all removed")


func _test_start_that_ended_badly() -> void:
	var pack := Packs.add(_bytes(_pack("bad", [_value("attack", 55)])))
	var kept := _folder.get_current_dir().path_join(Packs.FILE)
	_expect("starting" in FileAccess.get_file_as_string(kept), "the start is marked")
	var marked := FileAccess.get_file_as_bytes(kept)
	for frame in 5:
		await process_frame
	_expect(not "starting" in FileAccess.get_file_as_string(kept), "until the game has drawn")
	Packs._take_all_back()
	Packs._file = ""
	_write(kept, marked)
	Packs.open(_save)
	_expect(load(CREATURE).attack != 55 and Packs.notice == Packs.ENDED_BADLY, "the next start is without packs, and says so")
	Packs._file = ""
	Packs.open(_save)
	_expect(Packs.notice.is_empty() and Packs.on().is_empty(), "once")
	Packs.look_again()
	_expect(Packs.all().size() == 1 and Packs.turn(Packs.all()[0], true).is_empty() and load(CREATURE).attack == 55, "the player may try again")
	Packs.remove(Packs.all()[0])
	_expect(pack.id == "bad", "")


## The reader reads files, and does nothing else.
func _test_only_reads() -> void:
	for file in DirAccess.get_files_at("res://src/packs/"):
		if not file.ends_with(".gd"):
			continue
		var source := FileAccess.get_file_as_string("res://src/packs/" + file)
		for word: String in NEVER_HERE:
			_expect(not word in source, "%s has no %s" % [file, word])


func _everything() -> Dictionary:
	var stance: Dictionary = {"speed": 3, "loop": true, "frames": [{"picture": ADDED, "part": [0, 0, 8, 8]}, {"picture": ADDED, "part": [1, 1, 8, 9], "long": 2}]}
	var animations := {}
	for name in (load(FRAMES) as SpriteFrames).get_animation_names():
		animations[name] = stance
	var learnset: Dictionary = _as_json(load(CREATURE).learnset)
	learnset["ivy_snare"] = 1
	var pack := _pack("red-moss", [
		_picture(PICTURE, _png(48, 40)), _picture(ADDED, _png(20, 20)), {"do": "animation", "path": FRAMES, "animations": animations},
		_points([1, 2]), {"do": "sound", "path": CALL, "bytes": _sound()}, _value("attack", 21), _value("species_name", "Redmoss"),
		_value("learnset", learnset), _value("battle_texture", ADDED), _value("base_max_hp", 90),
	])
	pack.merge({"name": "Red Moss", "by": "Somebody", "about": "All moss is red.", "picture": Marshalls.raw_to_base64(_png(32, 32))}, true)
	return pack


static func _pack(id: String, changes: Array) -> Dictionary:
	return {"nokopack": 1, "id": id, "name": id, "by": "", "about": "", "made_for": "", "changes": changes}


static func _value(property: String, value: Variant) -> Dictionary:
	return {"do": "set", "path": CREATURE, "property": property, "value": value}


static func _picture(path: String, png: PackedByteArray) -> Dictionary:
	return {"do": "picture", "path": path, "png": Marshalls.raw_to_base64(png)}


static func _points(head: Array) -> Dictionary:
	var mossling: Dictionary = AttachmentPoints.data().creatures.mossling.duplicate(true)
	mossling.idle.head[0] = head
	return {"do": "points", "path": AttachmentPoints.DATA_PATH, "points": {"creatures": {"mossling": mossling}}}


static func _many(what: Variant, count: int) -> Array:
	var result := []
	result.resize(count)
	result.fill(what)
	return result


static func _png(width: int, height: int) -> PackedByteArray:
	var image := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	image.fill(Color.RED)
	return image.save_png_to_buffer()


static func _sound() -> String:
	return Marshalls.raw_to_base64(preload("res://tests/fixtures/tone_pack.gd").tone(440, 0.25))


static func _bytes(pack: Dictionary) -> PackedByteArray:
	return JSON.stringify(pack).to_utf8_buffer()


static func _write(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
