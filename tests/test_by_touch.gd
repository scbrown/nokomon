extends SceneTree
## The newest pieces by touch alone on an upright phone, with raw touch events and a
## temporary save: leaning on heavy things, the line over a gap, the fen, the taking of
## turns with Antlermoth, the box with pictures, two spreads of the journal, eight signs on
## the party page, and the evenings with the dog. Each is begun, done and left. At every
## moment that counts, what one has to see is in the window and under nothing, whatever can
## be touched is large enough for a finger, and all words can be read.
##
## tests/test_by_touch_sideways.gd does the same in a phone that lies on its side. With a
## folder it also saves a picture of each moment, and then it needs a display:
##
##     godot --path . --fixed-fps 60 --script res://tests/test_by_touch.gd -- steady <folder> [piece ...]

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Finger := preload("res://tests/fixtures/finger.gd")
const Boulder := preload("res://src/world/features/boulder.gd")
const DeadTree := preload("res://src/world/features/dead_tree.gd")
const DitchStone := preload("res://src/world/features/ditch_stone.gd")
const NurseLog := preload("res://src/world/features/nurse_log.gd")
const CleftGap := preload("res://src/world/features/cleft_gap.gd")
const SandGap := preload("res://src/world/features/sand_gap.gd")
const Lesson := preload("res://src/world/features/air_lesson.gd")
const Fen := preload("res://src/world/features/fen.gd")
const Guardian := preload("res://src/world/features/guardian.gd")
const Tarry := preload("res://src/world/features/tarry.gd")

const PIECES: Array[String] = ["heavy", "gap", "fen", "turns", "pictures", "journal", "party", "dog"]
const DAY := 120.0
const EVENING := 420.0
const NIGHT := 600.0
const NAME := "Wick"

var failures := 0
var finger: Finger
var main: Main
var _pictures := ""
var _piece := ""
var _count := 0
var _moment := ""
var _others := {}
var _folder: DirAccess


func _init() -> void:
	call_deferred("_run")


## The window of a phone, in points.
func form() -> Vector2i:
	return Vector2i(390, 844)


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var arguments := Array(OS.get_cmdline_user_args())
	arguments.erase(SteadyClock.STEADY)
	if not arguments.is_empty():
		_pictures = arguments.pop_front()
		RenderingServer.render_loop_enabled = false
	root.min_size = Vector2i.ZERO
	root.size = form()
	root.window_input.connect(func(event: InputEvent) -> void:
		# The engine makes a mouse of the first finger by itself.
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
			_others[event.get_class()] = true
	)
	finger = Finger.new(self)
	_folder = DirAccess.create_temp("nokomon_by_touch")
	for piece in PIECES:
		if arguments.is_empty() or piece in arguments:
			_piece = piece
			_count = 0
			await call("_play_" + piece)
			if main != null:
				main.free()
				main = null
	_expect(_others.is_empty(), "nothing but fingers: %s" % [_others.keys()])
	_folder = null
	print("by touch, %d x %d: %d failure(s)" % [form().x, form().y, failures])
	quit(1 if failures else 0)


# --- Leaning on heavy things ----------------------------------------------------


func _play_heavy() -> void:
	await _start([Familiar.GLOW_FACT], DAY)
	var boulder: WorldFeature = main.world.get_node("Boulder")
	await _come(Vector2(1125, 420), Vector2(1125, 340))
	await finger.frames(60)
	await _look("the boulder and who leans on it", {"the boulder": finger.of_sprite(boulder._boulder), "the Mossbarrow": _creature(boulder._barrow)})
	await _expect_talk("the boulder tells what is wrong")
	await _look("what the boulder tells")
	await _finish_talk()
	_expect(await finger.walk_to(Vector2(1125, 292)), "the thumb leads beside the Mossbarrow")
	await _until(func() -> bool: return boulder._beat == Boulder.Beat.REST and boulder._beat_left > 2.0)
	finger.push(Vector2.LEFT)
	await _until(func() -> bool: return boulder._beat == Boulder.Beat.STARTLED)
	await finger.frames(40)
	await _look("too early", {"a bird": finger.of_sprite(boulder._birds[0]), "the boulder": finger.of_sprite(boulder._boulder)})
	finger.push(Vector2.ZERO)
	for stage in 3:
		if stage == 1:
			await _lean(boulder, func() -> bool: return boulder._wronged > 1.0)
			await _look("the wrong side", {"the familiar": _familiar(), "the boulder": finger.of_sprite(boulder._boulder)})
			await _lean(boulder, func() -> bool: return main.dialogue.visible)
			await _finish_talk()
		await _lean(boulder, func() -> bool: return boulder.thing.leaned > 1.0)
		await _look("leaning together %d" % (stage + 1), {
			"the player": _player(), "the boulder": finger.of_sprite(boulder._boulder), "the familiar": _familiar(),
			"the Mossbarrow": _creature(boulder._barrow),
		})
		await _lean(boulder, func() -> bool: return boulder.rolled() > stage)
		_expect(boulder.rolled() == stage + 1, "it has rolled on: %d" % boulder.rolled())
		await _until(func() -> bool: return main.dialogue.visible)
		await finger.frames(3)
		if stage == 2:
			await _look("learned")
		await _finish_talk()
	_expect(main.session.familiar.moves_things(), "the familiar has learned it by touch")
	await _until(func() -> bool: return boulder._is_home())
	for place: Vector2 in [Vector2(1050, 310), Vector2(1050, 246), Vector2(1080, 234)]:
		await finger.walk_to(place)
	await _look("in the glade", {"the nests": finger.of_sprite(boulder.get_node("NestTree")), "the Mossbarrow": _creature(boulder._barrow)})
	await _until(func() -> bool: return boulder._sat > 0.8)
	await _look("a bird on the hat", {"the bird": finger.of_sprite(boulder._birds[1]), "the player": _player()})
	await _until(func() -> bool: return main.dialogue.visible)
	await _finish_talk()
	for place: Vector2 in [Vector2(1050, 246), Vector2(1050, 310), Vector2(1125, 340)]:
		await finger.walk_to(place)
	_expect(main.world.player.position.y > 320.0, "and out again: %s" % main.world.player.position)

	await _start([Familiar.GLOW_FACT, Familiar.MOVE_FACT, FarmsLayout.FOUND], DAY)
	# The tree is as wide as the window. What counts is its foot, and the mark on it.
	await _heavy_thing("DeadTree", Vector2(2070, 918), Vector2(2145, 918), Vector2.RIGHT, func(_tree: WorldFeature) -> Rect2: return finger.around(Vector2(2195, 900), Vector2(24, 24)))
	await _come(Vector2(2145, 1000), Vector2(2310, 975))
	await finger.frames(60)
	await _look("light in the Hollow", {"the player": _player()})
	await _start([Familiar.GLOW_FACT, Familiar.MOVE_FACT, FarmsLayout.FOUND], DAY)
	await _heavy_thing("DitchStone", FarmsLayout.at(Vector2(660, 717)), FarmsLayout.at(Vector2(690, 717)), Vector2.RIGHT, func(ditch: WorldFeature) -> Rect2: return finger.of_sprite(ditch._stone))
	await _start([Familiar.GLOW_FACT, Familiar.MOVE_FACT, Familiar.BURROW_FACT], DAY)
	await _come(Vector2(1185, 760), Vector2(1185, 690))
	await _expect_talk("the log on the path is described")
	await _until_choice()
	await _look("to push it or not")
	await _choose(1)
	await _finish_talk()
	await _push_until(Vector2.UP, func() -> bool: return main.world.get_node("NurseLog").thing.leaned > 1.2)
	await _look("leaning on the log", {"the player": _player(), "the familiar": _familiar()})
	await _push_until(Vector2.UP, func() -> bool: return main.dialogue.visible)
	_expect(main.world.get_node("NurseLog").is_moved(), "the log is off the path")
	await _finish_talk()


func _heavy_thing(id: String, from: Vector2, beside: Vector2, way: Vector2, picture: Callable) -> void:
	var heavy: HeavyFeature = main.world.get_node(id)
	await _come(from, beside)
	await finger.frames(90)
	await _look("%s, before" % id, {"what is heavy": picture.call(heavy), "the familiar": _familiar()})
	await _expect_talk("%s is described" % id)
	await _finish_talk()
	await _push_until(way, func() -> bool: return heavy.thing.leaned > 1.2)
	await _look("%s, together" % id, {"what is heavy": picture.call(heavy), "the player": _player(), "the familiar": _familiar()})
	await _push_until(way, func() -> bool: return heavy.is_moved())
	_expect(heavy.is_moved(), "%s gives way" % id)
	await _until(func() -> bool: return main.dialogue.visible)
	await _look("%s, moved" % id)
	await _finish_talk()


## Lean while it leans, and let go while it rests.
func _lean(boulder: WorldFeature, reached: Callable) -> void:
	for step in 2400:
		if reached.call():
			return
		finger.push(Vector2.LEFT if boulder._beat == Boulder.Beat.LEAN else Vector2.ZERO)
		await physics_frame
	_expect(false, "leaning leads to something")


func _push_until(way: Vector2, reached: Callable) -> void:
	for step in 900:
		if reached.call():
			break
		finger.push(way)
		await physics_frame
	if not main.dialogue.visible:
		finger.push(Vector2.ZERO)


# --- The line over a gap --------------------------------------------------------


func _play_gap() -> void:
	await _start([Familiar.GLOW_FACT, FarmsLayout.FOUND], DAY)
	var lesson: WorldFeature = main.world.get_node("AirLesson")
	await _come(FarmsLayout.at(Vector2(352, 490)), FarmsLayout.at(Vector2(352, 470)))
	await _until(func() -> bool: return lesson._stage == Lesson.Stage.READY)
	await finger.frames(4)
	await _look("the lesson", {
		"the familiar": _familiar(), "the birds": finger.around(FarmsLayout.at(Lesson.HOMES[0])),
		"the slope": finger.in_world(FarmsLayout.area(Lesson.SLOPE)),
	})
	for jump in Lesson.GOOD_JUMPS:
		await _until(func() -> bool: return lesson._stage == Lesson.Stage.READY and RisingAir.carries(lesson._seconds) and lesson._seconds > 0.1)
		_expect(await finger.press_hand(), "the hand is there when the grass bows")
		await _until(func() -> bool: return lesson._stage == Lesson.Stage.FLYING and lesson._way > 0.4)
		if jump == 2:
			await _look("it carries", {"the familiar in the air": _familiar()})
		await _until(func() -> bool: return lesson._stage != Lesson.Stage.FLYING)
	_expect(main.session.familiar.glides(), "it has learned to glide by touch")
	await _until(func() -> bool: return main.dialogue.visible)
	await _finish_talk()
	await _over("BankGap", Vector2(-60, -10))
	await _over("SandGap", Vector2(-60, 6))
	await finger.walk_to(FarmsLayout.at(SandGap.TIN + Vector2(0, 14)))
	await _look("on the shelf", {"the tin": finger.around(FarmsLayout.at(SandGap.TIN) - Vector2(0, 12), Vector2(18, 15)), "the edge to jump from": finger.around(Vector2(main.world.player.position.x, main.world.get_node("SandGap").ledge.end.y))})
	await _expect_talk("the tin on the shelf opens")
	await _finish_talk()
	await _jump("SandGap")
	main.session.clock.seconds = DAY
	var cleft: GapFeature = main.world.get_node("CleftGap")
	await _come(cleft.stands[0] + Vector2(-60, 30), cleft.stands[0])
	await finger.press_hand()
	await _until(func() -> bool: return cleft.is_ready())
	await finger.frames(5)
	await _look("the cleft by day", {"the familiar": _familiar()})
	main.session.clock.seconds = EVENING
	await _over("CleftGap", Vector2(-60, 30))
	await finger.walk_to(CleftGap.STONE + Vector2(0, 24))
	await _until(func() -> bool: return not main.notice.visible)
	await _look("on the ledge", {"the stone": finger.around(CleftGap.STONE - Vector2(0, 20), Vector2(24, 24)), "the edge to jump from": finger.around(Vector2(main.world.player.position.x, cleft.ledge.end.y))})
	await _expect_talk("the stone on the ledge can be read")
	await _finish_talk()
	await _jump("CleftGap")


func _over(id: String, from: Vector2) -> void:
	var gap: GapFeature = main.world.get_node(id)
	await _come(gap.stands[0] + from, gap.stands[0])
	await finger.frames(40)
	var rod := Vector2(0, -45)
	await _look("%s, before" % id, {"the rod": finger.around(gap.rods[0] + rod, Vector2(15, 42)), "the rod over there": finger.around(gap.rods[1] + rod, Vector2(15, 42))})
	_expect(await finger.press_hand(), "%s: the hand is there" % id)
	await _until(func() -> bool: return gap._stage == GapFeature.Stage.FLYING and gap._way > 0.5)
	await _look("%s, it flies" % id, {"the familiar": _familiar(), "the rod over there": finger.around(gap.rods[1] + rod, Vector2(15, 42))})
	await _until(func() -> bool: return gap._stage == GapFeature.Stage.CROSSING and gap._way > 0.5)
	await _look("%s, on the line" % id, {"the player": _player(), "the rod over there": finger.around(gap.rods[1] + rod, Vector2(15, 42))})
	await _until(func() -> bool: return gap.is_ready())
	_expect(main.world.player.position == gap.stands[1], "%s: over there" % id)
	await _until(func() -> bool: return main.dialogue.visible)
	await _look("%s, over there" % id)
	await _finish_talk()


func _jump(id: String) -> void:
	var gap: GapFeature = main.world.get_node(id)
	await finger.walk_to(Vector2(main.world.player.position.x, gap.drop_to + 20.0))
	await _until(func() -> bool: return main.world.player.input_enabled)
	_expect(main.world.player.position.y >= gap.drop_to, "%s: the thumb leads down over the edge" % id)


# --- The fen --------------------------------------------------------------------


func _play_fen() -> void:
	await _start([Familiar.GLOW_FACT], DAY)
	var fen: WorldFeature = main.world.get_node("Fen")
	var here: FenInside = fen._fen
	await _come(Fen.SIGN + Vector2(-51, 120), Fen.SIGN + Vector2(-36, 21))
	await _look("the stone at the way in", {"the stone": finger.around(Fen.SIGN - Vector2(0, 45), Vector2(24, 45))})
	await _expect_talk("the stone at the way in is described")
	await _finish_talk()
	await finger.walk_to(FenInside.DOOR + Vector2(0, 12))
	await _push_until(Vector2.UP, func() -> bool: return fen._is_inside)
	await _until(func() -> bool: return main.dialogue.visible)
	await finger.frames(3)
	await _look("the graves")
	await _finish_talk()
	await finger.walk_to(FenInside.at(Vector2(268, 420)))
	await _until(func() -> bool: return fen._count == 5 and fen._sat > 0.3)
	await _look("it counts", {"the one who counts": _creature(fen._counter), "the empty place": finger.around(FenInside.at(FenInside.SEVENTH))})
	await _until(func() -> bool: return fen._still > Fen.SEEN_AFTER * 0.7)
	await _look("the seventh", {"the small one": finger.around(FenInside.at(Fen.YOUNG_LIES)), "the familiar": _familiar()})
	await _until(func() -> bool: return main.dialogue.visible)
	_expect(main.session.familiar.shows_spirits(), "it is learned by standing still")
	await _finish_talk()
	main.session.clock.seconds = EVENING
	await finger.walk_to(FenInside.at(Vector2(262, 418)))
	_expect(await finger.press_hand(), "the hand asks about the stone")
	await _until_choice()
	await _look("the last stone")
	await _choose(1)
	await _finish_talk()
	_expect(main.session.world_state.get_fact(Fen.STONE_LAID), "the stone is laid by touch")
	await finger.walk_to(FenInside.at(Vector2(300, 370)))
	await _until(func() -> bool: return main.dialogue.visible)
	await _finish_talk()
	await _until(func() -> bool: return here.walk.is_waiting)
	await finger.frames(5)
	await _look("go after her", {"who goes ahead": finger.around(FenInside.at(fen._lead_place) - Vector2(0, 40), Vector2(45, 45)), "the moss": finger.around(FenInside.at(FenWalk.place_at(20.0)))})
	await _follow(fen, FenWalk.Bank.FAR, 260.0)
	await _look("out on the fen", {
		"who goes ahead": finger.around(FenInside.at(fen._lead_place) - Vector2(0, 40), Vector2(45, 45)), "the player": _player(),
		"the way": finger.around(FenInside.at(FenWalk.place_at(here.walk.walked)), Vector2(20, 20)),
	})
	await _follow(fen, FenWalk.Bank.FAR)
	_expect(FenInside.bank_at(main.world.player.position) == FenWalk.Bank.FAR, "the thumb follows her over the fen")
	await _until(func() -> bool: return main.dialogue.visible)
	await _finish_talk()
	await finger.walk_to(FenInside.at(Vector2(306, 84)))
	await finger.frames(60)
	await _look("the far bank", {"the stone": finger.around(FenInside.at(FenInside.STONE) - Vector2(0, 66), Vector2(45, 66))})
	await _expect_talk("the stone over there can be read")
	await _look("what the stone tells")
	await _finish_talk()
	await finger.walk_to(FenInside.at(Vector2(250, 96)))
	await _follow(fen, FenWalk.Bank.NEAR)
	_expect(FenInside.bank_at(main.world.player.position) == FenWalk.Bank.NEAR, "and back")
	await finger.walk_to(FenInside.at(Vector2(352, 436)))
	await finger.frames(30)
	await _look("the way out", {"the way out": finger.in_world(Rect2(FenInside.at(FenInside.MAT.position), FenInside.MAT.size * FenInside.PIXEL))})
	await _push_until(Vector2.DOWN, func() -> bool: return not fen._is_inside)
	await finger.frames(30)
	_expect(not FenInside.has_place(main.world.player.position), "and out into the forest")


## Behind her until the player is on that bank, or she is so far along.
func _follow(fen: WorldFeature, bank: FenWalk.Bank, so_far := INF) -> void:
	var walk: FenWalk = fen._fen.walk
	for step in 3000:
		if main.dialogue.visible:
			break
		var place := FenInside.inside(main.world.player.position)
		if FenInside.bank_at(main.world.player.position) == bank and not walk.is_under_way or walk.walked >= so_far:
			break
		var ahead := FenWalk.place_at(FenWalk.nearest(place) + (14.0 if bank == FenWalk.Bank.FAR else -14.0))
		var way := ahead - place
		finger.push(way.normalized() if way.length() > 1.5 else Vector2.ZERO)
		await physics_frame
	finger.push(Vector2.ZERO)
	await finger.frames(2)


# --- Turns with Antlermoth ------------------------------------------------------


func _play_turns() -> void:
	await _start([Familiar.GLOW_FACT, Guardian.CALMED], DAY)
	var listening: WorldFeature = main.world.get_node("Listening")
	var antlermoth := func() -> Rect2: return finger.around(Guardian.ASIDE - Vector2(0, 70), Vector2(70, 60))
	await _come(Guardian.ASIDE + Vector2(-40, 190), Guardian.ASIDE + Vector2(0, 122))
	for turn in ListeningLesson.ROUNDS:
		await _until(func() -> bool: return listening._lesson.turn == ListeningLesson.Turn.ITS and listening._lesson.seconds > 1.6)
		await _look("its turn %d" % (turn + 1), {"Antlermoth": antlermoth.call(), "the familiar": _familiar(), "the player": _player()})
		await _until(func() -> bool: return listening._lesson.turn == ListeningLesson.Turn.YOURS)
		await finger.frames(5)
		await _look("your turn %d" % (turn + 1), {"Antlermoth": antlermoth.call(), "the familiar": _familiar(), "the player": _player()})
		finger.push(Vector2.LEFT if turn % 2 == 0 else Vector2.RIGHT)
		await finger.frames(12)
		finger.push(Vector2.ZERO)
	await _until(func() -> bool: return main.session.familiar.listens())
	_expect(main.session.familiar.listens(), "it has learned to listen by touch")
	await _look("it has learned to listen")
	await _finish_talk()
	await finger.walk_to(Guardian.ASIDE + Vector2(0, 240))
	_expect(main.world.player.position.y > Guardian.ASIDE.y + 200.0, "and the player walks on")


# --- The box with the pictures --------------------------------------------------


func _play_pictures() -> void:
	await _start([Familiar.GLOW_FACT, Familiar.LISTEN_FACT, Guardian.CALMED, FarmsLayout.FOUND, &"drove_seen"], DAY, {WaterDecision.FACT: WaterDecision.POOL})
	var antlermoth := func() -> Dictionary[String, Rect2]: return {"Antlermoth": finger.around(Guardian.ASIDE - Vector2(0, 70), Vector2(70, 60)), "the familiar": _familiar()}
	await _come(Guardian.ASIDE + Vector2(-40, 170), Guardian.ASIDE + Vector2(0, 89))
	_expect(await finger.press_hand(), "the hand asks Antlermoth")
	await _until_choice()
	await _look("listen with it")
	await _choose(1)
	await _look_on(4, "what Antlermoth shows", antlermoth)
	await _pick(4, "who shall be there", antlermoth)
	_expect(OldTalk.answer(main.session.world_state) == "nobody", "the last picture is shown by touch: %s" % OldTalk.answer(main.session.world_state))
	await _finish_talk()
	_expect(main.world.player.input_enabled, "and the player walks on")

	PathDecision.make(main.session.world_state, PathDecision.THROUGH)
	_join(&"hodmadross")
	main.world.get_node("Slag")._snail.leave(0.0)
	var slag: WorldFeature = main.world.get_node("Slag")
	await _come(FarmsLayout.at(Vector2(660, 670)), FarmsLayout.at(Vector2(660, 648)))
	await _push_until(Vector2.UP, func() -> bool: return main.world.player.position.y < FarmsLayout.at(Vector2(0, 640)).y)
	_expect(not slag._answers(main.world.player.position).is_empty(), "at the puddle")
	await finger.press_hand()
	await _until_choice()
	await _choose(1)
	await _look_on(5, "what Hodmadross shows", func() -> Dictionary[String, Rect2]: return {"the familiar": _familiar()})
	await _pick(OldTalk.replies(OldTalk.HODMADROSS, main.session.world_state).find(OldTalk.LINE_OF[PathDecision.THROUGH]), "which year", func() -> Dictionary[String, Rect2]: return {"the familiar": _familiar()})
	await _look_on(-1, "what came after", func() -> Dictionary[String, Rect2]: return {})
	_expect(OldTalk.is_line_found(main.session.world_state), "the year is found by touch")
	await _finish_talk()

	_join(&"drovewyrm")
	main.world.get_node("Drove")._lie_down()
	await _come(RowWalk.HOME + Vector2(-20, 80), RowWalk.HOME + Vector2(-20, 45))
	await finger.press_hand()
	await _until_choice()
	await _choose(1)
	await _look_on(5, "what Drovewyrm shows", func() -> Dictionary[String, Rect2]: return {"the familiar": _familiar()})
	_expect(main.world.player.input_enabled, "and it can be left")


func _join(species: StringName) -> void:
	main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(species), 8))
	main.session.world_state.set_fact(StringName("befriended_" + species), true)


func _box() -> ListeningBox:
	return main.world.get_node("Listening")._box


## One tap for each picture. With -1, for as many as there are.
func _look_on(count: int, moment: String, seen: Callable) -> void:
	await _until(func() -> bool: return _box().visible)
	await finger.frames(60)
	var pictures := _box()._pictures.get_child_count()
	_expect(count < 0 or pictures == count, "%s: %d pictures" % [moment, pictures])
	for picture in pictures - 1:
		await finger.tap_on_words()
	await _look(moment, seen.call())
	await finger.tap_on_words()


func _pick(index: int, moment: String, seen: Callable) -> void:
	await _until(func() -> bool: return _box()._is_choosing)
	await finger.frames(40)
	await _look(moment, seen.call())
	_expect(await finger.tap_on(_box()._pictures.get_child(index)), "%s: a picture is touched" % moment)


# --- The journal ----------------------------------------------------------------


func _play_journal() -> void:
	await _start(Familiar.MARKS.values() + [Guardian.CALMED, FarmsLayout.FOUND], DAY, {WaterDecision.FACT: WaterDecision.POOL})
	var facts := main.session.world_state
	PathDecision.make(facts, PathDecision.THROUGH)
	for who: StringName in [&"hodmadross", &"drovewyrm"]:
		_join(who)
	for who in OldTalk.ALL:
		OldTalk.note_heard(who, facts, OldTalk.pictures(who, main.session))
	facts.set_fact(OldTalk.ANSWER, "both")
	facts.set_fact(OldTalk.LINE_FOUND, PathDecision.THROUGH)
	for spirit in ContentCatalog.spirits():
		facts.set_fact(spirit.fact(), true)
	await _come(Vector2(430, 560), Vector2(430, 540))
	_expect(await finger.tap_on(main.touch_controls._buttons[&"open_inventory"]), "the bag opens the satchel")
	await _open_journal_in_satchel()
	var journal := main.journal
	_expect(journal.visible, "the journal opens by touch")
	for spread: Array in [["what the old ones showed", journal._old_ones_page()], ["who was here before", journal._spirits_page()], ["what you decided", journal._decisions_page()], ["who knows you", journal._neighbors_page()]]:
		_expect(await finger.tap_on(journal._tabs[spread[1]]), "the tab is there")
		_expect(journal._page == spread[1], "%s: a tap on its tab opens it" % spread[0])
		await finger.frames(15)
		await _look(spread[0])
		_check_pages(spread[0])
	# A swipe turns the page as well.
	journal.turn_to(journal._old_ones_page())
	await finger.frames(20)
	await finger.swipe(Finger.place_of(journal._book).get_center(), Vector2(-160, 0))
	_expect(journal._page == journal._old_ones_page() + 1, "a swipe turns the page: %d" % journal._page)
	_expect(await finger.tap_on(journal._back), "BACK is there")
	_expect(not journal.visible and main.inventory.visible, "and leads back to the satchel")
	await finger.tap_on(main.inventory._back_button)
	_expect(main.world.player.input_enabled, "and into the world")


func _open_journal_in_satchel() -> void:
	var satchel := main.inventory
	for pocket in satchel._category_buttons:
		await finger.tap_on(pocket)
		for index in satchel._visible_entries.size():
			if satchel._visible_entries[index].definition.id == FieldJournal.ITEM:
				await finger.tap_on(satchel._item_buttons[index])
				await finger.tap_on(satchel._action_button)
				return


## Nothing that is written lies over the edge of its page, under an arrow or on other words.
func _check_pages(spread: String) -> void:
	var journal := main.journal
	var parts: Array[Rect2] = []
	for side: Control in [journal._left, journal._right]:
		var page := Finger.place_of(side.get_parent())
		for label: Label in side.find_children("*", "Label", true, false):
			var place := Finger.place_of(label)
			_expect(page.grow(1.0).encloses(place), "%s: '%s' is on its page" % [spread, label.text.left(30)])
			parts.append(place)
			for arrow in journal._arrows:
				_expect(not Finger.place_of(arrow).intersects(place.grow(-2.0)), "%s: no arrow lies on '%s'" % [spread, label.text.left(30)])
	_expect(not parts.is_empty(), "%s: there is something to read" % spread)


# --- Eight signs on the party page ----------------------------------------------


func _play_party() -> void:
	await _start(Familiar.MARKS.values(), DAY)
	for species: StringName in [&"mossling", &"brackenewt", &"galewit", &"gloamoth", &"srmimilghel"]:
		main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(species), 6))
	await _come(Vector2(430, 560), Vector2(430, 540))
	_expect(await finger.tap_on(main.touch_controls._buttons[&"open_party"]), "the paw opens the party")
	var party := main.party_screen
	await _look("the party")
	_expect(await finger.tap_on(party._familiar_card), "the familiar's card")
	_expect(party._skills != null and party._skills.get_child_count() == Familiar.MARKS.size(), "a sign for each thing it has learned")
	await _look("eight signs", {"what the sign means": Finger.place_of(party._skill_words)})
	for index in party._skills.get_child_count():
		var sign_button: Button = party._skills.get_child(index)
		_expect(await finger.tap_on(sign_button), "a tap on %s" % sign_button.text)
		_expect(party._skill_words.text.begins_with(sign_button.text + ":"), "tells about %s: %s" % [sign_button.text, party._skill_words.text])
		_expect(party._selected == PartyScreen.FAMILIAR, "and the page stays")
		_check_words("the sign %s" % sign_button.text)
	await _look("the last sign", {"what the sign means": Finger.place_of(party._skill_words)})
	_expect(await finger.tap_on(main.touch_controls._back), "BACK is there")
	if party.visible:
		await finger.tap_on(main.touch_controls._back)
	_expect(not party.visible and main.world.player.input_enabled, "and leads into the world")


# --- The evenings with the dog --------------------------------------------------


func _play_dog() -> void:
	await _start([Familiar.GLOW_FACT], EVENING)
	var tarry: WorldFeature = main.world.get_node("Tarry")
	var dog := func() -> Rect2: return _creature(tarry._dog)
	for evening in 2:
		main.session.clock.day = evening + 2
		main.session.clock.seconds = EVENING
		tarry._company = 0.0
		await _come(Vector2(300, 560), Tarry.RAILS + Vector2(70, 60))
		await _until(func() -> bool: return tarry._company > 1.0)
		await _look("evening %d" % (evening + 1), {"the dog": dog.call(), "the player": _player()})
		await _until(func() -> bool: return tarry._is_done_today())
		await finger.frames(3)
		await _look("evening %d, at its end" % (evening + 1), {"the dog": dog.call(), "the player": _player()})
	await finger.walk_to(Tarry.RAILS + Vector2(36, 42))
	await _expect_talk("the hand asks the dog")
	await _finish_talk()
	main.session.clock.day = 5
	main.session.clock.seconds = DAY
	await finger.frames(30)
	var porter: Vector2 = tarry.porter_place()
	await _come(porter + Vector2(-6, 110), porter + Vector2(-6, 48))
	await _expect_talk("the porter tells about the dog")
	await _look("what the porter tells")
	await _finish_talk()
	main.session.clock.day = 6
	main.session.clock.seconds = EVENING
	tarry._put_at_post()
	await _come(Vector2(420, 560), Vector2(320, 560))
	await _until(func() -> bool: return tarry._looked_for > 1.2)
	await _look("the third evening", {"the dog": dog.call(), "the player": _player()})
	await _until(func() -> bool: return tarry._rules.is_along)
	for place: Vector2 in [Vector2(560, 560), Vector2(700, 560), Vector2(840, 566)]:
		await finger.walk_to(place)
	await finger.frames(60)
	await _look("it has sat down", {"the dog": dog.call(), "the player": _player()})
	_expect(tarry._rules.has_sat_down, "it sits down where the town ends")
	await finger.walk_to(Vector2(850, 594))
	await _push_until(Vector2.RIGHT, func() -> bool: return tarry._rules.is_left_behind())
	await finger.frames(40)
	await _look("back or on", {"the dog": dog.call(), "the player": _player()})
	for place: Vector2 in [Vector2(850, 594), Vector2(830, 566)]:
		await finger.walk_to(place)
	await finger.walk_to(tarry._dog.feet(), 60.0)
	await _until(func() -> bool: return main.dialogue.visible)
	await _until_name()
	await _look("its name")
	var board := main.dialogue._board
	_expect(await finger.tap_on(board._rows[3][3]), "DONE is there")
	for step in 90:
		if main.world.player.input_enabled and not tarry._busy:
			break
		await finger.tap_on_words()
	_expect(main.session.world_state.get_fact(&"befriended_tarrier"), "it travels along")
	await finger.walk_to(Vector2(700, 566))
	await _look("afterwards", {"the player": _player()})


func _until_name() -> void:
	for step in 12:
		if main.dialogue._entry.visible:
			await _settle_box()
			return
		await finger.tap_on_words()
	_expect(false, "it is given a name")


# --- Steps of the test ----------------------------------------------------------


func _start(facts: Array, seconds: float, more := {}) -> void:
	if main != null:
		main.free()
	main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", NAME)
	for fact: StringName in facts:
		main.session.world_state.set_fact(fact, true)
	for fact: StringName in more:
		main.session.world_state.set_fact(fact, more[fact])
	main.save_store = SaveStore.new(_folder.get_current_dir().path_join("%s.json" % _piece))
	if FileAccess.file_exists(main.save_store.path):
		DirAccess.remove_absolute(main.save_store.path)
	root.add_child(main)
	finger.main = main
	main.world._camera.position_smoothing_enabled = false
	main.session.clock.day = 2
	main.session.clock.seconds = seconds
	await finger.frames(5)
	# The first touch brings the controls.
	await finger.tap(root.get_visible_rect().size * Vector2(0.5, 0.3))
	_expect(main.touch_controls._ring.visible, "the ring is there")
	# The hint of the guide has been read by now, and the keys have been used.
	main.notice.text = ""
	main.session.world_state.set_fact(KeyLine.USED, (1 << KeyLine.KEYS.size()) - 1)


## Somebody walks up to it with the thumb. Everything around has its own test, so no wild
## creature comes in between.
func _come(from: Vector2, to: Vector2) -> void:
	main.world.place_player(from)
	for creature in main.world._creatures:
		creature.monitoring = false
	main.world._wild.set_physics_process(_piece == "dog")
	await finger.frames(5)
	_expect(await finger.walk_to(to), "the thumb leads to %s: %s" % [to, main.world.player.position])
	await finger.frames(5)


func _player() -> Rect2:
	return finger.around(main.world.player.position - Vector2(0, 24), Vector2(18, 30))


func _familiar() -> Rect2:
	var companion: Node2D = main.world.get_node("Familiar").companion
	return finger.around(companion.global_position - Vector2(0, 12) + companion.offset * Vector2(0, ExplorationWorld.PIXEL) + Vector2(0, 24), Vector2(21, 18))


func _creature(creature: Node2D) -> Rect2:
	return finger.around(creature.feet() - Vector2(0, 30), Vector2(33, 30))


func _expect_talk(label: String) -> void:
	_expect(await finger.press_hand(), "%s: the hand is there" % label)
	await finger.frames(4)
	_expect(main.dialogue.visible, label)


func _finish_talk() -> void:
	if finger.is_walking() and main.dialogue.visible:
		# The talk began while a thumb was on the ring, and the other one taps.
		var before := main.dialogue._message.text
		await finger.tap_on_words()
		_expect(not main.dialogue.visible or main.dialogue._message.text != before, "a tap goes on while the other thumb still rests where the ring was")
		finger.push(Vector2.ZERO)
	for step in 16:
		if not main.dialogue.visible:
			break
		if main.dialogue._options.get_child_count() > 0 or main.dialogue._entry.visible:
			return
		await finger.tap_on_words()
	_expect(not main.dialogue.visible, "the talk comes to an end")
	await finger.frames(3)


func _until_choice() -> void:
	for step in 8:
		if main.dialogue._options.get_child_count() > 0:
			await _settle_box()
			return
		await finger.tap_on_words()
	_expect(false, "there is a choice")


## A box takes no confirming key at first.
func _settle_box() -> void:
	await finger.frames(30)


func _choose(index: int) -> void:
	_expect(await finger.tap_on(main.dialogue._options.get_child(index)), "answer %d can be touched" % index)


func _until(reached: Callable, most := 2400) -> void:
	for step in most:
		if reached.call():
			return
		await physics_frame
	_expect(false, "after '%s' it comes to what was waited for" % _moment)


func _look(moment: String, seen: Dictionary[String, Rect2] = {}) -> void:
	_count += 1
	_moment = moment
	for fault in finger.hidden(seen) + finger.too_small():
		_expect(false, "%s: %s" % [moment, fault])
	_check_words(moment)
	if not _pictures.is_empty():
		for frame in 3:
			await process_frame
		RenderingServer.force_draw()
		root.get_texture().get_image().save_png("%s/%s-%02d-%s.png" % [_pictures, _piece, _count, moment.to_lower().replace(",", "").replace(" ", "-")])


func _check_words(moment: String) -> void:
	for fault in finger.lost_words():
		_expect(false, "%s: %s" % [moment, fault])


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL at %d x %d, %s: %s" % [form().x, form().y, _piece, label])
