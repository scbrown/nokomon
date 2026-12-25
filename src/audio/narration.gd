class_name Narration
extends RefCounted
## Every line that the voice of the story may speak, by name. A sound pack may hold a
## recording of it under that name, see SoundPack.
##
## The words stay where the game shows them. This only names them, so a line that is
## changed there is changed here too. Whatever is shown is looked up by its words, and
## a line with the name that the player gave the familiar is not found: nobody can
## have recorded it. What people in the game say is not the storyteller's either.

##
## Most of it carries the main story. What is told beside it, of places, creatures and
## battles, gives way to that: see is_beside() and Sound.

const FOLDER := "narration/"
const _FEATURES := "res://src/world/features/%s.gd"
## Beside the main story: the first part of the names, the feature, and what holds the words
## there. That may be one line, several, or some for each answer. A line in it that needs a
## name stays silent, and so does one that is on the list already.
const BESIDE: Array[Array] = [
	["pool/comes_out", "pool", "COMES_OUT"],
	["burrow/learned", "burrow", "LEARNED"],
	["den/opened", "tunnel", "OPENED"],
	["den/arrived", "tunnel", "ARRIVED"],
	["den/wall", "tunnel", "MURAL"],
	["ferns/learned", "familiar", "LIGHT_TO_WALK_BY"],
	["prints/learned", "footprints", "LEARNED"],
	["hideout/found", "shelter", "WAY_FOUND"],
	["hideout/arrived", "shelter", "ASLEEP"],
	["hideout/seen", "shelter", "ALL_SEEN"],
	["pond/arrived", "pond", "ARRIVED"],
	["pond/learned", "pond", "LEARNED"],
	["pond/stone", "pond", "STONE_LINES"],
	["pond/ferry", "pond", "FERRY_LINES"],
	["icehouse/arrived", "icehouse", "ARRIVED"],
	["icehouse/warm", "icehouse", "ARRIVED_IN_THE_WARM"],
	["icehouse/cold", "icehouse", "ARRIVED_IN_THE_COLD"],
	["boulder/heavy", "boulder", "TOO_HEAVY"],
	["boulder/learned", "boulder", "LEARNED"],
	["dead_tree/leans", "dead_tree", "LEANS"],
	["dead_tree/falls", "dead_tree", "FALLS"],
	["ditch/stone", "ditch_stone", "LIES_IN_IT"],
	["ditch/runs", "ditch_stone", "RUNS"],
	["log/looks", "nurse_log", "LOOKED_AT"],
	["log/breaks", "nurse_log", "BREAKS"],
	["graves/arrived", "fen", "ARRIVED"],
	["graves/stones", "fen", "GRAVES_LINES"],
	["graves/one_too_many", "fen", "ONE_TOO_MANY"],
	["graves/learned", "fen", "LEARNED"],
	["graves/laid", "fen", "LAID"],
	["fen/lead", "fen", "LEAD_WORDS"],
	["fen/arrived", "fen", "ARRIVED_OVER_THERE"],
	["fen/stone", "fen", "STONE_LINES"],
	["birds/learned", "air_lesson", "LEARNED"],
	["cleft/stone", "cleft_gap", "STONE_LINES"],
	["horns/learned", "listening", "LEARNED"],
	["four_stones/looks", "drove", "ROW_LINES"],
	["four_stones/walked", "old_row", "DONE_FIRST"],
	["snail/heap", "slag", "HEAP_LINES"],
	["snail/comes", "slag", "COMES"],
	["dog/fetched", "tarry", "FETCHED"],
	["dog/stays", "tarry", "GREETING"],
	["guardian/calm", "guardian", "CALMING"],
	["track/ends", "tracking", "ENDS"],
	["hay/dusk", "farms", "HAY_DUSK"],
]

static var _words: Dictionary[StringName, String] = {}
static var _names: Dictionary[String, StringName] = {}
## The names of all lines that carry the main story.
static var _story: Dictionary[StringName, bool] = {}


## Name, such as "narration/guide/pool" -> the words, in the order of the story.
static func lines() -> Dictionary[StringName, String]:
	if _words.is_empty():
		_collect()
	return _words


## The name of the line with these words, or none.
static func name_of(words: String) -> StringName:
	lines()
	return _names.get(words, &"")


## Whether this line is told beside the main story, and does not cut off one that carries it.
static func is_beside(line: StringName) -> bool:
	return lines().has(line) and not _story.has(line)


## Where a line belongs, so that it is not spoken twice in a row there. In the main story each
## line stands for itself.
static func place_of(line: StringName) -> StringName:
	return StringName(String(line).get_base_dir()) if is_beside(line) else line


## Loaded and not preloaded, because the features know the dialogue box, which asks here.
static func _collect() -> void:
	_collect_story()
	for line in _words:
		_story[line] = true
	_collect_beside()


static func _collect_story() -> void:
	var familiar: GDScript = load(_FEATURES % "familiar")
	var first_friend := ContentCatalog.creature(&"ampust").species_name
	_add_all("opening/", familiar.FOUND + PackedStringArray([familiar.COMES_DOWN, familiar.with_you(first_friend)]))
	_add_all("opening/friend_", familiar.about_first_friend(first_friend))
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


static func _collect_beside() -> void:
	for place in Telling.PLACES:
		_add("arrived/" + place, Telling.PLACES[place])
	for told in BESIDE:
		_add_told(told[0], load(_FEATURES % told[1]).get_script_constant_map()[told[2]])
	var landmarks: GDScript = load(_FEATURES % "landmarks")
	for place: Dictionary in landmarks.PLACES:
		_add_told(_landmark(place.fact) + "looks", place.lines)
	var finds: Dictionary = load(_FEATURES % "milliner").FINDS
	for item: StringName in finds:
		_add_told("find/%s/looks" % item, finds[item].lines)
	for decision in Telling.AFTER:
		_add_told("after/" + decision, Telling.AFTER[decision])
	for species in ContentCatalog.creatures():
		_add("creature/" + species.id, species.first_sight)
	for what in Telling.BATTLES:
		_add("battle/" + what, Telling.BATTLES[what])


## Each landmark is a place of its own.
static func _landmark(fact: StringName) -> String:
	return "landmark/%s/" % fact.trim_prefix("landmark_")


## `told` is a line, or many of them in arrays and dictionaries. Each place in there is a part
## of the name, so a line keeps its name when the one before it is changed.
static func _add_told(group: String, told: Variant) -> void:
	if told is String:
		if not told.contains("{") and not told.contains("%") and not _names.has(told):
			_add(group, told)
	elif told is Dictionary:
		for key in told:
			_add_told("%s_%s" % [group, key], told[key])
	else:
		for index in told.size():
			_add_told("%s_%d" % [group, index + 1], told[index])


static func _add_all(group: String, words: PackedStringArray) -> void:
	for index in words.size():
		_add("%s%d" % [group, index + 1], words[index])


static func _add(line: String, words: String) -> void:
	_words[StringName(FOLDER + line)] = words
	_names[words] = StringName(FOLDER + line)
