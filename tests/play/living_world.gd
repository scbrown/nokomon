extends RefCounted
## Steps of the story for what lives beside it: the milliner, the ground after many battles,
## who comes back to the pool, the people at dusk, the birds on the railway bank and the
## line over it, the snail at the slag, the herd in Fernwood, what lies in the way until two lean on
## it, the turns with Antlermoth, and what is heard of all of it. story.gd says when each of
## them is played.

const Milliner := preload("res://src/world/features/milliner.gd")
const Slag := preload("res://src/world/features/slag.gd")
const Farms := preload("res://src/world/features/farms.gd")
const Town := preload("res://src/world/features/town_water.gd")
const BreadStall := preload("res://src/world/features/bread_stall.gd")
const Life := preload("res://src/world/features/habitats.gd")
const AirLesson := preload("res://src/world/features/air_lesson.gd")
const Boulder := preload("res://src/world/features/boulder.gd")
const NurseLog := preload("res://src/world/features/nurse_log.gd")
const Guardian := preload("res://src/world/features/guardian.gd")

const PIECE := &"railway_spectacles"
const SNAIL_NAME := "Quill"
## A longer night is slept away.
const SHORT_WAIT := 60.0
## Seconds of play that the lesson on the railway bank takes at most, falls included.
const LESSON_SECONDS := 60.0
## Below the birds on the railway bank, where the familiar climbs up to them.
const BY_THE_BIRDS := Vector2(352, 474)
## Between the two waters, clear of the way of the snail.
const BY_THE_BOARDS := Vector2(712, 650)
## In the glade north of the lower path in Fernwood, farther from it than the herd is shy,
## and not on the moss, where somebody else would come.
const BY_THE_LOWER_PATH := Vector2(1338, 750)
## Whoever is so near along the path is well inside the picture.
const IN_FULL_VIEW := 420.0
const IN_THE_GLADE := Vector2(1080, 234)
## Before Antlermoth, a little nearer than it takes to be heard.
const BY_THE_GUARDIAN := Vector2(2436, 440)
## What everybody hears who plays the whole story.
const ALWAYS_HEARD: Array[String] = [
	"places/town", "places/fernwood", "places/pool_full", "places/clinic", "places/hollow",
	"places/farmland", "places/night_town", "places/rain_light", "music/ending",
]

## The Story, for its shorthand. It holds this, so this must not hold it as well.
var story: RefCounted:
	get:
		return _story.get_ref()
var player: Node
## Every sound that has begun, by its name.
var heard: Dictionary[String, bool] = {}
var _story: WeakRef


func _init(whole_story: RefCounted) -> void:
	_story = weakref(whole_story)
	player = whole_story.player
	# Nothing sounds without its node, and in a test there may be none.
	if Sound._node != null:
		Sound._node.began.connect(_note_sound)


func _note_sound(sound: String) -> void:
	heard[sound] = true


# --- The milliner ---


func give_to_milliner() -> String:
	var hands = player.hands
	var find: Dictionary = Milliner.FINDS[&"bottle_glass"]
	if not await hands.walk_to(find.place + Vector2(52, 28), 12.0):
		return "cannot get to the end of the rails"
	await player.take("the-bottles")
	if not await hands.use(find.place, Milliner.FIND_REACH):
		return "the bottles do not answer"
	await hands.finish_talking()
	if not Millinery.is_gathered(hands.main.session, &"bottle_glass"):
		return "the bottles are not in the satchel"
	hands.answers = [Milliner.WORDS[PIECE].offer]
	if not await hands.use(Milliner.FEET, Milliner.REACH):
		return "the milliner does not answer"
	await player.take("the-milliner")
	await _go_through_lines()
	await player.take("what-to-give")
	await hands.finish_talking()
	return "" if Millinery.making(hands.main.session) == PIECE else "nothing is being made"


func fetch_from_milliner() -> String:
	var hands = player.hands
	var session: GameSession = hands.main.session
	if not Millinery.is_ready(session):
		return "it is not ready on day %d" % session.clock.day
	if not await hands.walk_to(Milliner.FEET + Vector2(20, 60), 12.0):
		return "cannot get to the milliner"
	await hands.wait(1.0)
	await player.take("ready")
	if not await hands.use(Milliner.FEET, Milliner.REACH):
		return "the milliner does not answer"
	await _go_through_lines()
	# Whoever is disappointed says nothing at first, see Remembrance.
	if hands.is_free() and await hands.use(Milliner.FEET, Milliner.REACH):
		await _go_through_lines()
	if hands.screen() != &"party":
		return "nobody asks who wears it"
	await player.look_for_cut_text()
	await player.take("who-wears-it")
	var friend: CreatureInstance = story._party()[-1]
	if not await hands.push(hands.main.party_screen._cards[story._party().find(friend)]):
		return "cannot choose who wears it"
	if not await hands.until(hands.is_free, 2.0):
		return "the way back to the world is closed"
	if session.wearer_of(PIECE) != friend:
		return "nobody wears it"
	story.remark = "%s wears it" % friend.nickname
	if not await story._choose_friend(friend) or not await story._push("OUTFIT"):
		return "cannot look at it"
	await player.take("worn")
	return "" if await story._close_menus() else "the way back to the world is closed"


## Read until something else than a line is open.
func _go_through_lines() -> void:
	while player.hands.screen() in [&"line", &"busy"] and not player.hands.is_late():
		if player.hands.screen() == &"line":
			await player.hands.answer()
		else:
			await player.hands.frame()


# --- What the habitats remember ---


## Three battles in one place on one day leave a patch of trampled ground.
func see_trampled_ground() -> String:
	var hands = player.hands
	var session: GameSession = hands.main.session
	var found := &""
	for habitat: StringName in Life.PATCHES:
		if Habitats.patches_in(session, habitat) > 0 and (found.is_empty() or habitat == Habitats.FERNWOOD):
			found = habitat
	if found.is_empty():
		return "nothing is trampled after %s" % _beaten()
	# Beside it, so that it can be seen, or below it where there is no room.
	var beside: Vector2 = Life.PATCHES[found][0]
	if not await hands.walk_to(beside + Vector2(84, 54), 12.0) and not await hands.walk_to(beside + Vector2(0, 60), 24.0):
		return "cannot get to the trampled ground"
	await hands.wait(1.0)
	await player.take()
	story.remark = "%s: %d patches, %d small ones; %s" % [
		found, Habitats.patches_in(session, found), Habitats.small_ones_in(session, found), _beaten()
	]
	return "" if "trampled" in PlaceNotes.notes(session, found) else "the journal does not have it"


func _beaten() -> String:
	var session: GameSession = player.hands.main.session
	return "day %d, beaten: %s" % [session.clock.day, ", ".join(Habitats.ALL.map(func(habitat: StringName) -> String:
		return "%s %d" % [habitat, Habitats.beaten_in(session, habitat)]))]


## From the morning after the last snag there are frogs, kingcups and cress.
func see_who_came_back() -> String:
	var hands = player.hands
	var session: GameSession = hands.main.session
	if not Habitats.has_settled(session, Habitats.POOL):
		return "no night has gone by since the pool was cleared"
	if not await hands.walk_to(Vector2(1590, 850), 24.0):
		return "cannot get to the pool"
	await hands.wait(1.0)
	await player.take()
	var noted := PlaceNotes.notes(session, Habitats.POOL)
	if not "kingcups" in noted:
		return "the journal does not have the kingcups: %s" % noted
	return await _look_at_stall(["cress in bunches"])


## The stall has what the places give now.
func _look_at_stall(wanted: Array) -> String:
	var hands = player.hands
	if not await hands.use(BreadStall.FEET, BreadStall.REACH):
		return "the bread stall says nothing"
	await player.take("stall")
	var words: String = await _words_to_the_end()
	for part: String in wanted:
		if not part in words:
			return "the stall says nothing of %s: %s" % [part, words]
	return ""


func _words_to_the_end() -> String:
	var hands = player.hands
	var words := ""
	while hands.screen() == &"line" and not hands.is_late():
		words += hands.visible_words()
		await hands.answer()
	return words


# --- The people at dusk ---


## They go in one after another, answer a knock, and their windows are lit.
func watch_them_go_home() -> String:
	var hands = player.hands
	var clock: WorldClock = hands.main.session.clock
	var town: Node = hands.world.get_node("TownWater")
	if not await hands.walk_to(Vector2(470, 470), 24.0):
		return "cannot get into the town"
	var is_on_the_way := func() -> bool: return town._folk.step_of(&"child").is_walking()
	if not await _wait_there(is_on_the_way, 900.0):
		return "the child does not go home"
	await hands.wait(1.0)
	await player.take("on-the-way")
	if not await hands.until(func() -> bool: return town._folk.step_of(&"child").is_inside(), 60.0):
		return "the child does not get home"
	var door: Vector2 = town.place_of(&"child")
	if not await hands.walk_to(door + Vector2(190, 50), 12.0):
		return "cannot get to the red house"
	await hands.wait(1.0)
	await player.take("a-light-in-the-window")
	if not PeopleDay.RED in PeopleDay.lit_homes(clock, hands.main.session.world_state):
		return "no window is lit"
	if not await story._use_person(town, &"child", Town.REACH):
		return "nobody answers a knock"
	await player.take("a-knock")
	var words := await _words_to_the_end()
	story.remark = "home at %d s of day %d%s" % [clock.seconds, clock.day, ", out of the rain" if clock.is_raining() else ""]
	if not Town.AT_THE_DOOR.child.any(func(line: String) -> bool: return line in words):
		return "no word at the door: %s" % words
	# The mill keeper is the last to go, and by then the first shower is over.
	if clock.seconds > PeopleDay.PEOPLE.mill_keeper.evening:
		return ""
	if not await hands.walk_to(Vector2(640, 470), 24.0):
		return "cannot get back into the town"
	if not await _wait_there(func() -> bool: return clock.seconds > PeopleDay.PEOPLE.mill_keeper.evening and town._folk.step_of(&"mill_keeper").is_walking(), 200.0):
		return "the mill keeper does not go home"
	await hands.wait(1.5)
	await player.take("the-last-one")
	return ""


# --- The birds on the bank ---


## Once too early, as somebody does who has not seen it before, and then with the gust.
func learn_to_glide() -> String:
	var hands = player.hands
	var clock: WorldClock = hands.main.session.clock
	# Light enough for the whole lesson: the birds go to sleep at night.
	var is_day := func() -> bool:
		return RisingAir.is_bird_time(clock) and (clock.part() != WorldClock.Part.EVENING or WorldClock.NIGHT_STARTS - clock.seconds > LESSON_SECONDS)
	var gap: GapFeature = hands.world.get_node("BankGap")
	if not await hands.use(gap.rods[1], GapFeature.REACH):
		return "the rod says nothing"
	await player.take("a-rod")
	await hands.finish_talking()
	if not is_day.call() and (RisingAir.is_bird_time(clock) or WorldClock.DAY_SECONDS - clock.seconds > SHORT_WAIT):
		var slept := await _sleep("In the morning")
		if not slept.is_empty():
			return slept
	if not await hands.walk_to(FarmsLayout.at(BY_THE_BIRDS), 12.0):
		return "cannot get to the birds"
	if not await _wait_there(is_day, SHORT_WAIT):
		return "it does not get light"
	var lesson: Node = hands.world.get_node("AirLesson")
	var problem := await _jump(lesson, false)
	if not problem.is_empty():
		return problem
	await player.take("too-early")
	for count: int in AirLesson.GOOD_JUMPS:
		problem = await _jump(lesson, true)
		if not problem.is_empty():
			return problem
		if count == 0:
			await hands.wait(AirLesson.FLIGHT_SECONDS / 2.0)
			await player.take("it-is-carried")
		var is_down := func() -> bool: return lesson._good > count
		if not await hands.until(is_down, 5.0):
			return "it does not land"
	await player.take("it-has-learned")
	await hands.finish_talking()
	return "" if hands.main.session.familiar.glides() else "it has not learned to glide"


func _jump(lesson: Node, is_in_time: bool) -> String:
	var hands = player.hands
	var is_the_moment := func() -> bool:
		return lesson._stage == AirLesson.Stage.READY and RisingAir.carries(lesson._seconds) == is_in_time
	if not await _wait_there(is_the_moment, 30.0):
		return "the familiar does not get ready"
	await hands.wait(0.3)
	if lesson._good + lesson._falls == 0:
		await player.take("it-waits")
	if not hands.sees_mark():
		return "nothing shows that it can be sent off"
	await hands.press(KEY_F)
	return "" if lesson._stage in [AirLesson.Stage.FLYING, AirLesson.Stage.FALLING] else "it does not jump"


## With the line over the railway bank, and back again.
func go_over_the_bank() -> String:
	var hands = player.hands
	var gap: GapFeature = hands.world.get_node("BankGap")
	var began: int = hands.frames
	for side: int in [1, 0]:
		if not await hands.walk_to(gap.stands[side], 12.0):
			return "cannot get to the rod"
		if not hands.sees_mark():
			return "nothing shows that the rod answers"
		await hands.press(KEY_F)
		if side == 1:
			if not await hands.until(func() -> bool: return gap._stage == GapFeature.Stage.FLYING, 5.0):
				return "the familiar does not set out"
			await hands.wait(0.5)
			await player.take("the-line-goes-over")
		if not await hands.until(func() -> bool: return gap._stage == GapFeature.Stage.CROSSING, 10.0):
			return "nobody walks on the line"
		await hands.wait(1.2)
		if side == 1:
			await player.take("on-the-line")
		if not await hands.until(func() -> bool: return gap.is_ready() or hands.screen() == &"line", 20.0):
			return "the player does not get across"
		if side == 1:
			await player.take("over-there")
		await hands.finish_talking()
		if hands.world.player.position.distance_to(gap.stands[1 - side]) > GapFeature.REACH:
			return "the player is not on the other side"
	story.remark = "over it and back in %d s" % roundi((hands.frames - began) * hands.FRAME)
	return "" if story._fact(gap.fact) else "the game does not know of it"


# --- The snail at the slag ---


func read_the_board() -> String:
	var hands = player.hands
	if not await hands.use(FarmsLayout.at(Slag.BOARD), Slag.BOARD_REACH):
		return "the board says nothing"
	await player.take("the-board")
	await hands.finish_talking()
	if not await hands.use(FarmsLayout.at(Slag.POND) + Vector2(0, 40), 60.0):
		return "the pond says nothing"
	await player.take("the-pond")
	await hands.finish_talking()
	hands.answers = [Slag.LIME_ANSWERS[1]]
	# The lime lies between two things that answer, so the key is pressed right beside it.
	if not await hands.walk_to(FarmsLayout.at(Slag.GAP) + Vector2(0, 24), 8.0):
		return "cannot get to the lime"
	await hands.press(KEY_F)
	await player.take("the-lime")
	await hands.finish_talking()
	await player.take("a-gap")
	return "" if story._fact(SlagWater.LIME_OPEN) else "there is no gap in the lime"


## It is shut by day, so whoever wants to see it waits in the hay for dusk.
func watch_it_drink() -> String:
	var hands = player.hands
	var clock: WorldClock = hands.main.session.clock
	if clock.part() == WorldClock.Part.MORNING and clock.wetness() == 0.0:
		hands.answers = [Farms.HAY_WAIT]
		if not await hands.use(FarmsLayout.at(Farms.HAY), Farms.REACH):
			return "the hay does not answer"
		await hands.finish_talking()
	if not await hands.walk_to(FarmsLayout.at(BY_THE_BOARDS), 8.0):
		return "cannot get to the boards"
	var rules: SlowDrinkerBehavior = hands.world.get_node("Slag")._rules
	# At dusk or in the rain it does not wait for anybody, and may be over there already.
	var is_under_way := func() -> bool: return rules.state == CreatureBehavior.State.APPROACH or rules.has_arrived()
	if not await _wait_there(is_under_way, 60.0):
		return "it does not set out"
	if not rules.has_arrived():
		await hands.wait(1.0)
		await player.take("it-sets-out")
	if not await _wait_there(func() -> bool: return story._fact(SlagWater.DRUNK, 0) > 0, 120.0):
		return "it does not drink"
	await player.take("it-drinks")
	if not await _wait_there(func() -> bool: return story._fact(SlagWater.DRUNK, 0) >= SlagWater.Kind.CLEAR, 60.0):
		return "the pond does not get clear"
	await player.take("the-pond-is-clear")
	return ""


func take_it_along() -> String:
	var hands = player.hands
	var snail: VisibleCreature = hands.world.get_node("Slag")._snail
	var count: int = player.battles.size()
	hands.answers = [Slag.ANSWERS[1]]
	hands.names = [SNAIL_NAME]
	if not await hands.use(snail.feet(), Slag.SNAIL_REACH):
		return "it does not answer"
	await player.take("it-looks-up")
	await hands.finish_talking()
	hands.answers = []
	if player.battles.size() != count:
		return "there was a battle"
	var session: GameSession = hands.main.session
	var joined := func(friend: CreatureInstance) -> bool: return friend.nickname == SNAIL_NAME
	story.remark = "goes to the sanctuary" if session.sanctuary.any(joined) else "joins the party"
	return "" if (session.party + session.sanctuary).any(joined) else "nobody has come along"


## Nobody has drunk there since the day on which it came along.
func see_the_waters_turn() -> String:
	var hands = player.hands
	var facts: WorldState = hands.main.session.world_state
	var kind := SlagWater.pond(facts, hands.main.session.clock.day)
	if kind == SlagWater.Kind.CLEAR:
		return "the pond is still clear on day %d" % hands.main.session.clock.day
	if not await hands.walk_to(FarmsLayout.at(BY_THE_BOARDS), 8.0):
		return "cannot get to the boards"
	await hands.wait(1.0)
	await player.take("both-waters")
	if not await hands.use(FarmsLayout.at(Slag.BOARD), Slag.BOARD_REACH):
		return "the board says nothing"
	await player.take("the-board")
	var words := await _words_to_the_end()
	story.remark = "%d days later" % [hands.main.session.clock.day - facts.get_fact(SlagWater.LAST_DRINK, 0)]
	return "" if Slag.BOARD_TURNS[1] in words else "the board does not fit: %s" % words


# --- After the answer about the old path ---


## In the evening after the answer the herd goes on through Fernwood, or nobody comes.
func see_the_herd_in_fernwood(goes: String) -> String:
	var hands = player.hands
	var clock: WorldClock = hands.main.session.clock
	var problem := await _sleep("In the evening")
	if not problem.is_empty():
		return problem
	if not await hands.walk_to(BY_THE_LOWER_PATH, 12.0):
		return "cannot get to the lower path"
	var herd: Node = hands.world.get_node("DroveHerd")
	if not DroveWalk.passes(goes):
		await hands.wait(3.0)
		await player.take("nobody")
		story.remark = "nobody comes, and nobody should"
		return "" if herd.first() == null else "somebody comes, and nobody should"
	var is_here := func() -> bool:
		return herd.first() != null and absf(herd.first().position.x - BY_THE_LOWER_PATH.x) < IN_FULL_VIEW
	if not await _wait_there(is_here, 170.0):
		return "the herd does not come at %d s" % clock.seconds
	await player.take("they-come")
	await hands.wait(4.0)
	await player.take("they-pass")
	story.remark = "they came by at %d s of day %d" % [clock.seconds, clock.day]
	return "it ran away" if herd.has_run() else ""


## The next morning the field and the pool are as the two decisions have made them.
func see_the_next_morning(goes: String) -> String:
	var hands = player.hands
	var session: GameSession = hands.main.session
	var problem := await _sleep("In the morning")
	if not problem.is_empty():
		return problem
	var is_dry := Habitats.water(session) == Habitats.Water.DRY
	if not await hands.walk_to(Vector2(1590, 850), 24.0):
		return "cannot get to the pool"
	await hands.wait(1.0)
	await player.take("the-pool")
	var wanted := "thistles" if is_dry else "kingcups"
	if not wanted in PlaceNotes.notes(session, Habitats.POOL):
		return "the journal does not have the %s" % wanted
	problem = await _look_at_stall([] if is_dry else ["cress in bunches"])
	if not problem.is_empty():
		return problem
	if not await hands.walk_to(FarmsLayout.at(Vector2(566, 490)), 12.0):
		return "cannot get to the field"
	await hands.wait(1.0)
	await player.take("the-field")
	if goes != PathDecision.AROUND and not "poppies" in PlaceNotes.notes(session, Habitats.FARMS):
		return "the journal does not have the poppies"
	return ""


## The page of the places, and beside it that of the decisions.
func read_of_the_places() -> String:
	var hands = player.hands
	var problem: String = await story._open_journal()
	if not problem.is_empty():
		return problem
	var screen: Control = hands.main.journal
	for page: Array in [["places", screen._places_page()], ["decisions", screen._decisions_page()]]:
		for turn: int in screen.page_count():
			if screen._page == page[1]:
				break
			await hands.press(KEY_E)
		await hands.wait(0.4)
		await player.look_for_cut_text()
		await player.take(page[0])
	await story._close_menus()
	return ""


func _sleep(until: String) -> String:
	var hands = player.hands
	if not await hands.walk_to(ClinicInside.at(story.BESIDE_BED), 6.0):
		return "cannot get to the bed"
	hands.answers = [until]
	await hands.press(KEY_F)
	if not await hands.until(func() -> bool: return not hands.is_free(), 1.0):
		return "the bed does not answer"
	await hands.finish_talking()
	hands.answers = []
	return ""


## Stand and wait. Whoever has something to say meanwhile is listened to, because time
## stands still until then.
func _wait_there(check: Callable, seconds: float) -> bool:
	var hands = player.hands
	var is_over := func() -> bool: return check.call() or not hands.is_free()
	var end: int = hands.frames + roundi(seconds / hands.FRAME)
	while hands.frames < end and not hands.is_late():
		await hands.until(is_over, (end - hands.frames) * hands.FRAME)
		if hands.is_free():
			return check.call()
		await hands.finish_talking()
	return false


# --- What is too heavy for one ---


## Three times together with the Mossbarrow, and then a bird on the hat behind the boulder.
func lean_on_the_boulder() -> String:
	var hands = player.hands
	var boulder: Node = hands.world.get_node("Boulder")
	if hands.main.session.clock.is_night():
		var slept := await _sleep("In the morning")
		if not slept.is_empty():
			return slept
	if not await hands.walk_to(Boulder.OUTSIDE, 6.0):
		return "cannot get to the boulder"
	if not await hands.until(func() -> bool: return boulder._beat == Boulder.Beat.LEAN, 20.0):
		return "nobody leans on it"
	await player.take("somebody-leans")
	var stages: int = Boulder.GONE.size() - 1
	for stage in stages:
		while boulder.rolled() == stage and not hands.is_late():
			if not hands.is_free():
				hands.let_go()
				if stage == 1:
					await player.take("from-the-wrong-side")
				await hands.finish_talking()
			# Whoever stands too low walks past under it instead of leaning on it.
			var aside := Vector2.UP if hands.world.player.position.y > Boulder.OUTSIDE.y else Vector2.ZERO
			hands._hold(aside + (Vector2.LEFT if boulder._beat == Boulder.Beat.LEAN else Vector2.ZERO))
			await hands.frame()
		hands.let_go()
		if boulder.rolled() == stage:
			return "it does not roll for the %d. time" % (stage + 1)
		await hands.until(func() -> bool: return not hands.is_free(), 5.0)
		if stage == stages - 1:
			await player.take("it-has-learned")
		await hands.finish_talking()
	if not hands.main.session.familiar.moves_things():
		return "it has not learned to move things"
	if not hands.main.session.clock.is_night():
		if not await hands.walk_to(IN_THE_GLADE, 12.0):
			return "cannot get into the glade"
		if not await hands.until(func() -> bool: return not hands.is_free(), 40.0):
			return "no bird sits down"
		await player.take("behind-it")
		await hands.finish_talking()
	return ""


## The one thing that is better left alone.
func walk_around_the_log() -> String:
	var hands = player.hands
	var fallen: Node = hands.world.get_node("NurseLog")
	if not await hands.walk_to(fallen.beside, 6.0):
		return "cannot get to the log"
	hands.answers = [NurseLog.ANSWERS[0]]
	await hands.press(KEY_F)
	if not await hands.until(func() -> bool: return not hands.is_free(), 1.0):
		return "the log says nothing"
	while not hands.is_late() and hands.screen() == &"line":
		await hands.answer()
	await player.take("the-question")
	await hands.finish_talking()
	hands.answers = []
	return "" if story._fact(NurseLog.FACT) == NurseLog.LEFT else "the log does not stay"


## Lean on it from there, until it gives way.
func move_together(what: String, from: Vector2, way: Vector2) -> String:
	var hands = player.hands
	var thing: HeavyFeature = hands.world.get_node(what)
	if not await hands.walk_to(from, 4.0):
		return "cannot get beside it"
	await hands.wait(1.5)
	await player.take("before")
	hands._hold(way)
	var has_moved: bool = await hands.until(thing.is_moved, 15.0)
	hands.let_go()
	if not has_moved:
		return "it does not move"
	await hands.until(func() -> bool: return not hands.is_free(), 6.0)
	await player.take("it-is-told")
	await hands.finish_talking()
	await hands.wait(2.0)
	await player.take()
	return ""


# --- Very old ones ---


## Take turns with Antlermoth: still in its turn, and a step in one's own.
func take_turns() -> String:
	var hands = player.hands
	var lesson: ListeningLesson = hands.world.get_node("Listening")._lesson
	if not await hands.walk_to(BY_THE_GUARDIAN, 12.0):
		return "cannot get to Antlermoth"
	if not await hands.until(func() -> bool: return lesson.turn == ListeningLesson.Turn.ITS, 10.0):
		return "it does not begin"
	await hands.wait(1.0)
	await player.take("its-turn")
	var side := Vector2.LEFT
	for count in ListeningLesson.ROUNDS:
		if not await hands.until(func() -> bool: return lesson.turn == ListeningLesson.Turn.YOURS, 20.0):
			return "it does not wait for the player in round %d" % (count + 1)
		if count == 0:
			await hands.wait(0.5)
			await player.take("the-turn-of-the-player")
		hands._hold(side)
		await hands.wait(0.15)
		hands.let_go()
		side = -side
		await hands.until(func() -> bool: return lesson.turn != ListeningLesson.Turn.YOURS or not hands.is_free(), 5.0)
	if not await hands.until(func() -> bool: return not hands.is_free(), 10.0):
		return "nothing is learned"
	await player.take("it-has-learned")
	await hands.finish_talking()
	return await _listen_to_antlermoth() if hands.main.session.familiar.listens() else "it has not learned to listen"


## Its pictures, and the first answer, which says nothing.
func _listen_to_antlermoth() -> String:
	var hands = player.hands
	var box: ListeningBox = hands.world.get_node("Listening")._box
	hands.answers = ["Listen with it"]
	if not await hands.use(Guardian.ASIDE, Guardian.REACH):
		return "Antlermoth does not answer"
	await hands.finish_talking(4.0)
	hands.answers = []
	if not await hands.until(func() -> bool: return box.visible, 2.0):
		return "it shows no pictures"
	while box.visible and not hands.is_late():
		await hands.wait(0.8)
		if box._is_choosing:
			await player.take("what-it-asks")
		await hands.press(KEY_F)
		await hands.wait(0.2)
	await hands.finish_talking()
	return "" if hands.is_free() else "the pictures do not close"


# --- What is heard ---


## The place where the player is sounds now, and every other one has sounded on the way.
func listen() -> String:
	var hands = player.hands
	var missing: Array = ALWAYS_HEARD.filter(func(sound: String) -> bool: return not heard.has(sound))
	var silent: Array = Sound._node._wanted.keys().filter(func(place: StringName) -> bool:
		return not Sound._node._places.has(place) or not Sound._node._places[place].playing)
	await hands.press(KEY_ESCAPE)
	if not await hands.until(func() -> bool: return hands.main.pause.visible, 1.0):
		return "the pause menu does not open"
	await player.look_for_cut_text()
	await player.take()
	if not await hands.push(hands.button_with(hands.main.pause, "Resume")):
		return "cannot press Resume"
	var places: Array = heard.keys().filter(func(sound: String) -> bool: return Sound.PACKED.has(sound.get_slice("/", 0) + "/"))
	story.remark = "%d sounds so far; packed: %s" % [heard.size(), ", ".join(places)]
	if not silent.is_empty():
		return "no sound of %s" % ", ".join(silent)
	return "" if missing.is_empty() else "never heard: %s" % ", ".join(missing)
