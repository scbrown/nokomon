extends WorldFeature
## The slag heap at the farm ditch, the two waters below it, and Hodmadross. The great
## snail drinks what runs out of the heap, so the puddle where it sits is clear. The pond
## on the other side of the ditch is foul, and the people keep the snail away from it with
## a line of lime. Whoever scuffs a gap into the line can watch the pond come back.
##
## If the snail goes along with the player, nobody drinks here, and both waters turn again.
## A friend can come back and drink. The rules are in SlagWater and SlowDrinkerBehavior.
##
## Nobody is sent here: neither the guide nor anybody at the farms knows of it.

const SPAWN := &"hodmadross"
## All places are in source pixels from the corner of the farms.
const BOARD := Vector2(682, 534)
const HEAP := Vector2(719, 558)
const PUDDLE := Vector2(682, 620)
const POND := Vector2(766, 620)
const LIME_CORNER := Vector2(727, 556)
const GAP := Vector2(735, 594)
## From the puddle over the boards to the pond.
const WAY: Array[Vector2] = [Vector2(682, 606), Vector2(704, 594), Vector2(740, 594), Vector2(755, 606)]
## The reeds stand on the side of the ditch.
const REEDS := {PUDDLE: Vector2(26, -2), POND: Vector2(-26, -2)}
## So much of a water is too deep to stand in, from its middle.
const DEEP := Rect2(-22, -7, 44, 18)

const BOARD_REACH := 66.0
const HEAP_REACH := 84.0
const GAP_REACH := 60.0
const SNAIL_REACH := 72.0
const WATER_REACH := 108.0
const STATES: Dictionary[SlagWater.Kind, String] = {
	SlagWater.Kind.FOUL: "foul", SlagWater.Kind.CLEARING: "clearing", SlagWater.Kind.CLEAR: "clear",
}
## Whoever is farther away is told nothing.
const EARSHOT := 600.0
## So near it can be watched.
const SIGHT := 300.0
const LINE_SECONDS := 3.0
## What it leaves behind: wet ground, and here and there a blade.
const TRAIL := Color("#a9b45f")
const TRAIL_BLADE := Color("#6f9d55")
const TRAIL_STEP := 9.0

const BOARD_LINES: PackedStringArray = [
	"\"GOOSE POND. 28 June: a skin of colors on the water. 3 July: a great snail sits in it. So that is why.\"",
	"\"4 July: carried the snail over the ditch, to the puddle under the slag. There it can spoil nothing.\"",
	"\"12 July: the pond is worse. Two geese dead. Strewed lime, so that the snail cannot come back.\"",
]
const BOARD_CLEARED: PackedStringArray = [
	"Everything on the board is struck through, down to the last line.",
	"\"Somebody has scuffed the lime. The snail sits in the pond again, and I can see the bottom. I watched it drink. No more lime.\"",
]
const BOARD_GONE: PackedStringArray = [
	"Everything on the board is struck through, down to the last line.",
	"\"The snail has gone, and the pond is clear. The geese are back on it.\"",
]
const BOARD_TURNS: PackedStringArray = [
	"Everything on the board is struck through, down to the last line.",
	"\"The skin is back, and no snail sits in it. So it never was the snail.\"",
]
const BOARD_TENDED: PackedStringArray = [
	"Everything on the board is struck through, down to the last line.",
	"\"Somebody comes by with the snail and lets it drink. Whoever you are: the geese are well.\"",
]
const HEAP_LINES: PackedStringArray = [
	"Slag from the engines, tipped down here for years. Where it cooled fast it is glass.",
	"Two trickles come out from under it, one on each side of the ditch. Both have the same colors.",
]
const LIME_LINE := "Lime, a hand wide, strewn with care. No snail crosses that."
const LIME_ANSWERS: PackedStringArray = ["Leave it.", "Scuff a gap into it."]
const LIME_SCUFFED := "Two strokes with the side of your boot, and there is a gap as wide as a cartwheel."
const WATERS := {
	PUDDLE: {
		SlagWater.Kind.CLEAR: ["The trickle from the heap runs straight into this puddle. You can count the stones at the bottom.", "Two pond skaters, a lily, and reeds that have grown this summer."],
		SlagWater.Kind.CLEARING: ["Colors come in with the trickle, and stay. The lily has shut."],
		SlagWater.Kind.FOUL: ["A skin of colors lies on the puddle. The reeds are brown."],
	},
	POND: {
		SlagWater.Kind.FOUL: ["The trickle from the heap runs straight into this pond. A skin of colors lies on it, violet and blue.", "It smells of tar. Nothing moves, and the reeds are brown."],
		SlagWater.Kind.CLEARING: ["The skin has a hole in it, and the water in the hole is clear."],
		SlagWater.Kind.CLEAR: ["The trickle from the heap runs straight into this pond, and you can count the stones at the bottom."],
	},
}
const DRINK_QUESTION := "%s stretches both horns toward the water."
const DRINK_ANSWERS: PackedStringArray = ["Walk on.", "Let it drink."]
const HAS_DRUNK: PackedStringArray = [
	"It drinks here, and it drinks on the other side. You sit on the boards for a good while.",
	"The skin has gone from both waters, and at the rim of its shell there is a thin new line of glass.",
]

const SHUT := "Its shell is shut with a lid like bottle glass. The day is dry, and it waits."
const AT_PUDDLE: PackedStringArray = [
	"It has its mouth on the water, where the trickle comes in. Behind its mouth the colors are gone.",
	"Then it lifts both horns. They point over the ditch, to the other water.",
]
const ON_ITS_WAY := "It creeps on. The ground behind it is wet, and cleaner than before."
const DRINKS := "It drinks, and does not look up. Round its mouth there is a hole in the skin on the water."
const DONE: PackedStringArray = ["The skin is gone. A pond skater has found the way over already."]
const QUESTION := "It lifts its head from the clear water and turns both horns to you."
const ANSWERS: PackedStringArray = ["Leave it to its work.", "Ask it to come along."]
const STAYS := "It lowers its head and drinks on. There is always more."
const COMES: PackedStringArray = [
	"It looks at the pond, and at the heap. Then it draws one long wet line around your boots.",
	"Nobody will drink here while it is away.",
]
const NOTICES := "Its horns come up. It has felt the gap."
const CREEPS := "It sets out, and it takes its time."
const DRAWS_IN := "It draws in its horns. Quick steps are too much for it."
const FIRST_SIP := "Where it drinks, the skin tears open."
const LAST_SIP := "The pond is clear, down to the stones."

var _snail: VisibleCreature
var _rules: SlowDrinkerBehavior
var _lime: Sprite2D
var _waters: Dictionary[Vector2, Sprite2D] = {}
var _reeds: Dictionary[Vector2, Sprite2D] = {}
var _shown: Dictionary[Vector2, SlagWater.Kind] = {}
var _pictures: Dictionary[String, Texture2D] = {}
var _words := WorldWords.new()
var _trail: Array[Vector2] = []
var _wet_ground := Node2D.new()
var _last_state := CreatureBehavior.State.WANDER
var _busy := false


func setup() -> void:
	y_sort_enabled = true
	marks_in = FarmsLayout.AREA
	for picture: String in ["idle_0", "drinks", "asleep"]:
		_pictures[picture] = WorldArt.generated("hodmadross_" + picture)
	_lime = WorldArt.lay(self, WorldArt.generated("slag_lime"), FarmsLayout.at(LIME_CORNER))
	_lime.name = "Lime"
	_lime.z_index = WorldScenery.FLAT_Z
	for place: Vector2 in REEDS:
		var texture := WorldArt.generated("slag_pool_clear")
		_waters[place] = WorldArt.lay(self, texture, FarmsLayout.at(place - texture.get_size() / 2))
		_waters[place].z_index = WorldScenery.FLAT_Z
		_reeds[place] = WorldArt.stand(self, WorldArt.generated("slag_reeds_clear"), FarmsLayout.at(place + REEDS[place]))
	_waters[PUDDLE].name = "Puddle"
	_waters[POND].name = "Pond"
	for creature in world._creatures:
		if creature.spawn.id == SPAWN:
			_snail = creature
	# Touching it never starts an encounter.
	_snail.monitoring = false
	var places: Array[Vector2] = []
	for place in WAY:
		places.append(FarmsLayout.at(place))
	_rules = SlowDrinkerBehavior.new(_snail.spawn.home, String(SPAWN).hash(), places, SlagWater.Kind.CLEAR)
	_snail.behavior_rules = _rules
	var drunk: int = session.world_state.get_fact(SlagWater.DRUNK, 0)
	if drunk > 0:
		_rules.begin_at_end(drunk)
		_snail.position = places[-1] - Vector2(0, VisibleCreature.GROUND)
	_wet_ground.z_index = WorldScenery.FLAT_Z
	_wet_ground.draw.connect(_draw_trail)
	add_child(_wet_ground)
	add_child(_words)
	_show_waters()


func blocks(position_value: Vector2) -> bool:
	return FarmsLayout.is_in(position_value, Rect2(PUDDLE + DEEP.position, DEEP.size)) or FarmsLayout.is_in(position_value, Rect2(POND + DEEP.position, DEEP.size))


## What answers here: "board", "snail", "lime", "puddle", "pond", "heap", or "".
func _answers(from: Vector2) -> String:
	if _is_near(from, BOARD, BOARD_REACH):
		return "board"
	if not _is_friend() and from.distance_to(_snail.feet()) <= SNAIL_REACH:
		return "snail"
	if not session.world_state.get_fact(SlagWater.LIME_OPEN) and _is_near(from, GAP, GAP_REACH):
		return "lime"
	if _is_near(from, PUDDLE, WATER_REACH):
		return "puddle"
	if _is_near(from, POND, WATER_REACH):
		return "pond"
	return "heap" if _is_near(from, HEAP, HEAP_REACH) else ""


func mark_over(player_position: Vector2) -> Vector2:
	match _answers(player_position):
		"board":
			return WorldArt.over_height(FarmsLayout.at(BOARD), 32)
		"snail":
			return _snail.mark_place()
		"lime":
			return WorldArt.over_height(FarmsLayout.at(GAP), 8)
		"puddle":
			return WorldArt.over_height(FarmsLayout.at(PUDDLE), 12)
		"pond":
			return WorldArt.over_height(FarmsLayout.at(POND), 12)
		"heap":
			return WorldArt.over_height(FarmsLayout.at(HEAP), 46)
	return NOBODY


func interact(player_position: Vector2) -> bool:
	var what := _answers(player_position)
	match what:
		"board":
			dialogue.say("The board", _board_lines())
		"snail":
			_meet()
		"lime":
			_scuff()
		"puddle":
			_look_into("The puddle", PUDDLE)
		"pond":
			_look_into("The pond", POND)
		"heap":
			dialogue.say("The slag heap", HEAP_LINES)
	return not what.is_empty()


func _is_near(from: Vector2, inside: Vector2, reach: float) -> bool:
	return from.distance_to(FarmsLayout.at(inside)) <= reach


func _board_lines() -> PackedStringArray:
	var facts := session.world_state
	if _is_friend():
		if SlagWater.pond(facts, session.clock.day) != SlagWater.Kind.CLEAR:
			return BOARD_TURNS
		return BOARD_TENDED if facts.get_fact(SlagWater.TENDED) else BOARD_GONE
	return BOARD_CLEARED if SlagWater.pond(facts, session.clock.day) == SlagWater.Kind.CLEAR else BOARD_LINES


func _scuff() -> void:
	if await dialogue.choose(LIME_LINE, LIME_ANSWERS) != 1:
		return
	session.world_state.set_fact(SlagWater.LIME_OPEN, true)
	_show_waters()
	session.save()
	dialogue.say("", [LIME_SCUFFED])


## A friend can always come back and drink.
func _look_into(title: String, place: Vector2) -> void:
	var kind := _shown[place]
	var friend := _friend_here()
	if friend == null or kind == SlagWater.Kind.CLEAR:
		dialogue.say(title, WATERS[place][kind])
		return
	if await dialogue.choose(DRINK_QUESTION % friend.nickname, DRINK_ANSWERS) != 1:
		return
	session.world_state.set_fact(SlagWater.LAST_DRINK, session.clock.day)
	session.world_state.set_fact(SlagWater.TENDED, true)
	_show_waters()
	session.save()
	dialogue.say(friend.nickname, HAS_DRUNK)


func _friend_here() -> CreatureInstance:
	for creature in session.party:
		if creature.definition.id == SPAWN:
			return creature
	return null


func _meet() -> void:
	var title := _species().species_name
	if _rules.state == CreatureBehavior.State.SLEEP:
		dialogue.say(title, [SHUT])
	elif not _rules.has_arrived():
		dialogue.say(title, [ON_ITS_WAY] if _rules.is_open else AT_PUDDLE)
	elif _rules.drunk < _rules.enough:
		dialogue.say(title, [DRINKS])
	else:
		_ask()


func _ask() -> void:
	if await dialogue.choose(QUESTION, ANSWERS) != 1:
		dialogue.say(_species().species_name, [STAYS])
		return
	_busy = true
	_words.be_quiet()
	var species := _species()
	await dialogue.say(species.species_name, COMES)
	var given: String = await dialogue.ask("%s comes along. What will you call it?" % species.species_name, species.species_name)
	var friend := CreatureInstance.new(species, _snail.level, given)
	session.journal.note_met(SPAWN, "helped")
	var in_party := session.add_friend(friend)
	session.world_state.set_fact(SlagWater.LAST_DRINK, session.clock.day)
	session.world_state.set_fact(_snail.spawn.fact(), true)
	_snail.leave(0.0)
	_trail.clear()
	_wet_ground.queue_redraw()
	# This saves the EXP and the new friend together.
	await world.reward_friendship(friend)
	await dialogue.say(given, [
		"%s joins your party." % given if in_party
		else "Your party is full, so %s goes ahead to the sanctuary behind the clinic." % given
	])
	_busy = false


func _physics_process(delta: float) -> void:
	_show_waters()
	if _busy or _is_friend() or not world.player.input_enabled:
		return
	_words.pass_time(delta)
	_rules.is_open = session.world_state.get_fact(SlagWater.LIME_OPEN)
	_rules.is_wet = session.clock.wetness() > 0.0
	_note_drinking()
	_tell()
	_show_snail()


func _note_drinking() -> void:
	if _rules.drunk <= int(session.world_state.get_fact(SlagWater.DRUNK, 0)):
		return
	session.world_state.set_fact(SlagWater.DRUNK, _rules.drunk)
	_show_waters()
	session.save()
	_say(LAST_SIP if _rules.drunk >= _rules.enough else FIRST_SIP)


## Said once each time that it begins with something else.
func _tell() -> void:
	var state := _rules.state
	if state == _last_state:
		return
	if state == CreatureBehavior.State.NOTICE and _last_state != CreatureBehavior.State.FLEE:
		_say(NOTICES)
	elif state == CreatureBehavior.State.APPROACH and _last_state == CreatureBehavior.State.NOTICE:
		_say(CREEPS)
	elif state == CreatureBehavior.State.APPROACH:
		# It creeps on, so the words about its fright are over.
		_words.end_soon()
	elif state == CreatureBehavior.State.FLEE and _rules.is_open and not _rules.has_arrived():
		_say(DRAWS_IN)
	_last_state = state


## Only for somebody who is there.
func _say(line: String) -> void:
	if _snail.feet().distance_to(world.player.position) <= EARSHOT:
		_words.say(line, world.player.position, LINE_SECONDS)


func _show_snail() -> void:
	var state := _rules.state
	if state == CreatureBehavior.State.APPROACH:
		var feet := _snail.feet()
		if _trail.is_empty() or _trail[-1].distance_to(feet) >= TRAIL_STEP:
			_trail.append(feet.snappedf(ExplorationWorld.PIXEL))
			_wet_ground.queue_redraw()
	if state == CreatureBehavior.State.SLEEP:
		return
	if session.clock.part() == WorldClock.Part.MORNING and _rules.is_wet and _snail.feet().distance_to(world.player.position) <= SIGHT:
		session.journal.note_hour(SPAWN, "roused")
	var picture := "idle_0"
	if state == CreatureBehavior.State.FLEE:
		picture = "asleep"
	elif _rules.is_drinking():
		picture = "drinks"
		# Over the middle of the pond its head is clear of the reeds.
		_snail._pose(_rules.has_arrived(), Vector2i.ZERO, 0)
	if _snail.creature_texture != _pictures[picture] and _snail._awake_texture == null:
		_snail.creature_texture = _pictures[picture]
		_snail.queue_redraw()


## Facts and the day say how the waters are, so this is right after loading as well.
func _show_waters() -> void:
	var facts := session.world_state
	var lime := "slag_lime_open" if facts.get_fact(SlagWater.LIME_OPEN) else "slag_lime"
	_lime.texture = WorldArt.generated(lime)
	var now: Dictionary[Vector2, SlagWater.Kind] = {
		PUDDLE: SlagWater.puddle(facts, session.clock.day), POND: SlagWater.pond(facts, session.clock.day),
	}
	for place in now:
		if _shown.get(place, -1) == now[place]:
			continue
		_shown[place] = now[place]
		_waters[place].texture = WorldArt.generated("slag_pool_" + STATES[now[place]])
		_reeds[place].texture = WorldArt.generated("slag_reeds_" + STATES[now[place]])


func _draw_trail() -> void:
	var pixel := float(ExplorationWorld.PIXEL)
	for index in _trail.size():
		var place := _trail[index]
		_wet_ground.draw_rect(Rect2(place - Vector2(2, 1) * pixel, Vector2(4, 1) * pixel), TRAIL)
		if index % 4 == 1:
			_wet_ground.draw_rect(Rect2(place + Vector2(-1 if index % 8 == 1 else 1, -3) * pixel, Vector2(1, 3) * pixel), TRAIL_BLADE)


func _is_friend() -> bool:
	return session.world_state.get_fact(SlagWater.BEFRIENDED)


func _species() -> CreatureDefinition:
	return ContentCatalog.creature(SPAWN)
