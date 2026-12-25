extends SceneTree
## Every step of the guide, from a party and facts alone: no scene, no nodes. And
## every line helps somebody who does not know the game: it names an act and a place.

const FamiliarFeature := preload("res://src/world/features/familiar.gd")
const Pool := preload("res://src/world/features/pool.gd")
const Burrow := preload("res://src/world/features/burrow.gd")
const Tunnel := preload("res://src/world/features/tunnel.gd")
const Footprints := preload("res://src/world/features/footprints.gd")
const Shelter := preload("res://src/world/features/shelter.gd")
const Pond := preload("res://src/world/features/pond.gd")
const Fen := preload("res://src/world/features/fen.gd")
const Rival := preload("res://src/world/features/rival.gd")
const Farms := preload("res://src/world/features/farms.gd")
const OldPath := preload("res://src/world/features/old_path.gd")
const FarmFolk := preload("res://src/world/features/farm_folk.gd")
const Sluice := preload("res://src/world/features/sluice.gd")
const FernwoodSign := preload("res://src/world/features/fernwood_sign.gd")
## Of each step, the act and the place that its line has to name.
const HELP := {
	StoryGuide.MEET_FAMILIAR: ["Look into", "locomotive on the tracks in Brassleaf"],
	StoryGuide.FIRST_FRIEND: ["Offer a treat", "east of town"],
	StoryGuide.TWO_FIT: ["Rest", "town clinic"],
	StoryGuide.POOL: ["Clear", "pool in east Fernwood"],
	StoryGuide.LESSON: ["Stand still", "ferns north of the pool"],
	StoryGuide.MORE_FRIENDS: ["Make one more friend", "Fernwood, east of town"],
	StoryGuide.PRACTICE: ["Practice with the wild creatures", "Fernwood, east of town"],
	StoryGuide.REST: ["rest", "town clinic"],
	StoryGuide.RIVAL: ["Talk to", "path leaves town to the east"],
	StoryGuide.HOLLOW: ["light the way", "Hollow in the east"],
	StoryGuide.SLUICE: ["Walk on", "far end of the Hollow"],
	StoryGuide.BURROW: ["Keep still", "burrow east of the clinic"],
	StoryGuide.TUNNEL: ["dig", "old stump in north Fernwood"],
	StoryGuide.MOSS: ["Keep still", "moss in south Fernwood"],
	StoryGuide.SHELTER: ["stand still", "prints before the Hollow"],
	StoryGuide.SWIM: ["Stand still", "jetty at the ice pond, south of the town"],
	StoryGuide.CROSSING: ["swim", "over the ice pond"],
	StoryGuide.FERRY: ["In the evening, look out", "ice pond south of town"],
	StoryGuide.BOULDER: ["Lean on the boulder", "north of the path"],
	StoryGuide.DEAD_TREE: ["Push the leaning tree", "south in the Hollow"],
	StoryGuide.GRAVES: ["Stand still", "one who counts", "at the graves up north"],
	StoryGuide.SEVENTH: ["Look for", "graves in north Fernwood"],
	StoryGuide.AT_THE_MILL: ["After dusk, stand still", "mill wheel in Brassleaf"],
	StoryGuide.AT_THE_POOL: ["After dusk, stand still", "pool in east Fernwood"],
	StoryGuide.FEN: ["wait", "fen behind the graves"],
	StoryGuide.FARMS: ["Walk west", "to the farms"],
	StoryGuide.FARM_FOLK: ["Ask", "at the farms", "farmyard and orchard"],
	StoryGuide.OLD_PATH: ["Wait for dusk", "in the hay at the farms", "Watch the old path"],
	StoryGuide.GATE: ["Go to the tied gate", "at the farms, south of the railway bank"],
	StoryGuide.LANDMARKS: ["Look closely", "at the farms, west of town"],
	StoryGuide.DITCH: ["Push the stone out of the ditch", "at the farms, by the barley"],
	StoryGuide.GLIDE: ["By day, watch the birds", "railway bank at the farms"],
	StoryGuide.SAND_PIT: ["take a line over", "sand pit at the farms"],
	StoryGuide.CLEFT: ["In the evening, cross", "north of the Hollow"],
	StoryGuide.LISTEN: ["Stand still", "beside Antlermoth in the Hollow"],
	StoryGuide.FREE_PLAY: ["Look around", "Brassleaf and Fernwood"],
	StoryGuide.HAY: ["rest in the hay", "farm barn"],
}
## The same for the next friend, by species.
const FRIEND_HELP := {
	&"mossling": ["Offer a treat", "east of town"],
	&"srmimilghel": ["Tire", "in the clearing", "offer it a treat"],
	&"cindervole": ["Tire", "west of the pool", "offer it a treat"],
	&"gloamoth": ["Tire", "north of the pool", "offer it a treat"],
	&"lambcap": ["Offer a treat", "on the farm pasture"],
}

## So far from what it names may a creature live.
const NEAR_LANDMARK := 250.0
## Words of color that a line may use, and the picture has to show.
const COLORS: Array[String] = ["green", "orange", "pale", "sooty", "grey"]

var failures := 0


func _init() -> void:
	var guide := StoryGuide
	var alone := _party(1)
	var two := _party(2)
	var strong := _party(2, 16)
	var tired := _party(2)
	tired[0].current_hp = 0
	var named := {&"familiar_name": "Soot"}
	var pool_done := _with(named, {&"brackenewt_joined": true})
	var glowing := _with(pool_done, {&"adaptation_glow": true})
	var past_rival := _with(glowing, {&"rival_beaten": true})
	var calm := _with(past_rival, {&"guardian_calmed": true})

	# The route in its order.
	_expect_step("a new game", alone, {}, guide.MEET_FAMILIAR)
	_expect_step("the familiar has a name", alone, named, guide.FIRST_FRIEND)
	_expect_step("a friend, but one is tired", tired, named, guide.TWO_FIT)
	_expect_step("two are fit", two, named, guide.POOL)
	_expect_step("the pool runs free", two, pool_done, guide.LESSON)
	_expect_step("the familiar glows", strong, glowing, guide.RIVAL)
	_expect_step("the rival is beaten", strong, past_rival, guide.HOLLOW)
	_expect_step("the guardian is calm", two, calm, guide.SLUICE)
	var digging := {&"adaptation_burrow": true}
	var both := digging.merged({&"den_found": true})
	var nose := both.merged({&"adaptation_track": true})
	var followed := nose.merged({&"shelter_open": true})
	var swims := followed.merged({&"adaptation_swim": true})
	var across := swims.merged({&"pond_line_across": true, &"pond_stone_read": true})
	var ferried := across.merged({&"pond_ferry_seen": true})
	var moves := ferried.merged({&"adaptation_move": true})
	var lit := moves.merged({&"hollow_tree_fell": 4})
	var shows := lit.merged({&"adaptation_reveal": true})
	var laid := shows.merged({&"graves_stone_laid": true})
	var remembered := laid.merged({&"spirit_seen_wader": true})
	var over_fen := remembered.merged({&"fen_crossed": true})
	var been_there := over_fen.merged({&"farms_found": true})
	var one_heard := been_there.merged({PathDecision.FARMER_HEARD: true})
	var heard := one_heard.merged({PathDecision.KEEPER_HEARD: true})
	var watched := heard.merged({PathDecision.HERD_SEEN: true})
	var path_decided := watched.merged({PathDecision.FACT: PathDecision.LANE})
	var all_found := path_decided.duplicate()
	for fact in FarmsLayout.LANDMARKS:
		all_found[fact] = true
	var ditch_runs := all_found.merged({&"farms_ditch_open": true})
	var glides := ditch_runs.merged({&"adaptation_glide": true})
	var over_the_pit := glides.merged({&"glided_sand": true})
	var over_the_cleft := over_the_pit.merged({&"glided_cleft": true})
	for goes_to: String in ["town", "pool"]:
		var decided := _with(calm, {&"water_goes_to": goes_to})
		_expect_step("the water goes to the " + goes_to, two, decided, guide.BURROW)
		_expect_step("and the familiar digs", two, _with(decided, digging), guide.TUNNEL)
		_expect_step("and the den is found", two, _with(decided, both), guide.MOSS)
		_expect_step("and the familiar has a nose for tracks", two, _with(decided, nose), guide.SHELTER)
		_expect_step("and one was followed to its end", two, _with(decided, followed), guide.SWIM)
		_expect_step("and the familiar swims", two, _with(decided, swims), guide.CROSSING)
		_expect_step("and the stone across the pond is read", two, _with(decided, across), guide.FERRY)
		_expect_step("and somebody was taken over", two, _with(decided, ferried), guide.BOULDER)
		_expect_step("and the familiar moves things", two, _with(decided, moves), guide.DEAD_TREE)
		_expect_step("and there is light in the Hollow", two, _with(decided, lit), guide.GRAVES)
		_expect_step("and the familiar shows who was here", two, _with(decided, shows), guide.SEVENTH)
		_expect_step("and the seventh stone is laid", two, _with(decided, laid), guide.AT_THE_POOL if goes_to == "pool" else guide.AT_THE_MILL)
		_expect_step("and the wader was seen", two, _with(decided, remembered), guide.FEN)
		_expect_step("and the fen is crossed", two, _with(decided, over_fen), guide.FARMS)
		_expect_step("and the farms are found", two, _with(decided, been_there), guide.FARM_FOLK)
		_expect_step("and only one side is heard", two, _with(decided, one_heard), guide.FARM_FOLK)
		_expect_step("and both are", two, _with(decided, heard), guide.OLD_PATH)
		_expect_step("and the herd was seen", two, _with(decided, watched), guide.GATE)
		_expect_step("and the old path is decided", two, _with(decided, path_decided), guide.LANDMARKS)
		_expect_step("and all that is there", two, _with(decided, all_found), guide.DITCH)
		_expect_step("and the ditch runs", two, _with(decided, ditch_runs), guide.GLIDE)
		_expect_step("and the familiar glides", two, _with(decided, glides), guide.SAND_PIT)
		_expect_step("and was over the pit", two, _with(decided, over_the_pit), guide.CLEFT)
		_expect_step("and over the cleft", two, _with(decided, over_the_cleft), guide.LISTEN)
		_expect_step("and the familiar listens", two, _with(decided, over_the_cleft.merged({&"adaptation_listen": true})), guide.FREE_PLAY)

	# The burrow is no part of the story: it comes up early only for who began there.
	var begun := {&"burrow_stones_cleared": 1}
	_expect_step("one stone is gone", two, _with(glowing, begun), guide.BURROW)
	_expect_step("it learned to dig", two, _with(glowing, begun.merged({&"burrow_stones_cleared": 2, &"adaptation_burrow": true}, true)), guide.TUNNEL)
	_expect_step("the den is found, and the story goes on", strong, _with(glowing, begun.merged(both)), guide.RIVAL)
	_expect_step("even before the pool", two, _with(named, begun), guide.BURROW)

	# Other ways through.
	_expect_step("the friends are at the sanctuary", alone, _with(named, {&"befriended_mossling": true}), guide.TWO_FIT)
	_expect_step("half a pool", two, _with(named, {&"pool_snags_cleared": 2}), guide.POOL)
	_expect_step("glowing before the pool", two, _with(named, {&"adaptation_glow": true}), guide.POOL)
	_expect_step("past the rival without the pool", two, _with(named, {&"rival_beaten": true}), guide.LESSON)
	_expect_step("tired in front of the Hollow", tired, past_rival, guide.TWO_FIT)
	_expect_step("tired, but nothing left to battle", tired, calm, guide.SLUICE)
	_test_ready_or_not(glowing, past_rival)
	_test_from_where_one_stands()

	var lines := {}
	for step in guide.LINES:
		var text: String = guide.LINES[step].replace("{name}", "M".repeat(12))
		lines[text] = true
		_expect(text.length() <= 62, "%s fits into the satchel: %d letters" % [step, text.length()])
	_expect(lines.size() == guide.LINES.size(), "a line of its own for each step")
	for species in guide.FRIEND_LINES:
		_expect(ContentCatalog.creature(species) != null, "%s is a creature" % species)
		_expect(guide.FRIEND_LINES[species].length() <= 62, "the line for %s fits into the satchel" % species)
	_expect(guide.line(two, _state(pool_done)).contains("Soot"), "the familiar is called by its name")
	_test_help()
	_test_places()
	_test_landmarks()
	for word: String in ["herd", "antler", "field", "barley", "open", "choose", "decide"]:
		for step: StringName in [guide.FARM_FOLK, guide.OLD_PATH, guide.GATE]:
			_expect(not guide.LINES[step].to_lower().contains(word), "%s does not tell of the %s" % [step, word])
	for word: String in ["water", "sluice", "mill", "town", "pool", "choose", "decide"]:
		for step: StringName in [guide.HOLLOW, guide.SLUICE]:
			_expect(not guide.LINES[step].to_lower().contains(word), "%s does not tell of the %s" % [step, word])

	print("story guide: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_help() -> void:
	# The steps are the names in the script, so that a new one cannot be forgotten here.
	var constants: Dictionary = (StoryGuide as Script).get_script_constant_map()
	var steps := constants.values().filter(func(value: Variant) -> bool: return value is StringName)
	_expect(steps.size() == StoryGuide.LINES.size(), "every step has a line: %s" % [steps])
	var forbidden := RegEx.create_from_string("[0-9]|(?i:\\b(levels?|press|keys?|button|tab|escape|enter|space)\\b)|\\b[B-HJ-Z]\\b")
	for step: StringName in steps:
		_expect(HELP.has(step), "%s: this test knows its act and place" % step)
		var line: String = StoryGuide.LINES.get(step, "")
		for part: String in HELP.get(step, []):
			_expect(line.contains(part), "%s names '%s': %s" % [step, part, line])
		_expect(forbidden.search(line) == null, "%s names no level and no key: %s" % [step, line])
	_expect(FRIEND_HELP.size() == StoryGuide.FRIEND_LINES.size(), "every next friend is known here")
	for species: StringName in StoryGuide.FRIEND_LINES:
		var line := StoryGuide.FRIEND_LINES[species]
		for part: String in FRIEND_HELP.get(species, []):
			_expect(line.contains(part), "%s: '%s' in %s" % [species, part, line])
		_expect(forbidden.search(line) == null, "%s: no level and no key: %s" % [species, line])
		# The satchel says the same about the place, and the creature wants what the line says.
		_expect(ContentCatalog.spawn(species).whereabouts.contains(FRIEND_HELP[species][1]), "%s lives there" % species)
		var tire_first := ContentCatalog.creature(species).recruitment.kind == RecruitmentCondition.Kind.CALM_THEN_TREAT
		_expect(line.begins_with("Tire") == tire_first, "%s is won over that way" % species)
	# It may be away, or a friend already.
	_expect(not StoryGuide.LINES[StoryGuide.LESSON].to_lower().contains("moth"), "the lesson does not need the moth")


## What the lines say about the map is true.
func _test_places() -> void:
	var town := ExplorationWorld.SETTLEMENT_RIGHT
	var hollow := ExplorationWorld.HOLLOW_X
	var pool := Rect2(Pool.ORIGIN, Vector2.ONE * Pool.SIZE)
	_expect(FamiliarFeature.LOCOMOTIVE_PLACE.x < town and ExplorationWorld.CLINIC_DOOR.x < town, "locomotive and clinic are in the town")
	var mossling := ContentCatalog.spawn(&"mossling")
	_expect(mossling.position.x > town and mossling.position.x < pool.position.x, "the first creature lives just east of town")
	_expect(ContentCatalog.creature(mossling.creature).recruitment.kind == RecruitmentCondition.Kind.TREAT, "and takes a treat")
	_expect(pool.get_center().x > (town + hollow) / 2.0 and pool.end.x < hollow, "the pool is in the east of Fernwood")
	var ferns: Rect2 = FamiliarFeature.FERNS
	_expect(ferns.get_center().y < pool.position.y and ferns.position.x < pool.end.x and ferns.end.x > pool.position.x, "the ferns are north of it")
	_expect(Rival.ON_THE_PATH.x > town and Rival.ON_THE_PATH.x < mossling.position.x, "Corin stands where the path leaves the town")
	var burrow: Vector2 = Burrow.PLACE
	_expect(burrow.x > ExplorationWorld.CLINIC_DOOR.x + 200 and absf(burrow.y - ExplorationWorld.CLINIC_DOOR.y) < 200, "the burrow is east of the clinic")
	_expect(Tunnel.STUMP.x > town and Tunnel.STUMP.y < mossling.position.y, "the stump is in the north of Fernwood")
	var moss: Rect2 = Footprints.MOSS
	_expect(moss.position.x > town and moss.end.x < hollow and moss.position.y > ExplorationWorld.CLINIC_DOOR.y, "the moss is in the south of Fernwood")
	_expect(Shelter.ROUTE[0].x < hollow and Shelter.ROUTE[0].x > hollow - 100, "the prints begin before the Hollow")
	_expect(PondInside.DOOR.y > ExplorationWorld.CLINIC_DOOR.y and PondInside.DOOR.x < town and Pond.DOORWAY.end.y >= ExplorationWorld.WORLD_SIZE.y, "the way to the pond leaves the town in the south")
	_expect(FenInside.DOOR.x > town and FenInside.DOOR.x < hollow and Fen.DOORWAY.position.y == 0.0, "the way to the graves leaves Fernwood in the north")
	_expect(FenInside.GRAVES.all(func(grave: Array) -> bool: return grave[2] > FenInside.WATER.end.y), "the fen lies behind them")
	_expect(SpiritSights.AT_MILL.x < town and pool.grow(60).has_point(SpiritSights.AT_POOL), "somebody is seen at the mill in town, or at the pool")
	_expect(FarmsLayout.AREA.end.x < 0 and Farms.TOWN_SIGNPOST.x < town / 2.0, "the farms lie west of the town, and a signpost on the way")
	_expect(OldPath.GATE.y > 448 and FarmsLayout.GROUND[14].contains("PP"), "the gate is south of the bank, and a crossing leads there")
	_expect(PeopleDay.PEOPLE[&"farmer"].way[0].y < FarmsLayout.at(Vector2(0, 346)).y and PeopleDay.PEOPLE[&"orchardist"].way[0].x < FarmsLayout.at(Vector2(288, 0)).x, "one side is heard in the yard, the other in the orchard")
	_expect(Sluice.FEET.x > (hollow + ExplorationWorld.WORLD_SIZE.x) / 2.0, "the way ends far in the Hollow")


## Whoever is sent to a creature finds it by what is seen there: the words of the line name
## something that stands near where it lives, and a color that its picture has.
func _test_landmarks() -> void:
	var floor := Rect2(SceneryLayout.FLOOR, WorldScenery.FLOOR_REGION.size)
	var pool := Rect2(Pool.ORIGIN, Vector2.ONE * Pool.SIZE)
	# From the stones by the hedge to the birch, and down to the mushroom ring and the hedge below it.
	var pasture := FarmsLayout.area(Rect2(1040, 520, 200, 280))
	var landmarks := {
		&"mossling": ["signpost", Rect2(FernwoodSign.POST, Vector2.ZERO)],
		&"srmimilghel": ["clearing", floor],
		&"cindervole": ["west of the pool", pool],
		&"gloamoth": ["north of the pool", pool],
		&"lambcap": ["farm pasture", pasture],
	}
	var lines := StoryGuide.FRIEND_LINES.duplicate()
	lines[&"brackenewt"] = StoryGuide.LINES[StoryGuide.POOL]
	landmarks[&"brackenewt"] = ["pool", pool]
	_expect(StoryGuide.LINES[StoryGuide.FIRST_FRIEND] == lines[&"mossling"], "the first friend is found in the same way")
	for species: StringName in lines:
		_expect(landmarks.has(species), "%s: this test knows what stands there" % species)
		var landmark: Array = landmarks.get(species, ["", Rect2()])
		var line: String = lines[species]
		_expect(line.contains(landmark[0]), "%s: the line names the %s: %s" % [species, landmark[0], line])
		var spawn := ContentCatalog.spawn(species)
		var near: Rect2 = landmark[1].grow(NEAR_LANDMARK)
		_expect(near.has_point(spawn.position), "%s lives near the %s" % [species, landmark[0]])
		var color := _color_of(ContentCatalog.creature(species).battle_texture)
		for word: String in COLORS:
			if line.to_lower().contains(word):
				_expect(_looks(word, color), "%s looks %s in its picture: %s" % [species, word, color.to_html(false)])


func _looks(word: String, color: Color) -> bool:
	match word:
		"green":
			return color.h > 0.17 and color.h < 0.5 and color.s > 0.2
		"orange":
			return color.h > 0.02 and color.h < 0.12 and color.s > 0.35
		"pale":
			return color.v > 0.42 and color.s < 0.3
		"sooty":
			return color.v < 0.45 and color.s < 0.3
	return color.s < 0.2


## What color most of a picture has, from the pixels that are not see-through.
func _color_of(texture: Texture2D) -> Color:
	var image := texture.get_image()
	var sum := Color(0, 0, 0, 0)
	var count := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.5:
				sum += Color(pixel.r, pixel.g, pixel.b, 0)
				count += 1
	return Color(sum.r / count, sum.g / count, sum.b / count) if count > 0 else Color.BLACK


## The line at the top is for somebody who stands somewhere. At the farms it names what is
## there, or is quiet.
func _test_from_where_one_stands() -> void:
	var guide := StoryGuide
	var town := Vector2(700, 500)
	var pasture := FarmsLayout.at(Vector2(1100, 600))
	var named := {&"familiar_name": "Soot"}
	var alone := _party(1)
	_expect(guide.line_at(town, alone, _state(named)) == guide.LINES[guide.FIRST_FRIEND], "in the town the first friend is the one in the east")
	_expect(guide.line_at(pasture, alone, _state(named)) == guide.FRIEND_LINES[&"lambcap"], "on the pasture it is the one who lives there")
	_expect(ExplorationWorld.is_at_farms(ContentCatalog.spawn(FarmsLayout.FRIEND).position), "who does live there")
	var two := _party(2)
	_expect(guide.line_at(town, two, _state(named)) == guide.LINES[guide.POOL], "the pool")
	_expect(guide.line_at(pasture, two, _state(named)).is_empty(), "is not spoken of at the farms")
	_expect(guide.line(two, _state(named), pasture) == guide.LINES[guide.POOL], "but whoever asks there hears it")
	two[0].current_hp = 0
	_expect(guide.step(two, _state(named), town) == guide.TWO_FIT, "the tired go to the clinic")
	_expect(guide.step(two, _state(named), pasture) == guide.HAY, "or into the hay")
	_expect(guide.step(alone, _state(_with(named, {&"befriended_mossling": true})), pasture) == guide.TWO_FIT, "which is no help to one who is alone and well")
	# Every step that has to be done at the farms is spoken of there, and no other.
	for step: StringName in guide.LINES:
		var is_there: bool = guide.LINES[step].contains("at the farms") or step == guide.HAY
		_expect(guide.AT_THE_FARMS.has(step) == is_there, "%s: %s" % [step, guide.LINES[step]])


## Friends and practice come before the rival and the guardian, until the party can
## do it. That is told from the party and never from a level.
func _test_ready_or_not(glowing: Dictionary, past_rival: Dictionary) -> void:
	var guide := StoryGuide
	for facts: Dictionary in [glowing, past_rival]:
		var there := guide.HOLLOW if facts == past_rival else guide.RIVAL
		_expect_step("two weak ones before " + there, _party(2), facts, guide.MORE_FRIENDS)
		_expect_step("five weak ones before " + there, _party(5, 3), facts, guide.PRACTICE)
		_expect_step("two strong ones before " + there, _party(2, 16), facts, there)
		var hurt := _party(2, 16)
		for creature in hurt:
			creature.current_hp = 1
		_expect_step("two strong ones, hurt, before " + there, hurt, facts, guide.REST)
	var all_friends := glowing.duplicate()
	for spawn in ContentCatalog.spawns():
		all_friends[spawn.fact()] = true
	_expect_step("nobody left to befriend", _party(2), all_friends, guide.PRACTICE)
	# Nobody is sent to somebody who comes only at night or in the rain.
	var always_there := glowing.duplicate()
	var comes_and_goes := 0
	for spawn in ContentCatalog.spawns():
		if spawn.comes == SpawnDefinition.Comes.ALWAYS:
			always_there[spawn.fact()] = true
		else:
			comes_and_goes += 1
	_expect(comes_and_goes > 0, "some come only now and then")
	_expect_step("only those are left", _party(2), always_there, guide.PRACTICE)

	# The nearest first, and then the next one.
	var weak := _party(2)
	_expect(guide.line(weak, _state(glowing)) == guide.FRIEND_LINES[&"mossling"], "Mossling is the nearest")
	var one_more := _with(glowing, {&"befriended_mossling": true})
	_expect(guide.line(weak, _state(one_more)) == guide.FRIEND_LINES[&"cindervole"], "then Cindervole")

	# After a defeat the same party is not sent there again, but a stronger one is.
	var corin := ContentCatalog.encounter(&"corin_vale")
	var level := 4
	while guide.step(_party(3, level), _state(glowing)) != guide.RIVAL:
		level += 1
	var party := _party(3, level)
	var after := _state(glowing)
	Readiness.note_defeat(after, corin, Readiness.margin(party, corin.create_party(party.size())))
	_expect(guide.step(party, after) != guide.RIVAL, "not at once again: %s" % guide.step(party, after))
	_expect(guide.step(_party(3, 20), after) == guide.RIVAL, "but when it has grown")


func _party(size: int, level := 4) -> Array[CreatureInstance]:
	var party: Array[CreatureInstance] = []
	for index in size:
		party.append(CreatureInstance.new(ContentCatalog.creature([&"mossling", &"brackenewt"][index % 2]), level))
	return party


func _with(facts: Dictionary, more: Dictionary) -> Dictionary:
	return facts.merged(more)


func _state(facts: Dictionary) -> WorldState:
	var state := WorldState.new()
	for key: StringName in facts:
		state.set_fact(key, facts[key])
	return state


func _expect_step(label: String, party: Array[CreatureInstance], facts: Dictionary, step: StringName) -> void:
	var found := StoryGuide.step(party, _state(facts))
	_expect(found == step, "%s: %s, not %s" % [label, step, found])


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
