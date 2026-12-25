extends RefCounted
## Writes a new creature from a name, an affinity and a sprite, with values in the middle
## of the others, so that it can battle at once. What only its maker can know stays empty:
## its words, its call, its place in the world. CreatureChecks names all of that.
##
##     const Maker := preload("res://workbench/creature_maker.gd")
##     var made := Maker.make("Frostling", &"Ice", "/a/folder/frostling.png")
##     if made.refusal.is_empty():
##         var creature := Maker.open(made.creature_file)
##
## No file is ever written over. A sprite from outside of the project is copied to
## assets/creatures/<id>/battle.png; one inside is used where it is. Pictures and a call
## that already have the creature's name are used too, see _drawn().

const Checks := preload("res://workbench/creature_checks.gd")

const CREATURES := "src/data/creatures/"
const PICTURES := "assets/creatures/"
const DRAWN := "assets/gen/"
const CALLS := "assets/sound/calls/"
## These stand for something else among the pictures and attachment points.
const TAKEN: Array[String] = ["back", "familiar"]
const LATER_LEVEL := 7
## For an affinity that has none of its own yet.
const COMMON_AFFINITY := &"Beast"
const COMMON_INSTINCT := &"settle_in"
const COMMON_TRAIT := &"packed_loam"


class Made:
	## Why nothing was written, or empty.
	var refusal := ""
	var id: StringName
	var creature_file := ""
	## Everything that was written.
	var files: Array[String] = []


## `root` is the project, or another folder for a trial.
static func make(species_name: String, affinity: StringName, sprite: String, root := "res://") -> Made:
	var made := Made.new()
	species_name = species_name.strip_edges()
	# "assets/gen/..." is a path in the project.
	if sprite.is_relative_path() and FileAccess.file_exists(root.path_join(sprite)):
		sprite = root.path_join(sprite)
	made.id = StringName(species_name.to_lower().replace(" ", "_").replace("-", "_"))
	made.creature_file = root.path_join(CREATURES + made.id + ".tres")
	made.refusal = _refusal(species_name, made, affinity)
	if not made.refusal.is_empty():
		return made
	var picture := Image.new()
	if not FileAccess.file_exists(sprite) or picture.load(ProjectSettings.globalize_path(sprite)) != OK:
		made.refusal = "There is no picture at '%s'." % sprite
		return made
	if picture.is_invisible():
		made.refusal = "The picture is empty."
		return made
	var texts: Dictionary[String, String] = {}
	var texture := _inside(sprite, root)
	var is_copied := texture.is_empty()
	if is_copied:
		texture = root.path_join(PICTURES + made.id + "/battle.png")
		texts[texture.get_base_dir().path_join("points.json")] = _points(picture)
	texts[made.creature_file] = _creature(species_name, made.id, affinity, texture, root)
	for path: String in texts.keys() + ([texture] if is_copied else []):
		if FileAccess.file_exists(path):
			made.refusal = "%s is there already, and nothing is written over." % path
			return made
	for path: String in texts:
		if not _write(path, texts[path].to_utf8_buffer(), made):
			return made
	if is_copied:
		_write(texture, FileAccess.get_file_as_bytes(sprite), made)
	return made


static func _refusal(species_name: String, made: Made, affinity: StringName) -> String:
	if species_name.is_empty():
		return "It needs a name."
	if species_name.length() > Checks.LONGEST_NAME:
		return "A name has at most %d letters." % Checks.LONGEST_NAME
	if RegEx.create_from_string("^[a-z][a-z0-9_]*$").search(made.id) == null:
		return "A name begins with a letter from A to Z and has only such letters and numbers."
	if TAKEN.has(String(made.id)):
		return "The name %s stands for something else." % species_name
	if ContentCatalog.affinity(affinity) == null:
		return "There is no affinity '%s'. There are: %s." % [affinity, ", ".join(affinity_ids())]
	if FileAccess.file_exists(made.creature_file):
		return "%s is there already, and nothing is written over." % made.creature_file
	return ""


static func affinity_ids() -> Array:
	return ContentCatalog.affinities().map(func(affinity: AffinityDefinition) -> String: return affinity.id)


static func _write(path: String, content: PackedByteArray, made: Made) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null or not file.store_buffer(content):
		made.refusal = "%s cannot be written: %s." % [path, error_string(FileAccess.get_open_error())]
		return false
	made.files.append(path)
	return true


## The path of a file inside the root as a creature names it, or "" for one outside.
static func _inside(path: String, root: String) -> String:
	var full := ProjectSettings.globalize_path(path).simplify_path()
	var folder := ProjectSettings.globalize_path(root).simplify_path().trim_suffix("/") + "/"
	return root.path_join(full.trim_prefix(folder)) if full.begins_with(folder) else ""


# --- Opening ---


## The creature in this file, or null. Godot imports pictures and sounds only when the
## editor starts. A file that it has not seen yet is read here as it is, so that a new
## creature can be tried at once.
static func open(path: String) -> CreatureDefinition:
	# Whoever holds these keeps them in the cache, where the creature finds them.
	var fresh: Array[Resource] = []
	for file in Checks.named_files(path):
		if ResourceLoader.exists(file) or not FileAccess.file_exists(file):
			continue
		var full := ProjectSettings.globalize_path(file)
		var resource: Resource = null
		match file.get_extension():
			"png":
				var picture := Image.new()
				if picture.load(full) == OK:
					resource = ImageTexture.create_from_image(picture)
			"wav":
				resource = AudioStreamWAV.load_from_file(full)
		if resource != null:
			resource.take_over_path(file)
			fresh.append(resource)
	if not Checks.missing_files(path).is_empty():
		return null
	return load(path) as CreatureDefinition


# --- Sensible values ---


static func _creature(species_name: String, id: StringName, affinity: StringName, texture: String, root: String) -> String:
	var files := [
		["Script", "res://src/data/creature_definition.gd", "1"],
		["Texture2D", texture, "2"],
		["Resource", "res://src/data/recruitment/takes_treats.tres", "9"],
	]
	var idle := ""
	var more := ""
	var drawn := _drawn(id, texture, root)
	if drawn.has("idle"):
		files.append(["Texture2D", drawn.idle, "3"])
		idle = """[sub_resource type="SpriteFrames" id="SpriteFrames_idle"]
animations = [{
"frames": [{"duration": 1.0, "texture": ExtResource("2")}, {"duration": 1.0, "texture": ExtResource("3")}],
"loop": true,
"name": &"idle",
"speed": 2.0
}]

"""
		more += 'battle_idle = SubResource("SpriteFrames_idle")\n'
	if drawn.has("voice"):
		files.append(["AudioStream", drawn.voice, "sound"])
		more += 'voice = ExtResource("sound")\n'
	var poses: PackedStringArray = []
	for pose in Checks.POSES:
		if drawn.has(pose):
			files.append(["Texture2D", drawn[pose], "pose_" + pose])
			poses.append('&"%s": ExtResource("pose_%s")' % [pose, pose])
	if not poses.is_empty():
		more += "battle_poses = Dictionary[StringName, Texture2D]({\n%s\n})\n" % ",\n".join(poses)
	var text := '[gd_resource type="Resource" script_class="CreatureDefinition" load_steps=%d format=3]\n\n' % (
		files.size() + 1 + int(not idle.is_empty())
	)
	for file: Array in files:
		text += '[ext_resource type="%s" path="%s" id="%s"]\n' % file
	var learnset: PackedStringArray = []
	var moves := _moves(affinity)
	for move_id in moves:
		learnset.append('&"%s": %d' % [move_id, moves[move_id]])
	text += "\n" + idle + "[resource]\n" + 'script = ExtResource("1")\n'
	text += 'id = &"%s"\nspecies_name = "%s"\n' % [id, species_name]
	text += 'species_text = ""\nhabits = ""\ndiet = ""\n'
	text += 'affinity = &"%s"\nhabitat = Array[StringName]([])\n' % affinity
	for statistic: String in ["base_max_hp", "attack", "defense", "speed"]:
		text += "%s = %d\n" % [statistic, _in_the_middle(statistic)]
	# Even at first: whoever makes it gives it its own shape on NUMBERS.
	for index in CreatureDefinition.GROWTHS.size():
		text += "%s = %d\n" % [CreatureDefinition.GROWTHS[index], CreatureDefinition.EVEN_GROWTH[index]]
	text += 'temper = &"careful"\ntrait_id = &"%s"\nbase_exp = %d\n' % [_trait(affinity), snappedi(_in_the_middle("base_exp"), 10)]
	text += "learnset = Dictionary[StringName, int]({\n%s\n})\n" % ",\n".join(learnset)
	text += 'behavior = "curious"\nrecruitment = ExtResource("9")\nbattle_texture = ExtResource("2")\n'
	return text + more


## Writes this growth into the creature's file, in place of the growth that is there, and
## leaves the rest of the file as it is. Refuses a growth whose sum is not GROWTH_SUM.
static func write_growth(path: String, growth: Array[int]) -> Error:
	var sum := 0
	for value in growth:
		sum += value
	if growth.size() != CreatureDefinition.GROWTHS.size() or sum != CreatureDefinition.GROWTH_SUM or growth.min() <= 0:
		return ERR_INVALID_PARAMETER
	var text := FileAccess.get_file_as_string(path)
	var lines := text.split("\n")
	var start := lines.find("[resource]")
	if start < 0:
		return ERR_FILE_CORRUPT
	var kept: PackedStringArray = []
	var after := start
	for index in lines.size():
		var line := lines[index]
		if index > start and CreatureDefinition.GROWTHS.any(func(field: StringName) -> bool: return line.begins_with(field + " = ")):
			continue
		kept.append(line)
		if index > start and line.begins_with("speed = "):
			after = kept.size()
	if after == start:
		after = start + 2
	for index in growth.size():
		kept.insert(after + index, "%s = %d" % [CreatureDefinition.GROWTHS[index], growth[index]])
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string("\n".join(kept))
	return OK


## What Pixelsrc and the sound script have already made for it, by the names that all
## creatures use: a second resting frame, poses and a call.
static func _drawn(id: StringName, texture: String, root: String) -> Dictionary:
	var result := {}
	var second := root.path_join("%s%s_idle_1.png" % [DRAWN, id])
	if texture.get_file() == "%s_idle_0.png" % id and FileAccess.file_exists(second):
		result["idle"] = second
	for pose in Checks.POSES:
		var path := root.path_join("%sposes/%s_%s.png" % [DRAWN, id, pose])
		if FileAccess.file_exists(path):
			result[pose] = path
	var voice := root.path_join("%s%s.wav" % [CALLS, id])
	if FileAccess.file_exists(voice):
		result["voice"] = voice
	return result


## Whoever can be met in the world and has not grown out of somebody else.
static func _young() -> Array[CreatureDefinition]:
	return ContentCatalog.creatures().filter(func(creature: CreatureDefinition) -> bool:
		return creature.recruitment != null and FieldJournal.form_before(creature.id) == null
	)


static func _in_the_middle(property: String) -> int:
	var values := _young().map(func(creature: CreatureDefinition) -> int: return creature.get(property))
	values.sort()
	return values[values.size() / 2]


## That of a young creature of its kind.
static func _trait(affinity: StringName) -> StringName:
	for creature in _young():
		if creature.affinity == affinity:
			return creature.trait_id
	return COMMON_TRAIT


## Two weak techniques of its own affinity, one of the body, an Instinct, and later the
## strongest of its own. What its affinity lacks is filled up with the weakest of others.
static func _moves(affinity: StringName) -> Dictionary[StringName, int]:
	var own := _techniques(func(move: MoveDefinition) -> bool: return move.affinity == affinity)
	var common := _techniques(func(move: MoveDefinition) -> bool: return move.affinity == COMMON_AFFINITY and affinity != COMMON_AFFINITY)
	var others := _techniques(func(move: MoveDefinition) -> bool: return move.affinity != affinity and move.affinity != COMMON_AFFINITY)
	var last: StringName = own.pop_back() if own.size() > 1 else common.pop_back() if not common.is_empty() else others.pop_back()
	var result: Dictionary[StringName, int] = {}
	for move_id: StringName in own.slice(0, 2) + common + others:
		if result.size() < 3:
			result[move_id] = 1
	result[_instinct(affinity)] = 1
	result[last] = LATER_LEVEL
	return result


## From the weakest to the strongest.
static func _techniques(fits: Callable) -> Array[StringName]:
	var moves := ContentCatalog.moves().filter(func(move: MoveDefinition) -> bool: return not move.is_instinct and fits.call(move))
	moves.sort_custom(func(one: MoveDefinition, other: MoveDefinition) -> bool:
		return one.id < other.id if one.power == other.power else one.power < other.power
	)
	return Array(moves.map(func(move: MoveDefinition) -> StringName: return move.id), TYPE_STRING_NAME, &"", null)


static func _instinct(affinity: StringName) -> StringName:
	for move in ContentCatalog.moves():
		if move.is_instinct and move.affinity == affinity:
			return move.id
	return COMMON_INSTINCT


## A first guess at where it wears something: a hat on the top of its head, a scarf a third
## of the way down. scripts/build_pixel_assets.py reads this file.
static func _points(picture: Image) -> String:
	if picture.is_compressed():
		picture.decompress()
	var used := picture.get_used_rect()
	return JSON.stringify({
		"idle": {
			"head": [_drawn_at(picture, used, 0)],
			"neck": [_drawn_at(picture, used, used.size.y / 3)],
		},
		"neck_area": [0, 0, picture.get_width(), picture.get_height()],
	}, "  ") + "\n"


## The middle of what is drawn in this row, or in the next one that has anything.
static func _drawn_at(picture: Image, used: Rect2i, row: int) -> Array[int]:
	for y in range(used.position.y + row, used.end.y):
		var drawn: Array[int] = []
		for x in range(used.position.x, used.end.x):
			if picture.get_pixel(x, y).a > 0.0:
				drawn.append(x)
		if not drawn.is_empty():
			return [drawn[drawn.size() / 2], y]
	return [used.position.x, used.position.y]
