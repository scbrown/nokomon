extends WorldFeature
## Who lives and works at the farms. What they say changes with the water, with who
## travels along, and with what becomes of the old path. Where they are at this hour says
## PeopleDay.

const REACH := 62.0
const WATER := "water"
## By the picture of the person: the name over the words, and the words. Those for a
## decision replace the last line.
const PEOPLE: Dictionary[String, Dictionary] = {
	"farmer": {
		"name": "Farmer",
		"lines": [
			"You came by the road? Good. Whoever is tired may sleep in the hay. That was always so here.",
			"There is an old path under my barley. I knew it when I sowed. We were three more at the table that year.",
			"That field is half of the bread in Brassleaf. If somebody opens the path, I can never sow there again.",
		],
		WATER: {
			WaterDecision.UNDECIDED: "The ditch has a hand of water left in it. And the mill up the road grinds when the wind likes, not when we do.",
			WaterDecision.TOWN: "Brassleaf grinds again, so the barley is worth the drive. My ditch is as low as ever, though.",
			WaterDecision.POOL: "They hoped for the mill in Brassleaf. But there are frogs in the ditch again, and I slept badly and was glad.",
		},
	},
	"farmhand": {
		"name": "Farmhand",
		"lines": [
			"See the bird on the plough? It is not hurt. It only wants you to follow it. Stand still, and it forgets to pretend.",
			"I count the sheep at dusk. There is always one too many, and nobody will say which.",
		],
	},
	"orchardist": {
		"name": "Orchard keeper",
		"lines": [
			"We leave the last row of apples lying. My grandmother did, and hers. It was for the ones with antlers.",
			"Since the line was built they come as far as the bank and turn round. I still leave the apples.",
			"South of here is grass all winter. In the north there is snow by November, and each year fewer come down to try.",
		],
	},
}
## In place of the words about the water once the ditch runs, and after the decision as one more line.
const DITCH_RUNS := "Somebody has moved the stone out of my ditch. My father meant to do that. The barley drinks, and the frogs do not let me sleep."
## Once it travels along, the farmhand misses it.
const BIRD_GONE: PackedStringArray = [
	"So the bird went with you. The plough is quiet now. I had got used to being led about.",
	"I count the sheep at dusk. There is always one too many, and nobody will say which.",
]
## What it did to each of them. Whoever has none here has gone.
const AFTER: Dictionary[String, Dictionary] = {
	"farmer": {
		PathDecision.THROUGH: [
			"There was barley here up to your shoulder. Now I look out at night, and there are antlers in it.",
			"The three who came for the harvest have gone down the line for work. It is a long table for one.",
			"I do not say that you were wrong. I say that it is a long table.",
		],
		PathDecision.AROUND: [
			"The barley stands. All of us are at the table this winter, and Brassleaf has bread.",
			"I was up on the hill road on Sunday. A small one lay beside it. I have told nobody here.",
		],
		PathDecision.LANE: [
			"Two narrow fields now, and I turn the plough four times where I turned it once. It feeds us. It is less for Brassleaf.",
			"Every night I walk the ropes with a lamp. I have not slept through since. But I have seen them close by.",
		],
	},
	"farmhand": {
		PathDecision.AROUND: [
			"One cloth on every stake, up to the hill road. It felt like asking old people to get up from a bench.",
			"I go up there and look at the knots. That is what I say at supper, that I look at the knots.",
		],
		PathDecision.LANE: [
			"My back says that a lane is a foolish idea. My feet go down there every evening to look.",
			"The orchard keeper nods to me again. Only nods. I do not ask for more.",
		],
	},
	"orchardist": {
		PathDecision.THROUGH: [
			"I laid out the apples, as always. In the morning there were none. I counted the prints until my tea was cold.",
			"The farmer does not greet me across the wall any more. I would not either.",
		],
		PathDecision.AROUND: [
			"I have picked the last row. The apples go to Brassleaf. They are good apples.",
			"My grandmother would have waited one more year. But I saw them turn at the cloth, and they did not look back.",
		],
		PathDecision.LANE: [
			"The three oldest trees I had. My grandmother planted the one in the middle. They hold up the arch now.",
			"They pass at night and do not stop. There is nothing here to stop for any more.",
		],
	},
}
## What the farmer says first at the door: when it rains, and in the evening and at night.
const AT_THE_DOOR: Array[String] = [
	"The barley likes it. I like it better from in here.",
	"It is open. It is always open here. Come as far as the lamp.",
]
## In the rain, once nothing is sown there any more.
const RAIN_ON_NO_FIELD := "It rains on nothing of mine out there now. Come in all the same."
## Who has heard them out knows one side.
const HEARD: Dictionary[String, StringName] = {
	"farmer": PathDecision.FARMER_HEARD, "orchardist": PathDecision.KEEPER_HEARD,
}
const IDEA: PackedStringArray = [
	"Everybody asks me: the path or the field? Nobody asks me how wide a path is. A lane would do, with stakes on both sides.",
	"Props for an arch, good stone for its feet, and stakes. Nothing of that is mine to give. You would have to ask, and to carry.",
]
const IDEA_AGAIN := "Props can only come from the orchard. Stone lies by the orchard wall. Stakes are on the old cart, south of the hedge."
const IDEA_READY := "You have really got it all together. Then it is up to you, down at the gate."
const PROPS_WORDS: PackedStringArray = [
	"Props for an arch? They would have to be old and straight. I have three trees like that. You know which row they stand in.",
	"If they stand, there are apples for whoever comes. If they fall, somebody can come. I see that. I do not have to like it.",
]
const PROPS_QUESTION := "Ask for the three old trees?"
const PROPS_ANSWERS: PackedStringArray = ["Let them stand", "Ask for the trees"]
const PROPS_GIVEN: PackedStringArray = ["Then I will tie a cloth around each. They stand until you have made up your mind. Do not ask me twice."]
## See Remembrance. The first answer changes nothing.
const BED_QUESTION := "A lamp stands on the stairs. Sleep under the roof until morning?"
const BED_ANSWERS: PackedStringArray = ["Not tonight", "Sleep here"]

var _folk: Folk
var _is_lit := false
var _scenery: FarmScenery


func setup() -> void:
	y_sort_enabled = true
	_folk = Folk.new(world, session.clock, PEOPLE.keys())
	marks_in = Folk.reached_in(PEOPLE.keys(), REACH)
	add_child(_folk)
	session.world_state.changed.connect(func(key: StringName) -> void:
		if key == PathDecision.FACT:
			_show_who_is_left()
	)
	_show_who_is_left()


func _process(_delta: float) -> void:
	var is_lit := PeopleDay.FARMHOUSE in PeopleDay.lit_homes(session.clock, session.world_state)
	# After an answer the farms are drawn anew.
	var scenery: FarmScenery = world.get_node("Farms").scenery
	if is_lit != _is_lit or scenery != _scenery:
		_is_lit = is_lit
		_scenery = scenery
		scenery.light_windows(is_lit)


func is_here(id: String) -> bool:
	var goes := PathDecision.made(session.world_state)
	return goes == PathDecision.UNDECIDED or AFTER[id].has(goes)


## Where one finds somebody now, be it in the open or behind a door.
func place_of(id: StringName) -> Vector2:
	return _folk.step_of(id).place


func _show_who_is_left() -> void:
	for id in PEOPLE:
		_folk.set_here(id, is_here(id))


func mark_over(player_position: Vector2) -> Vector2:
	return _folk.mark_over(player_position, REACH)


## Each of the people answers for themselves.
func answerer(player_position: Vector2) -> StringName:
	return _folk.nearest(player_position, REACH)


func interact(player_position: Vector2) -> bool:
	var id := _folk.nearest(player_position, REACH)
	if id.is_empty():
		return false
	_folk.look_at_place(id, player_position)
	if not world.get_node("Remembrance").keeps_silent(id):
		_talk(id)
	return true


## Only from behind a door.
func greeting(id: StringName) -> PackedStringArray:
	if not _folk.step_of(id).is_inside():
		return []
	if not session.clock.is_raining():
		return [AT_THE_DOOR[1]]
	return [RAIN_ON_NO_FIELD if PathDecision.made(session.world_state) == PathDecision.THROUGH else AT_THE_DOOR[0]]


func _talk(id: String) -> void:
	var facts := session.world_state
	var is_open := PathDecision.is_open(facts)
	await dialogue.say(PEOPLE[id].name, greeting(id) + world.get_node("Remembrance").words_for(id) + lines_of(id))
	if id == "farmer" and _has_bed_now():
		if await dialogue.choose(BED_QUESTION, BED_ANSWERS) == 1:
			world.get_node("Farms").sleep_until_morning()
		return
	if HEARD.has(id) and not facts.get_fact(HEARD[id]) and PathDecision.made(facts) == PathDecision.UNDECIDED:
		facts.set_fact(HEARD[id], true)
		session.save()
	if id == "farmhand" and is_open and not facts.get_fact(PathDecision.LANE_IDEA):
		facts.set_fact(PathDecision.LANE_IDEA, true)
		session.save()
	if id == "orchardist" and _may_ask_for_props():
		if await dialogue.choose(PROPS_QUESTION, PROPS_ANSWERS) == 0:
			return
		facts.set_fact(PathDecision.PROPS, true)
		session.save()
		dialogue.say(PEOPLE[id].name, PROPS_GIVEN)


## Whoever is welcome in the farmhouse may stay there overnight.
func _has_bed_now() -> bool:
	var is_late := session.clock.part() != WorldClock.Part.MORNING
	return is_late and _folk.step_of(&"farmer").is_inside() and world.get_node("Remembrance").has_bed()


func _may_ask_for_props() -> bool:
	var facts := session.world_state
	return PathDecision.is_open(facts) and facts.get_fact(PathDecision.LANE_IDEA) and not facts.get_fact(PathDecision.PROPS)


func lines_of(id: String) -> PackedStringArray:
	var facts := session.world_state
	var goes := PathDecision.made(facts)
	var has_ditch: bool = id == "farmer" and facts.get_fact(&"farms_ditch_open")
	if goes != PathDecision.UNDECIDED:
		var after := PackedStringArray(AFTER[id].get(goes, []))
		if has_ditch:
			after.append(DITCH_RUNS)
		return after
	if id == "farmhand" and PathDecision.is_open(facts):
		if PathDecision.has_lane_parts(facts):
			return [IDEA_READY]
		return [IDEA_AGAIN] if facts.get_fact(PathDecision.LANE_IDEA) else IDEA
	if id == "orchardist" and _may_ask_for_props():
		return PROPS_WORDS
	if id == "farmhand" and session.world_state.get_fact(&"befriended_galewit"):
		return BIRD_GONE
	var lines := PackedStringArray(PEOPLE[id].lines)
	if PEOPLE[id].has(WATER):
		lines.append(DITCH_RUNS if has_ditch else PEOPLE[id][WATER][WaterDecision.made(session.world_state)])
	return lines
