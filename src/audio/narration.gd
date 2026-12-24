class_name Narration
extends RefCounted
## Every line that the voice of the story may speak, by name. A sound pack may hold a
## recording of it under that name, see SoundPack.
##
## The words stay where the game shows them. This only names them, so a line that is
## changed there is changed here too. Whatever is shown is looked up by its words, and
## a line with the name that the player gave the familiar is not found: nobody can
## have recorded it. What people in the game say is not the storyteller's either.

const FOLDER := "narration/"
const _FEATURES := "res://src/world/features/%s.gd"

static var _words: Dictionary[StringName, String] = {}
static var _names: Dictionary[String, StringName] = {}


## Name, such as "narration/guide/pool" -> the words, in the order of the story.
static func lines() -> Dictionary[StringName, String]:
	if _words.is_empty():
		_collect()
	return _words


## The name of the line with these words, or none.
static func name_of(words: String) -> StringName:
	lines()
	return _names.get(words, &"")


## Loaded and not preloaded, because the features know the dialogue box, which asks here.
static func _collect() -> void:
	var familiar: GDScript = load(_FEATURES % "familiar")
	_add_all("opening/", familiar.FOUND + PackedStringArray([familiar.COMES_DOWN]))
	_add_all("opening/friend_", familiar.about_first_friend(ContentCatalog.creature(&"ampust").species_name))
	for step in StoryGuide.LINES:
		# Nobody sees the first step: it lasts as long as the opening scene.
		if step != StoryGuide.MEET_FAMILIAR and not StoryGuide.LINES[step].contains("{name}"):
			_add("guide/" + step, StoryGuide.LINES[step])
	# The first of them says the same as the step before it.
	for species in StoryGuide.FRIEND_LINES:
		if not _names.has(StoryGuide.FRIEND_LINES[species]):
			_add("guide/friend_" + species, StoryGuide.FRIEND_LINES[species])

	# The first sight of an important place.
	_add_all("pool/", load(_FEATURES % "pool").OBSERVATIONS[0])
	# Only the first line, for the second one has the name of the familiar.
	_add("farms/1", load(_FEATURES % "farms").ARRIVED[0])
	_add_all("hollow/", load(_FEATURES % "hollow_dark").TOO_DARK)
	var sluice: GDScript = load(_FEATURES % "sluice")
	_add_all("roots/", sluice.CLOSED)
	_add_all("guardian/", load(_FEATURES % "guardian").MEETING)

	_add_all("sluice/", sluice.EXPLANATION)
	_add("sluice/question", sluice.QUESTION)
	for goes_to: String in [WaterDecision.TOWN, WaterDecision.POOL]:
		_add("sluice/to_the_%s" % goes_to, sluice.CONFIRM[goes_to][0])
	for goes_to: String in [WaterDecision.TOWN, WaterDecision.POOL]:
		_add("sluice/went_to_the_%s" % goes_to, sluice.DECIDED[goes_to])

	var closing: GDScript = load(_FEATURES % "closing")
	for goes_to: String in [WaterDecision.TOWN, WaterDecision.POOL]:
		_add("ending/to_the_%s_brassleaf" % goes_to, closing.TOWN_LINES[goes_to])
		_add("ending/to_the_%s_pool" % goes_to, closing.POOL_LINES[goes_to])
	_add("ending/farewell", closing.FAREWELL)

	# The old path at the farms.
	var herd: GDScript = load(_FEATURES % "herd")
	var path: GDScript = load(_FEATURES % "old_path")
	_add_all("old_path/herd_", herd.SEEN[PathDecision.UNDECIDED])
	_add_all("old_path/gate_", path.EXPLANATION)
	_add("old_path/gate_lane", path.LANE_READY)
	_add("old_path/question", path.QUESTION)
	for goes: String in PathDecision.ANSWERS:
		_add("old_path/%s_confirm" % goes, path.CONFIRM[goes][0])
		_add("old_path/%s_work" % goes, path.WORK[goes])
		_add_all("old_path/%s_herd_" % goes, herd.SEEN[goes])


static func _add_all(group: String, words: PackedStringArray) -> void:
	for index in words.size():
		_add("%s%d" % [group, index + 1], words[index])


static func _add(line: String, words: String) -> void:
	_words[StringName(FOLDER + line)] = words
	_names[words] = StringName(FOLDER + line)
