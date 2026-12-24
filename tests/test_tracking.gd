extends SceneTree
## Tracks and the familiar's nose. First the rules of TrackLog alone: tracks grow old,
## rain washes them away, Kilnvole's lie there in the morning. Then the main scene with a
## temporary save: the lesson on the moss, a way that is followed to its end, a careful
## and a careless visit, a restart, and somebody who never learns it.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Footprints := preload("res://src/world/features/footprints.gd")
const Shelter := preload("res://src/world/features/shelter.gd")
const DAY := WorldClock.DAY_SECONDS
## Beside the tracks before the Hollow.
const AT_TRACKS := Vector2(1860, 760)
const PATH_EDGE := Vector2(1812, 760)

var failures := 0
var _folder: DirAccess
var _path: String
var _main: Main
var _familiar: WorldFeature
var _footprints: WorldFeature
var _tracking: WorldFeature
var _shelter: WorldFeature


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_test_rules()
	_folder = DirAccess.create_temp("nokomon_tracking_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _start()
	await _never_learned()
	await _real_steps()
	await _lesson()
	await _old_and_washed()
	await _follow()
	await _careless()
	await _careful()
	await _restart()
	await _goes_home()
	_main.free()
	_folder = null
	print("tracking: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- The rules ----------------------------------------------------------------


func _test_rules() -> void:
	var log_book := TrackLog.new()
	# Dry: the first morning has no rain before second 390.
	for step in 5:
		log_book.walk(&"a", &"soot", Vector2(100 + 30 * step, 100), 10.0 + step)
	_expect(log_book.tracks.size() == 4, "a track for every stride: %d" % log_book.tracks.size())
	var first := log_book.tracks[0]
	_expect(first.quarter == 1 and first.is_left != log_book.tracks[1].is_left, "toes to the right, one foot after the other")
	_expect(log_book.walk(&"a", &"soot", Vector2(900, 100), 16.0) == null, "nobody leaves a track where they were put")
	var life: float = TrackLog.KINDS[&"soot"].life
	_expect(TrackLog.freshness(first, first.made) == 1.0, "new")
	_expect(is_equal_approx(TrackLog.freshness(first, first.made + life / 2), 0.5), "half as fresh after half its life")
	_expect(TrackLog.freshness(first, first.made + life) == 0.0, "gone")
	_expect(TrackLog.freshness(first, first.made - 1) == 0.0, "not yet made")
	_expect(log_book.freshest(Vector2(160, 100), 200, 20.0).made == 14.0, "the freshest one first")
	_expect(log_book.freshest(Vector2(160, 100), 200, 20.0, [&"a"]) == null, "but not of somebody who is left out")
	_expect(log_book.freshest(Vector2(600, 100), 200, 20.0) == null, "and not from far away")
	_expect(log_book.after(first, 20.0).made > first.made, "then on the way it went")
	_expect(log_book.after(log_book.tracks[-1], 20.0) == null, "until it ends")
	log_book.forget_worn(20.0 + life)
	_expect(log_book.tracks.is_empty(), "old ones are forgotten")

	var shower := WorldClock.SHOWERS[0]
	_expect(TrackLog.rained(0, DAY) == shower.y - shower.x, "one shower on the first day")
	_expect(TrackLog.rained(shower.x + 5, shower.x + 9) == 4.0, "a part of it")
	_expect(TrackLog.rained(-30, 60) == 0.0, "none in the first night")
	for kind: StringName in [&"soot", &"moss", &"press", &"ash", &"boot"]:
		var dry := _track(kind, shower.x - 1)
		_expect(TrackLog.freshness(dry, shower.x) > 0.9, "%s before the rain" % kind)
		_expect(TrackLog.freshness(dry, shower.x + TrackLog.WASH_SECONDS) == 0.0, "%s is washed away" % kind)
	var deep := _track(&"wet", shower.x + 1)
	_expect(TrackLog.freshness(deep, shower.y) > 0.9, "water stands in the deep ones as long as it rains")
	_expect(TrackLog.freshness(deep, shower.y + 120) == 0.0, "and they dry afterwards")
	for species in ContentCatalog.creatures():
		_expect(species.track.is_empty() or TrackLog.KINDS.has(species.track), "%s leaves a known track" % species.id)
		if not species.track.is_empty():
			_expect(ResourceLoader.exists("res://assets/gen/track_%s.png" % species.track), "with a picture")


func _track(kind: StringName, made: float) -> TrackLog.Track:
	var track := TrackLog.Track.new()
	track.kind = kind
	track.made = made
	return track


# --- In the world -------------------------------------------------------------


## The story does not need it, and the way in is not told to anybody.
func _never_learned() -> void:
	_at_time(1, 20)
	_main.world.place_player(AT_TRACKS + Vector2(0, 40))
	await _walk("move_up", 8)
	await _physics(240)
	_expect(not _tracking.is_following(), "without the lesson it follows nothing")
	_expect(_familiar._sender == null, "and stays with the player")
	_expect(_seen(Shelter.SPAWN) > 3, "the prints are there for everybody: %d" % _seen(Shelter.SPAWN))
	_main.world.place_player(Shelter.DOOR)
	_expect(_shelter.mark_over(Shelter.DOOR) == WorldFeature.NOBODY, "no mark gives the bushes away")
	await _press(KEY_F)
	await _finish_talk()
	await _walk("move_down", 60)
	_expect(not GladeInside.has_place(_main.world.player.position), "nobody gets through the bushes")
	_expect(_main.world.player.position.y < Shelter.BUSH.y, "which are as thick as the rest: %s" % _main.world.player.position)
	var state := WorldState.new()
	for fact: StringName in [&"adaptation_glow", &"brackenewt_joined", &"rival_beaten"]:
		state.set_fact(fact, true)
	state.set_fact(&"familiar_name", "Wick")
	var party: Array[CreatureInstance] = []
	for index in 5:
		party.append(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 20))
	_expect(StoryGuide.step(party, state) == StoryGuide.HOLLOW, "the way into the Hollow does not wait for it")
	state.set_fact(&"guardian_calmed", true)
	_expect(StoryGuide.step(party, state) == StoryGuide.SLUICE, "nor does the sluice")


## Tracks lie where a creature has really walked.
func _real_steps() -> void:
	_at_time(1, 60)
	var walker: VisibleCreature
	for creature in _main.world._creatures:
		if creature.spawn.id == &"cindervole":
			walker = creature
	_main.world.place_player(walker.feet() + Vector2(0, 260))
	var places: Array[Vector2] = []
	for step in 900:
		await physics_frame
		places.append(walker.feet())
	var tracks: Array = _footprints.track_log.tracks.filter(func(track: TrackLog.Track) -> bool: return track.maker == &"cindervole")
	_expect(tracks.size() > 2, "it leaves some: %d" % tracks.size())
	for track: TrackLog.Track in tracks:
		if track.made < 61.0:
			continue
		var nearest := places.map(func(place: Vector2) -> float: return place.distance_to(track.place)).min() as float
		_expect(nearest < 10.0, "it was there: %s" % nearest)
	_expect(_footprints.track_log.tracks.all(func(track: TrackLog.Track) -> bool: return track.maker != &"gloamoth"), "who flies leaves none")


func _lesson() -> void:
	_at_time(1, 100)
	var moss := Footprints.MOSS
	_expect(not _main.world._is_blocked(moss.get_center()), "the moss is open ground")
	_main.world.place_player(Vector2(moss.get_center().x, moss.position.y - 20))
	await _physics(90)
	_expect(not _footprints._teacher.visible, "nobody comes without prints")
	await _walk("move_down", 42)
	_expect(_steps() >= 5, "the moss keeps the steps: %d" % _steps())
	_expect(not _footprints._teacher.visible, "nobody comes while the player walks")
	await _until(func() -> bool: return _footprints._tended > 0)
	_expect(_footprints._teacher.visible and _footprints._tended > 0, "a Mossling reads them")
	_expect(_familiar._sender == _footprints, "and the familiar watches")

	# A step sends it away, and the lesson begins again.
	await _walk("move_down", 6)
	_expect(_footprints._steps.is_empty() and _footprints._words.visible, "a step scares it, and the game says so")
	await _physics(30)
	_expect(not _footprints._teacher.visible, "it is gone")
	_expect(not _main.session.familiar.follows_tracks(), "nothing learned yet")
	await _walk("move_up", 30)
	var poses := {}
	for step in 1200:
		if _main.session.familiar.follows_tracks():
			break
		await physics_frame
		poses[String(_familiar.companion.animation).get_slice("_", 0)] = true
	_expect(_main.session.familiar.follows_tracks(), "it has learned to follow a track")
	_expect(poses.has("sniff"), "after reading along: %s" % [poses.keys()])
	_expect(_saved(Familiar.TRACK_FACT) == true, "and it is saved")
	_expect(_main.dialogue.visible, "the game explains it")
	_expect(_familiar.companion.sprite_frames == Familiar.frames_of("_track"), "and it shows")
	_expect(_main.session.journal.has_watched(&"mossling"), "the journal knows how a Mossling lives")
	_expect(_main.session.party.size() == 1 and not _main.battle.visible, "nobody joined, and nobody battled")
	await _finish_talk()
	await _physics(60)
	_expect(_familiar._sender == null, "it comes back")
	var whistle := ItemUse.answer(ContentCatalog.item(ItemUse.WHISTLE), _main.session.world_state, Vector2.ZERO)
	_expect(whistle.contains("nose"), "the whistle tells it: %s" % whistle)


## What the nose no longer finds.
func _old_and_washed() -> void:
	# Late in the morning the tracks of the night are too old.
	await _stand_at_tracks(1, 380)
	_expect(not _tracking.is_following(), "old tracks have no scent")
	_expect(_seen(Shelter.SPAWN) == 0, "and nobody sees them")
	# On the second day it rains in the morning.
	await _stand_at_tracks(2, 60)
	_expect(_tracking.is_following(), "before the rain there is one")
	_main.session.clock.seconds = WorldClock.SHOWERS[1].x + TrackLog.WASH_SECONDS + 1
	await _physics(20)
	_expect(not _tracking.is_following(), "the rain takes it away under the nose")
	_expect(_tracking._words.text.contains("rain"), "and the game says so: %s" % _tracking._words.text)
	_expect(_familiar._sender == null, "the familiar comes back")


func _follow() -> void:
	await _stand_at_tracks(5, 10)
	_expect(_tracking.is_following(), "it finds the tracks by itself")
	_expect(_tracking._track.maker == Shelter.SPAWN, "those of the night")
	var words: Label = _tracking._words
	var over: float = _main.world.player.position.y - words.get_global_rect().end.y
	_expect(words.visible and over > 40.0 and over < 130.0, "the words are over the player, clear of both: %s" % over)
	# It waits, and looks back.
	await _until(func() -> bool: return _tracking._waits)
	await _physics(20)
	_expect(_tracking._waits and String(_familiar.companion.animation).begins_with("idle_"), "it waits for the player")
	var waiting_at: Vector2 = _familiar.companion.position
	await _physics(60)
	_expect(_familiar.companion.position == waiting_at, "for as long as they need")
	_expect(_familiar.companion.position.distance_to(_main.world.player.position) < 200.0, "and is not far")
	# Whoever goes elsewhere is not left alone.
	_main.world.place_player(Vector2(1300, 500))
	await _physics(5)
	_expect(not _tracking.is_following(), "it gives up when the player leaves")
	# The hint only says "by the prints", so the edge of the path beside the pool will do.
	await _stand_at_tracks(5, 15, PATH_EDGE)
	_expect(_tracking.is_following(), "it finds them from the edge of the path, too")
	_main.world.place_player(Vector2(1300, 500))
	await _physics(5)
	# Now to the end.
	await _stand_at_tracks(5, 20)
	await _go_after()
	_expect(_fact(Shelter.OPEN) and _saved(Shelter.OPEN) == true, "at the end is the way through the bushes, and it is saved")
	_expect(_shelter._gap.visible and not _shelter._bush.visible, "which is seen now")
	_expect(_shelter.mark_over(Shelter.DOOR) != WorldFeature.NOBODY, "and has a mark")
	var inside := GladeInside.at(GladeInside.MAT.get_center())
	_expect(_shelter.mark_over(inside) != WorldFeature.NOBODY, "as the way out has")
	_expect(_shelter.mark_over(GladeInside.at(GladeInside.SLEEPER)) == WorldFeature.NOBODY, "but not the sleeper")
	await _finish_talk()


## Runs up to the pit.
func _careless() -> void:
	await _go_in()
	_expect(_shelter._is_asleep and _shelter._sleeper.visible, "Kilnvole is there")
	_expect(_main.dialogue.visible, "the game says how to walk here")
	await _finish_talk()
	Input.action_press("move_down")
	await _until(func() -> bool: return not _shelter._is_asleep)
	Input.action_release("move_down")
	await _physics(60)
	_expect(not _shelter._is_asleep and not _shelter._sleeper.visible, "whoever runs finds an empty nest")
	_expect(not _main.session.journal.has_sheltered(Shelter.SPECIES), "and has nothing to write down")
	await _physics(900)
	_expect(not _shelter._small.any(func(creature: VisibleCreature) -> bool: return creature.visible), "nobody small comes")
	_expect(not _main.battle.visible, "it does not battle")
	await _go_out()
	await _go_in()
	_expect(not _shelter._is_asleep, "it does not come back at once")
	await _go_out()


func _careful() -> void:
	_main.session.clock.seconds += Shelter.GONE_SECONDS
	await _go_in()
	_expect(_shelter._is_asleep, "later it is there again")
	await _finish_talk()
	var froze := false
	for walk in 6:
		await _walk("move_down", 30)
		froze = froze or _familiar._sender == _shelter
		await _physics(80)
	_expect(froze, "the familiar shows when to stop")
	_expect(_shelter._is_asleep, "with pauses it sleeps on")
	await _until(func() -> bool: return _main.dialogue.visible, 1200)
	var journal := _main.session.journal
	_expect(journal.has_sheltered(Shelter.SPECIES) and journal.has_watched(Shelter.SPECIES), "the journal has it")
	_expect(journal.how(Shelter.SPECIES).contains("asleep"), "met asleep: %s" % journal.how(Shelter.SPECIES))
	_expect(_shelter._small.all(func(creature: VisibleCreature) -> bool: return creature.visible), "whoever is patient sees more")
	_expect(_saved(Shelter.WATCHED) == true, "saved")
	await _finish_talk()
	_expect(_main.session.save(), "it saves inside")
	_expect(SaveStore.new(_path).load_save().player_position == Shelter.DOOR, "in front of the bushes")

	# In the evening it is still there, and at night it goes.
	_main.session.clock.seconds = WorldClock.start_of(WorldClock.Part.NIGHT)
	await _physics(60)
	_expect(not _shelter._sleeper.visible, "at night it goes out")
	await _go_out()
	_expect(not _main.world.player.indoor_limits.is_valid(), "the world's own limits are back")
	_expect(_main.world._camera.limit_bottom == ExplorationWorld.WORLD_SIZE.y, "and its view")
	_expect(_main.world._wild.is_physics_processing(), "and its creatures move")
	await _go_in()
	_expect(not _shelter._is_asleep, "and the nest is empty")
	await _go_out()


func _restart() -> void:
	_main.session.clock.day = 5
	_main.session.clock.seconds = 700
	_main.session.save()
	await _start()
	_expect(_main.session.familiar.follows_tracks(), "still learned after a restart")
	_expect(_familiar.companion.sprite_frames == Familiar.frames_of("_track"), "it still shows")
	_expect(_shelter._gap.visible, "the way is still open")
	_expect(_main.session.journal.has_sheltered(Shelter.SPECIES), "and written down")
	_main.session.clock.sleep_until(WorldClock.Part.MORNING)
	await _stand_at_tracks(6, 5)
	_expect(_tracking.is_following(), "there are tracks after a night that was slept through")
	for look in Familiar.looks():
		for direction: String in ["down", "up", "left", "right"]:
			_expect(Familiar.frames_of(look).get_frame_count("sniff_" + direction) == 2, "nose down to the %s, look '%s'" % [direction, look])
	# Clear of the den, the icehouse and the farms.
	var around := Rect2(GladeInside.at(GladeInside.AROUND.position), GladeInside.AROUND.size * GladeInside.PIXEL)
	for other: Rect2 in [
		Rect2(DenInside.at(DenInside.DARK.position), DenInside.DARK.size * DenInside.PIXEL),
		Rect2(IcehouseInside.at(IcehouseInside.DARK.position), IcehouseInside.DARK.size * IcehouseInside.PIXEL),
		FarmsLayout.AREA,
	]:
		_expect(not around.intersects(other), "the clearing keeps to its own ground")


## Whoever is still up sees it walk the way that its tracks tell.
func _goes_home() -> void:
	_at_time(5, 700)
	var walker: VisibleCreature = _shelter._walker
	_main.world.place_player(Vector2(1600, 780))
	await _physics(90)
	_expect(not walker.is_away, "at night it is at the edge of the Hollow")
	_main.session.clock.seconds = Shelter.LEAVES + 1
	await _physics(60 * 15)
	_expect(walker.behavior_rules is HomewardBehavior, "it goes home")
	var due := Shelter._place_at(_main.session.clock.seconds)
	_expect(walker.feet().distance_to(due) < 30.0, "on its way: %s, %s" % [walker.feet(), due])
	await _until(func() -> bool: return walker.is_away, 1200)
	_expect(walker.is_away and walker.feet().distance_to(Shelter.DOOR) < 40.0, "into the bushes: %s" % walker.feet())
	_expect(not walker.behavior_rules is HomewardBehavior, "and is its own again")


# --- Steps of the test --------------------------------------------------------


## Walks a little and then stands still beside the tracks before the Hollow.
func _stand_at_tracks(day: int, seconds: float, place := AT_TRACKS) -> void:
	_at_time(day, seconds)
	_main.world.place_player(place + Vector2(0, 40))
	await _physics(5)
	await _walk("move_up", 8)
	await _physics(90)


## As a player would: to where the familiar is, and wait there.
func _go_after() -> void:
	var player := _main.world.player
	for step in 3600:
		if _main.dialogue.visible or not _tracking.is_following():
			break
		var way: Vector2 = _familiar.companion.position - player.position
		for action: String in ["move_left", "move_right", "move_up", "move_down"]:
			Input.action_release(action)
		if way.length() > 60.0:
			if absf(way.x) > 12.0:
				Input.action_press("move_right" if way.x > 0.0 else "move_left")
			if absf(way.y) > 12.0:
				Input.action_press("move_down" if way.y > 0.0 else "move_up")
		await physics_frame
	for action: String in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(action)


func _go_in() -> void:
	_main.world.place_player(Shelter.DOOR + Vector2(0, -30))
	await _physics(3)
	Input.action_press("move_down")
	await _until(func() -> bool: return _shelter._is_inside)
	Input.action_release("move_down")
	await _physics(20)
	_expect(GladeInside.has_place(_main.world.player.position), "walking down leads into the clearing")


func _go_out() -> void:
	_main.world.player.position = GladeInside.at(GladeInside.BY_WAY_IN)
	Input.action_press("move_up")
	await _until(func() -> bool: return not _shelter._is_inside)
	Input.action_release("move_up")
	await _physics(20)
	_expect(_main.world.player.position.distance_to(Shelter.DOOR) < 40.0, "and up leads out again")


func _at_time(day: int, seconds: float) -> void:
	_main.session.clock.day = day
	_main.session.clock.seconds = seconds


## How many tracks of theirs are in the picture.
func _seen(maker: StringName) -> int:
	return _footprints._pictures.keys().filter(func(track: TrackLog.Track) -> bool: return track.maker == maker).size()


func _steps() -> int:
	return _footprints.track_log.tracks.filter(func(track: TrackLog.Track) -> bool: return track.maker == Footprints.PLAYER).size()


func _start() -> void:
	if _main != null:
		_main.free()
	else:
		var session := GameSession.new()
		session.store = SaveStore.new(_path)
		session.world_state.set_fact(&"familiar_name", "Wick")
		session.party.append(CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5))
		session.save()
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_path)
	root.add_child(_main)
	await _settle()
	_familiar = _main.world.get_node("Familiar")
	_footprints = _main.world.get_node("Footprints")
	_tracking = _main.world.get_node("Tracking")
	_shelter = _main.world.get_node("Shelter")


func _fact(id: StringName) -> bool:
	return _main.session.world_state.get_fact(id) == true


func _saved(id: StringName) -> Variant:
	return SaveStore.new(_path).load_save().world.get_fact(id)


func _finish_talk() -> void:
	for press in 10:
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
