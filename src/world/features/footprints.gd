extends WorldFeature
## Tracks in the forest: whoever leaves some leaves them where they really walk, and
## they fade as TrackLog says. On a hard path nobody sees them, but they are there.
##
## The moss south of the lower path keeps every step of the player, too. Whoever stands
## still there can watch a Mossling read them, one after the other, and tend each. The
## familiar reads along, and has learned to follow a track for good. Nobody battles
## here, and this Mossling is not one of those in src/data/spawns/, so the lesson waits
## whoever has been befriended before.

const SPECIES := &"mossling"
const PLAYER := &"player"
const BOOT := &"boot"
const MOSS := Rect2(1185, 885, 120, 168)
## A track that is more worn than this is only a scent.
const VISIBLE := 0.35
const SHADES := 0.25
const SHOW_EVERY := 0.25
## One in so many of a Mossbarrow's marks is a feather from its back.
const FEATHER_EVERY := 6
const FOREST := Rect2(0, 0, ExplorationWorld.HOLLOW_X, ExplorationWorld.WORLD_SIZE.y)

## The lesson. The Mossling reads the newest steps, from the oldest of these on, and
## comes no nearer than this.
const STEPS_AT_MOST := 8
const STEPS_AT_LEAST := 3
const SHY := 45.0
const CALM_SECONDS := 1.2
const TEND_SECONDS := 0.5
const WALK_SPEED := 62.0
const FADE_SPEED := 4.0
const SPROUT_SECONDS := 40.0

const LEARNED: PackedStringArray = [
	"The Mossling reads your steps from the first to the last. Where it has been, the moss stands up again.",
	"{name} has read them too, nose to the ground. It has learned to follow a track, for good.",
	"Stand still beside a track, and it goes ahead of you. Some walk only at night, and in the morning their prints still lie before the Hollow.",
]

var track_log := TrackLog.new()
var _pictures: Dictionary[TrackLog.Track, Sprite2D] = {}
var _until_shown := 0.0
var _familiar: WorldFeature
var _teacher: VisibleCreature
var _words := WorldWords.new()
## The steps that it reads now, and how many it has tended.
var _steps: Array[TrackLog.Track] = []
var _tended := 0
var _tending := 0.0
var _calm := 0.0


func setup() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_familiar = world.get_node("Familiar")
	WorldArt.lay(self, WorldArt.generated("moss_bed"), MOSS.position).z_index = WorldScenery.FLAT_Z
	_teacher = VisibleCreature.new()
	var definition := ContentCatalog.creature(SPECIES)
	_teacher.creature_name = definition.species_name
	_teacher.creature_texture = definition.battle_texture
	# It has nobody to notice, so it never starts a battle.
	_teacher.monitoring = false
	_teacher.self_modulate.a = 0.0
	_teacher.hide()
	add_child(_teacher)
	# Whoever reads the steps comes close, and is not to be covered.
	_words.above = -204.0
	add_child(_words)


func _physics_process(delta: float) -> void:
	if not world.player.input_enabled:
		return
	_words.pass_time(delta)
	_note_steps()
	_until_shown -= delta
	if _until_shown <= 0.0:
		_until_shown = SHOW_EVERY
		_show_tracks()
	if not session.familiar.follows_tracks():
		_teach(delta)
	_fade_teacher(delta)


func _note_steps() -> void:
	var now := TrackLog.time_of(session.clock)
	for creature in world._creatures:
		# Whoever goes home has its tracks laid already, see shelter.gd.
		if creature.is_away or creature.behavior_rules is HomewardBehavior:
			continue
		var kind := ContentCatalog.creature(creature.creature_id()).track
		if not kind.is_empty():
			track_log.walk(creature.spawn.id, kind, creature.feet(), now)
	if MOSS.has_point(world.player.position):
		track_log.walk(PLAYER, BOOT, world.player.position, now)


# --- What is seen -------------------------------------------------------------


func _show_tracks() -> void:
	var now := TrackLog.time_of(session.clock)
	track_log.forget_worn(now)
	for track: TrackLog.Track in _pictures.keys():
		if not _is_seen(track, now):
			_pictures[track].queue_free()
			_pictures.erase(track)
	for track in track_log.tracks:
		if not _is_seen(track, now):
			continue
		if not _pictures.has(track):
			_pictures[track] = _draw_track(track)
		var shade := snappedf(TrackLog.freshness(track, now), SHADES)
		if _pictures[track].modulate.a != shade:
			_pictures[track].modulate.a = shade


func _is_seen(track: TrackLog.Track, now: float) -> bool:
	return (
		track_log.tracks.has(track) and TrackLog.freshness(track, now) >= VISIBLE
		and FOREST.has_point(track.place) and WorldArt.is_near_view(self, track.place, 60.0)
		and WorldScenery.ground_around(track.place) != "PPPP"
	)


func _draw_track(track: TrackLog.Track) -> Sprite2D:
	var is_feather := track.kind == &"wet" and int(track.made * 10) % FEATHER_EVERY == 0
	var picture := WorldArt.lay(self, WorldArt.generated("track_feather" if is_feather else "track_%s" % track.kind), track.place)
	picture.centered = true
	picture.flip_h = track.is_left
	picture.z_index = WorldScenery.FLAT_Z
	if not is_feather:
		picture.rotation = track.quarter * TAU / 4
	return picture


# --- The lesson ---------------------------------------------------------------


func _teach(delta: float) -> void:
	var player := world.player
	if not MOSS.grow(SHY).has_point(player.position):
		_break_off("")
		return
	if player.velocity != Vector2.ZERO:
		_calm = 0.0
		if _tended > 0 or not _steps.is_empty():
			_break_off("It ducks into the ferns. Stand still and it will come back.")
		elif _readable().size() >= STEPS_AT_LEAST and _words._left <= 0.0:
			_say("The moss keeps every step you take.")
		return
	_calm += delta
	if _calm < CALM_SECONDS:
		return
	if _steps.is_empty():
		_steps = _readable()
		if _steps.size() < STEPS_AT_LEAST:
			_steps.clear()
			return
		_teacher.position = _steps[0].place - Vector2(0, VisibleCreature.GROUND)
	_say("Keep still. Somebody reads your steps.")
	_familiar_reads()
	_read_on(delta)


## The player's steps, oldest first, without those beside their boots.
func _readable() -> Array[TrackLog.Track]:
	var now := TrackLog.time_of(session.clock)
	var steps := track_log.tracks.filter(func(track: TrackLog.Track) -> bool:
		return (
			track.maker == PLAYER and TrackLog.freshness(track, now) > 0.0
			and track.place.distance_to(world.player.position) > SHY
		)
	)
	return steps.slice(-STEPS_AT_MOST)


func _read_on(delta: float) -> void:
	var step := _steps[_tended]
	var feet := _teacher.feet()
	if feet.distance_to(step.place) > 1.0:
		var to := feet.move_toward(step.place, WALK_SPEED * delta)
		_teacher.position = to - Vector2(0, VisibleCreature.GROUND)
		_teacher._pose(to.x > feet.x, Vector2i(0, -int(fmod(_calm, 0.3) > 0.15)), 1)
		return
	_tending += delta
	# Its nose goes down to the moss.
	_teacher.nod(_tending < TEND_SECONDS * 0.7)
	if _tending < TEND_SECONDS:
		return
	_tending = 0.0
	track_log.tracks.erase(step)
	_grow_sprout(step.place)
	_tended += 1
	if _tended == _steps.size():
		_learn()


## First it only looks on. Then it reads what the Mossling has read before it.
func _familiar_reads() -> void:
	var behind := _tended - _steps.size() / 2
	if behind <= 0:
		var side := -1.0 if world.player.position.x > MOSS.get_center().x else 1.0
		_familiar.send_to(self, world.player.position + Vector2(51 * side, 3), "idle_left" if side > 0 else "idle_right")
	else:
		_familiar.send_to(self, _steps[behind - 1].place, "sniff_down", "sniff")


func _learn() -> void:
	session.world_state.set_fact(Familiar.TRACK_FACT, true)
	session.journal.note_seen(SPECIES, "forest")
	session.journal.note_watched(SPECIES)
	session.save()
	_break_off("")
	_words.be_quiet()
	dialogue.say(session.familiar.called(), Array(LEARNED).map(func(line: String) -> String:
		return line.replace("{name}", session.familiar.called())
	))


func _break_off(words: String) -> void:
	if not _steps.is_empty():
		_familiar.call_back(self)
	_steps.clear()
	_tended = 0
	_tending = 0.0
	_calm = 0.0
	if not words.is_empty():
		_say(words)


func _fade_teacher(delta: float) -> void:
	var alpha := move_toward(_teacher.self_modulate.a, float(not _steps.is_empty()), FADE_SPEED * delta)
	if alpha != _teacher.self_modulate.a:
		_teacher.self_modulate.a = alpha
		_teacher.visible = alpha > 0.0


func _grow_sprout(place: Vector2) -> void:
	var sprout := WorldArt.lay(self, WorldArt.generated("track_sprout"), place)
	sprout.centered = true
	sprout.z_index = WorldScenery.FLAT_Z
	get_tree().create_timer(SPROUT_SECONDS).timeout.connect(sprout.queue_free)


func _say(line: String) -> void:
	_words.say(line, world.player.position)
