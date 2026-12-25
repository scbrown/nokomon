extends SceneTree
## The old graves and the way over the fen, played with keys and a temporary save: an Ampust
## counts one more than there are stones, whoever stands still there sees whom it counts, the
## seventh stone is laid, and from dusk until the morning the first in the row goes over
## the fen and back. By day, and before the stone, nobody gets over, and nobody is left on
## the wrong side.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Ears := preload("res://tests/fixtures/ears.gd")
const Fen := preload("res://src/world/features/fen.gd")
const NAMED := {&"familiar_name": "Wick"}

var failures := 0
var _ears: Ears
var _folder: DirAccess
var _path: String
var _main: Main
var _familiar: WorldFeature
var _fen: WorldFeature
var _place: FenInside


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_ears = Ears.new()
	_rules()
	_folder = DirAccess.create_temp("nokomon_fen_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _start(NAMED)
	await _way_in_and_out()
	await _nobody_crosses_by_day()
	await _lesson()
	await _learned_and_restarted()
	await _closed_where_the_gap_is_now()
	await _nobody_crosses_without_the_stone()
	await _stone()
	await _over()
	await _saved_over_there()
	await _left_behind()
	await _morning_on_the_way()
	await _without_an_ampust()
	_what_the_stone_says()
	_main.free()
	_folder = null
	print("fen: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- The rules alone -----------------------------------------------------------


func _rules() -> void:
	_expect(FenInside.NEAR_BANK.has_point(FenWalk.WAY[0]) and FenInside.FAR_BANK.has_point(FenWalk.WAY[-1]), "the way leads from bank to bank")
	var walk := FenWalk.new()
	_expect(not walk.bears(FenWalk.WAY[1]), "without her there is no way")
	walk.advance(1.0, FenWalk.WAY[0] + Vector2(-200, 0), FenWalk.Bank.NEAR)
	_expect(not walk.is_under_way, "she does not go for somebody far off")
	walk.advance(0.1, FenWalk.WAY[0], FenWalk.Bank.NEAR)
	_expect(walk.is_under_way, "she goes with somebody who comes to her")
	for step in 200:
		walk.advance(0.05, FenWalk.WAY[0], FenWalk.Bank.NEAR)
		if walk.is_waiting:
			break
	_expect(walk.is_waiting and walk.walked < 160.0, "she waits for whoever stays behind: %s" % walk.walked)
	_expect(walk.bears(FenWalk.place_at(walk.walked - FenWalk.HEEL)) and not walk.bears(FenWalk.place_at(walk.walked)), "the moss bears behind her, not before her")
	_expect(not walk.bears(FenWalk.place_at(20.0) + Vector2(40, 0)), "nor beside the way")
	for step in 200:
		walk.advance(0.05, FenWalk.WAY[0], FenWalk.Bank.NEAR)
		if not walk.is_under_way:
			break
	_expect(not walk.is_under_way and walk.walked == 0.0, "whoever stays on the bank has her back there")
	# There, with somebody always at her heels, and back again.
	for goal: FenWalk.Bank in [FenWalk.Bank.FAR, FenWalk.Bank.NEAR]:
		walk.begin_anew(FenWalk.Bank.NEAR if goal == FenWalk.Bank.FAR else FenWalk.Bank.FAR)
		walk.advance(0.05, walk.place(), walk.from)
		var left := false
		for step in 1000:
			walk.advance(0.05, walk.place(), -1)
			left = left or not walk.is_under_way
		_expect(not left, "nobody on the way loses it")
		_expect(walk.bears(walk.place()), "once she is over, the last step to the bank bears, too")
		walk.advance(0.05, walk.place(), goal)
		_expect(not walk.is_under_way and walk.from == goal, "on the bank it is over")
		walk.advance(0.05, walk.place(), goal)
		_expect(not walk.is_under_way, "and she does not turn round at once")
		if goal == FenWalk.Bank.FAR:
			walk.advance(0.05, FenInside.STONE + Vector2(0, 18), goal)
			_expect(not walk.is_under_way, "nobody is fetched away from the stone")
			walk.advance(0.05, walk.place(), goal)
			_expect(walk.is_under_way, "but whoever has read the stone is taken back")


# --- Before -------------------------------------------------------------------


func _way_in_and_out() -> void:
	_at_time(1, 200)
	_expect(_fen.mark_over(Fen.SIGN + Vector2(-30, 0)) != WorldFeature.NOBODY, "the stone in the forest has a mark")
	await _go_in()
	_expect(_main.dialogue.visible, "the graves are described, once")
	await _finish_talk()
	_expect(_saved(Fen.FOUND) == true, "and it is saved")
	_expect(SaveStore.new(_path).load_save().player_position == FenInside.DOOR, "a game that is saved there goes on in front of it")
	_expect(not _main.world._wild.is_physics_processing(), "nobody outside moves meanwhile")
	await _go_out()
	_expect(_main.world._wild.is_physics_processing(), "and then they do again")
	_expect(not _main.world.player.indoor_limits.is_valid(), "the world's own limits are back")
	_expect(_main.world._camera.limit_bottom == ExplorationWorld.WORLD_SIZE.y, "and its view")
	await _go_in()
	_expect(not _main.dialogue.visible, "nobody hears it twice")


## The moss says no along the whole bank, and nobody stands on a grave.
func _nobody_crosses_by_day() -> void:
	for x: float in [44, 120, 250, 300, 396]:
		_main.world.player.position = FenInside.at(Vector2(x, 372))
		await _walk("move_up", 60)
		_expect(FenInside.bank_at(_main.world.player.position) == FenWalk.Bank.NEAR, "nobody gets over at %s: %s" % [x, _at()])
	await _walk_to(FenInside.at(Vector2(300, 352)))
	_expect(_mark() != WorldFeature.NOBODY, "the edge has a mark: %s" % _at())
	await _press(KEY_F)
	_expect(_main.dialogue.visible, "and tells that somebody went on here")
	await _finish_talk()
	await _walk_to(FenInside.at(Vector2(126, 418)))
	await _press(KEY_F)
	_expect(_main.dialogue.visible, "the graves can be looked at")
	await _finish_talk()
	await _walk("move_up", 60)
	_expect(_at().y > 404.0, "nobody walks over a stone: %s" % _at())


# --- The lesson ---------------------------------------------------------------


func _lesson() -> void:
	_expect(_fen._ampust() == _main.session.party[0], "the player's own Ampust is the one that counts")
	await _walk_to(FenInside.at(Vector2(352, 430)))
	var said := {}
	for step in 1500:
		await physics_frame
		said[_fen._count_words.text] = true
	for number in Fen.NUMBERS:
		_expect(said.has(number), "it says %s" % number)
	_expect(not _main.session.familiar.shows_spirits(), "whoever is not there learns nothing")
	await _walk_to(FenInside.at(Vector2(268, 418)))
	await _until(func() -> bool: return _fen._still > 1.0, 1800)
	_expect(_fen._count == 6 and _fen._young.visible, "at seven there is somebody, faintly")
	_expect(_familiar._sender == _fen, "and the familiar sits there")
	await _walk("move_right", 8)
	_expect(_fen._still < 0.5, "a step, and nobody is there")
	_ears.forget()
	await _until(func() -> bool: return _main.session.familiar.shows_spirits(), 1800)
	_expect(_main.session.familiar.shows_spirits(), "whoever stands still sees the seventh")
	_expect(_main.session.familiar.frames() == Familiar.frames_of("_glow_reveal") or _main.session.familiar.frames() == Familiar.frames_of("_reveal"), "and it shows in its eyes")
	_expect(_ears.heard("world/spirit_comes") and not _ears.heard("world/herd"), "somebody comes who is no herd: %s" % [_ears.sounds])
	_expect(_saved(Familiar.REVEAL_FACT) == true and _saved(&"spirit_seen_young") == true, "and it is saved")
	_expect(_main.dialogue.visible, "the game explains it")
	_expect(_main.session.party.size() == 1 and not _main.battle.visible, "nobody joined, and nobody battled")
	await _finish_talk()
	await _physics(5)
	_expect(_familiar._sender == null, "the familiar comes along again")


func _learned_and_restarted() -> void:
	await _start()
	_expect(_main.world.player.position == FenInside.DOOR, "the game goes on in front of the graves")
	_expect(_main.session.familiar.shows_spirits(), "it still shows them")
	_expect(not _place.is_stone_laid, "the stone still lies at the edge of the fen")


func _closed_where_the_gap_is_now() -> void:
	for place: Vector2 in [Fen.SIGN_BASE.get_center(), Vector2(1647, 81), Vector2(1836, 60)]:
		_expect(_main.world._is_blocked(place), "something stands at %s now" % place)
		_main.world.place_player(place)
		_main.session.save()
		await _start()
		var woke := _main.world.player.position
		_expect(woke == Fen.DOOR and not _main.world._is_blocked(woke), "nobody wakes up inside it, but at %s" % woke)


# --- The stone ----------------------------------------------------------------


func _nobody_crosses_without_the_stone() -> void:
	_at_time(1, WorldClock.start_of(WorldClock.Part.EVENING) + 5)
	await _go_in()
	await _physics(120)
	_expect(_fen._lead.visible and _fen._young.visible, "at dusk both are there")
	_expect(_ears.heard("world/spirit_comes"), "and were heard to come: %s" % [_ears.sounds])
	await _walk_to(FenInside.at(Vector2(300, 362)))
	await _physics(300)
	_expect(not _ears.heard("world/moss_bears"), "no moss comes up: %s" % [_ears.sounds])
	_expect(not _place.walk.is_under_way and _place.walk.walked == 0.0, "but she does not set out")
	_expect(_fen._words.text == Fen.WAITS and _fen._words.visible, "and the game says why")
	await _walk("move_up", 60)
	_expect(FenInside.bank_at(_main.world.player.position) == FenWalk.Bank.NEAR, "nobody gets over: %s" % _at())


func _stone() -> void:
	await _walk_to(FenInside.at(Vector2(268, 418)))
	_expect(_mark() != WorldFeature.NOBODY, "the empty place has a mark: %s" % _at())
	await _press(KEY_F)
	_expect(_main.dialogue.visible, "and a question")
	await _press(KEY_F)
	await _finish_talk()
	_expect(not _fact(Fen.STONE_LAID), "the first answer changes nothing")
	await _moment()
	await _press(KEY_F)
	await _press(KEY_DOWN)
	await _press(KEY_F)
	_expect(_ears.heard("world/stone_laid") and not _ears.heard("world/landmark"), "it is heard to lie there: %s" % [_ears.sounds])
	_expect(_saved(Fen.STONE_LAID) == true, "the second one lays the stone, and that is saved")
	_expect(_place._seventh.global_position.distance_to(FenInside.at(FenInside.SEVENTH)) < 60.0, "which can be seen")
	await _finish_talk()


# --- Over, and back -----------------------------------------------------------


func _over() -> void:
	await _walk_to(FenInside.at(Vector2(300, 370)))
	await _until(func() -> bool: return _main.dialogue.visible, 600)
	_expect(_saved(&"spirit_seen_lead") == true, "the first in the row is written down")
	_ears.forget()
	await _finish_talk()
	await _follow(FenWalk.Bank.FAR)
	_expect(_ears.sounds.count("world/moss_bears") == 1 and _ears.sounds.count("world/moss_sinks") == 1, "the moss bears once and lets go once: %s" % [_ears.sounds])
	_expect(_ears.sounds.find("world/moss_bears") < _ears.sounds.find("world/moss_sinks"), "in this order")
	_expect(FenInside.bank_at(_main.world.player.position) == FenWalk.Bank.FAR, "whoever follows her gets over: %s" % _at())
	_expect(_main.dialogue.visible and _saved(Fen.CROSSED) == true, "and it is saved")
	await _finish_talk()
	await _walk_to(FenInside.at(Vector2(306, 84)))
	await _until(func() -> bool: return _fen._lead_place == FenInside.HOLLOW and _fen._young_place == FenInside.SMALL_HOLLOW, 600)
	_expect(_fen._lead_place == FenInside.HOLLOW and _fen._young_place == FenInside.SMALL_HOLLOW, "both lie down in their hollows")
	_expect(_fen._firm.max() == 0.0, "and the moss has gone under")
	_expect(_mark() != WorldFeature.NOBODY, "the stone has a mark: %s" % _at())
	await _press(KEY_F)
	_expect(_main.dialogue.visible and _saved(Fen.STONE_READ) == true, "it can be read")
	await _finish_talk()
	# Even by day.
	_at_time(2, 200)
	await _physics(60)
	_expect(_fen._lead.visible, "she stays as long as somebody is there")
	await _walk_to(FenInside.at(Vector2(250, 96)))
	await _follow(FenWalk.Bank.NEAR)
	_expect(FenInside.bank_at(_main.world.player.position) == FenWalk.Bank.NEAR, "and brings them back: %s" % _at())
	await _walk_to(FenInside.at(Vector2(352, 430)))
	_expect(_ears.heard("world/spirit_goes"), "she is heard to go: %s" % [_ears.sounds])
	await _until(func() -> bool: return not _fen._lead.visible, 300)
	_expect(not _fen._lead.visible, "then she is gone until dusk")
	_ears.forget()
	await _go_out()
	_expect(not _ears.heard("world/spirit_goes"), "nobody is heard to go when the player leaves: %s" % [_ears.sounds])


func _saved_over_there() -> void:
	_at_time(2, WorldClock.start_of(WorldClock.Part.NIGHT) + 5)
	await _go_in()
	await _walk_to(FenInside.at(Vector2(300, 370)))
	await _follow(FenWalk.Bank.FAR)
	_expect(not _main.dialogue.visible, "nobody explains it again")
	_expect(_main.session.save(), "it saves over there")
	await _start()
	_expect(_main.world.player.position == FenInside.DOOR, "and goes on in front of the graves")
	_expect(_place.is_stone_laid, "with the stone where it was laid")


func _left_behind() -> void:
	await _go_in()
	await _walk_to(FenInside.at(Vector2(300, 370)))
	await _until(func() -> bool: return _place.walk.is_under_way, 300)
	await _until(func() -> bool: return _place.walk.is_waiting, 600)
	_ears.forget()
	_expect(_place.walk.is_waiting, "she waits for somebody who stays on the bank")
	await _until(func() -> bool: return not _place.walk.is_under_way, 600)
	_expect(_place.walk.walked == 0.0, "and comes back")
	_expect(_ears.heard("world/moss_sinks"), "and the moss goes under: %s" % [_ears.sounds])
	await _follow(FenWalk.Bank.FAR, 200.0)
	var player := _main.world.player
	_expect(FenInside.bank_at(player.position) == -1, "half way over: %s" % _at())
	for way: String in ["move_left", "move_right", "move_up", "move_down"]:
		await _walk(way, 40)
		_expect(FenInside.bank_at(player.position) != -1 or _place.walk.bears(FenInside.inside(player.position)), "nobody sinks: %s" % _at())


func _morning_on_the_way() -> void:
	await _walk_to(FenInside.at(Vector2(300, 370)))
	await _until(func() -> bool: return not _place.walk.is_under_way, 900)
	await _follow(FenWalk.Bank.FAR, 200.0)
	_at_time(3, 10)
	await _follow(FenWalk.Bank.FAR)
	_expect(FenInside.bank_at(_main.world.player.position) == FenWalk.Bank.FAR, "whoever is on the way when it gets day arrives: %s" % _at())


## Everybody can learn it, and every answer about the old path has its line.
func _without_an_ampust() -> void:
	await _start(NAMED, &"mossling")
	await _go_in()
	_expect(_main.dialogue.visible, "a stranger counts for whoever has none")
	await _finish_talk()
	await _walk_to(FenInside.at(Vector2(268, 418)))
	await _until(func() -> bool: return _main.session.familiar.shows_spirits(), 2400)
	_expect(_main.session.familiar.shows_spirits(), "and it is learned all the same")
	await _finish_talk()


func _what_the_stone_says() -> void:
	for answer: String in [PathDecision.UNDECIDED, PathDecision.THROUGH, PathDecision.AROUND, PathDecision.LANE]:
		_expect(Fen.STONE_AFTER.has(answer), "the stone knows the answer '%s'" % answer)


# --- Steps of the test --------------------------------------------------------


func _go_in() -> void:
	_main.world.place_player(FenInside.DOOR + Vector2(0, 12))
	await _physics(3)
	Input.action_press("move_up")
	await _until(func() -> bool: return _fen._is_inside)
	Input.action_release("move_up")
	await _physics(20)
	_expect(FenInside.has_place(_main.world.player.position), "walking up between the trees leads to the graves")


func _go_out() -> void:
	await _walk_to(FenInside.at(Vector2(352, 440)))
	Input.action_press("move_down")
	await _until(func() -> bool: return not _fen._is_inside)
	Input.action_release("move_down")
	await _physics(20)
	_expect(_main.world.player.position.distance_to(FenInside.DOOR) < 60.0, "and down leads back to Fernwood: %s" % _main.world.player.position)


## Behind the first in the row until the player is on that bank, or she is so far along.
func _follow(bank: FenWalk.Bank, so_far := INF) -> void:
	var walk := _place.walk
	for step in 3000:
		var here := FenInside.bank_at(_main.world.player.position)
		if here == bank and not walk.is_under_way or walk.walked >= so_far:
			break
		var on_way := FenWalk.nearest(FenInside.inside(_main.world.player.position))
		var ahead := 14.0 if bank == FenWalk.Bank.FAR else -14.0
		_hold(FenInside.at(FenWalk.place_at(on_way + ahead)), 4.0)
		await physics_frame
	_hold(_main.world.player.position, 4.0)
	await _physics(2)


func _hold(place: Vector2, near: float) -> void:
	var way := place - _main.world.player.position
	for action: String in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(action)
	if absf(way.x) > near:
		Input.action_press("move_right" if way.x > 0.0 else "move_left")
	if absf(way.y) > near:
		Input.action_press("move_down" if way.y > 0.0 else "move_up")


func _walk_to(place: Vector2) -> void:
	for step in 900:
		if place.distance_to(_main.world.player.position) < 8.0:
			break
		_hold(place, 4.0)
		await physics_frame
	_hold(_main.world.player.position, 4.0)
	await _physics(2)


## Where the mark hangs for the player as they stand, as the world asks for it.
func _mark() -> Vector2:
	return _main.world.mark_place()


## Where the player is, in source pixels.
func _at() -> Vector2:
	return FenInside.inside(_main.world.player.position)


func _at_time(day: int, seconds: float) -> void:
	_main.session.clock.day = day
	_main.session.clock.seconds = seconds


func _start(facts := {}, first := &"ampust") -> void:
	if _main != null:
		_main.free()
	if not facts.is_empty():
		var session := GameSession.new()
		session.store = SaveStore.new(_path)
		session.party.append(CreatureInstance.new(ContentCatalog.creature(first), 5))
		for fact: StringName in facts:
			session.world_state.set_fact(fact, facts[fact])
		session.save()
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_path)
	root.add_child(_main)
	await _settle()
	_familiar = _main.world.get_node("Familiar")
	_fen = _main.world.get_node("Fen")
	_place = _fen._fen


func _fact(id: StringName) -> bool:
	return _main.session.world_state.get_fact(id) == true


func _saved(id: StringName) -> Variant:
	return SaveStore.new(_path).load_save().world.get_fact(id)


func _finish_talk() -> void:
	for press in 12:
		if not _main.dialogue.visible:
			return
		await _press(KEY_F)
	_expect(false, "the talk comes to an end")


func _until(reached: Callable, most := 720) -> void:
	for frame in most:
		if reached.call():
			return
		await physics_frame


func _walk(action: String, frames: int) -> void:
	Input.action_press(action)
	await _physics(frames)
	Input.action_release(action)
	await _physics(1)


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _settle() -> void:
	await process_frame
	await process_frame


func _physics(frames: int) -> void:
	for frame in frames:
		await physics_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)

## Whoever has just talked answers the same player again only a moment later.
func _moment() -> void:
	for frame in ceili(ExplorationWorld.TALKED_SECONDS * 60) + 1:
		await process_frame
