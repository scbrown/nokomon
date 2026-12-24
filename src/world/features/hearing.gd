extends WorldFeature
## What the player hears in the world: the place they are in, their own steps, wild
## creatures that notice them, the rain and the night, and the great moments. It only
## listens to what the other features do, so none of them has to know of it.

const Pool := preload("res://src/world/features/pool.gd")
## The pool is heard this far from its middle.
const POOL_MIDDLE := Pool.ORIGIN + Vector2.ONE * Pool.SIZE / 2
const POOL_REACH := 330.0
## Creatures call when they enter one of these states.
const CALLING: Array[CreatureBehavior.State] = [
	CreatureBehavior.State.NOTICE, CreatureBehavior.State.WATCH, CreatureBehavior.State.WARN,
]
## And then nobody does for so long.
const CALL_PAUSE := 4.0
## A foot comes down with every second picture of the walk.
const STEP_FRAMES := 2
## One foot sounds a little lower than the other.
const FEET_PITCHES: Array[float] = [1.0, 0.92]

## What each heavy thing sounds like when it gives way.
const HEAVY: Dictionary[String, StringName] = {
	"Boulder": &"world/push_moves", "DitchStone": &"world/push_moves",
	"DeadTree": &"world/tree_falls", "NurseLog": &"world/log_breaks",
}

## Under a roof, and under the leaves and the earth of the Hollow, the rain is far away
## and the night is not heard at all.
const COVERED: Array[StringName] = [&"clinic", &"hollow"]
const RAIN_ON_A_ROOF := 0.2
## Birds and people of these places are silent at night, when the night has its own sound.
## Water and a loose shutter go on.
const ASLEEP_AT_NIGHT: Array[StringName] = [&"town", &"fernwood", &"farmland"]
## The night among houses. Everywhere else it is that of Fernwood.
const TOWNS: Array[StringName] = [&"town", &"town_water", &"town_still"]
## Where the leaves drip after a shower.
const UNDER_TREES: Array[StringName] = [&"fernwood", &"farmland", &"pool_low", &"pool_full", &"pool_dry"]
## To see those who once were is another glow, from farther down.
const REVEALED_PITCH := 0.8
## Loudness changes in steps this small, so that nothing is set in every frame.
const LOUDNESS_STEP := 0.05
## So much is left of Fernwood's own sound after a day of nothing but battles.
const HUSHED := 0.35

var _planks: Array[Rect2] = []
var _states: Dictionary[VisibleCreature, CreatureBehavior.State] = {}
var _call_pause := 0.0
## The part of the day that was heard last.
var _part := WorldClock.Part.MORNING
var _place := &""


func setup() -> void:
	for thing in SceneryLayout.things():
		if thing[0] == "planks":
			var size := WorldScenery.picture("planks").get_size() * ExplorationWorld.PIXEL
			_planks.append(Rect2(Vector2(thing[1] - size.x / 2, thing[2] - size.y), size))
	for thing in FarmsLayout.ALWAYS:
		if thing[0] == "planks":
			var size := WorldScenery.picture("planks").get_size()
			_planks.append(FarmsLayout.area(Rect2(Vector2(thing[1] - size.x / 2, thing[2] - size.y), size)))
	world.player._sprite.frame_changed.connect(_on_player_frame)
	session.world_state.changed.connect(_on_fact_changed)
	session.rested.connect(Sound.play.bind(&"world/clinic"))
	world.get_node("Tracking").started.connect(Sound.play.bind(&"world/sniff"))
	world.get_node("Shelter").rustled.connect(Sound.play.bind(&"world/leaves"))
	world.get_node("Pond").splashed.connect(Sound.play.bind(&"world/snag", 1.25))
	for heavy in HEAVY:
		world.get_node(heavy).moved.connect(Sound.play.bind(HEAVY[heavy]))
		world.get_node(heavy).held.connect(Sound.play.bind(&"world/push_holds"))
	for gap: String in ["BankGap", "CleftGap", "SandGap", "AirLesson"]:
		world.get_node(gap).jumped.connect(func(is_carried: bool) -> void:
			Sound.play(&"world/glide_carries" if is_carried else &"world/glide_drops")
		)
		if gap != "AirLesson":
			world.get_node(gap).stepped_on.connect(Sound.play.bind(&"world/line_holds"))
	for place: String in ["Spirits", "Fen"]:
		world.get_node(place).came.connect(Sound.play.bind(&"world/spirit_comes"))
		world.get_node(place).went.connect(Sound.play.bind(&"world/spirit_goes"))
	world.get_node("Fen").moss_rose.connect(Sound.play.bind(&"world/moss_bears"))
	world.get_node("Fen").moss_sank.connect(Sound.play.bind(&"world/moss_sinks"))
	world.get_node("Tarry").barked.connect(Sound.play.bind(&"world/dog_bark"))
	world.get_node("Tarry").sniffed.connect(Sound.play.bind(&"world/dog_sniff"))
	world.get_node("Tarry").lay_down.connect(Sound.play.bind(&"world/dog_sigh"))
	world.get_node("Listening").asked.connect(Sound.play.bind(&"world/old_asks"))
	world.get_node("Listening").turned.connect(func(is_its: bool) -> void:
		Sound.play(&"world/crown_down" if is_its else &"world/crown_up")
	)
	world.get_node("OldRow").set_out.connect(Sound.play.bind(&"world/row_comes"))
	world.get_node("OldRow").fell_behind.connect(Sound.play_stream.bind(ContentCatalog.creature(OldTalk.DROVEWYRM).voice))
	_part = session.clock.part()
	session.clock.turned.connect(_on_clock_turned)
	Sound.play_music(&"")
	_listen()


func _process(delta: float) -> void:
	_listen()
	_call_pause = maxf(0.0, _call_pause - delta)
	for creature in world._wild.creatures:
		_hear(creature)


## Where the view is, not the player: the closing scene looks at other places.
func _listen() -> void:
	var ear := world.player.position
	var camera := get_viewport().get_camera_2d()
	if camera != null and camera.get_parent() != world.player:
		ear = camera.global_position
	_place = place_at(ear, session.world_state)
	var heard := heard_in(_place, session.clock)
	# Where everybody has gone into hiding, only the leaves are left of the birds.
	if _place == Habitats.FERNWOOD and heard.has(_place) and Habitats.ease_in(session, Habitats.FERNWOOD) == Habitats.Ease.HUSHED:
		heard[_place] = snappedf(heard[_place] * HUSHED, LOUDNESS_STEP)
	Sound.stay_among(heard)


## The place itself, and the rain and the night in it, each with how loud it is.
static func heard_in(place: StringName, clock: WorldClock) -> Dictionary[StringName, float]:
	var is_covered := place in COVERED
	var night := 0.0 if is_covered else clock.night()
	var rain := clock.rain() * (RAIN_ON_A_ROOF if is_covered else 1.0)
	var all: Dictionary[StringName, float] = {place: 1.0 - night if place in ASLEEP_AT_NIGHT else 1.0}
	all[&"night_town" if place in TOWNS else &"night_fernwood"] = night
	all[&"rain_light"] = rain
	all[&"rain_strong"] = 0.0 if is_covered else rain * clock.downpour()
	# The leaves let go of the water for as long as the puddles last.
	all[&"drops"] = clock.wetness() * (1.0 - clock.rain()) if place in UNDER_TREES else 0.0
	var result: Dictionary[StringName, float] = {}
	for sound in all:
		var loud := snappedf(all[sound], LOUDNESS_STEP)
		if loud > 0.0:
			result[sound] = loud
	return result


## The evening and the morning are heard once when they come, also from the bed.
func _on_clock_turned() -> void:
	if session.clock.part() == _part:
		return
	_part = session.clock.part()
	var loud := RAIN_ON_A_ROOF if _place in COVERED else 1.0
	match _part:
		WorldClock.Part.EVENING:
			Sound.play_far(&"world/evening", loud)
		WorldClock.Part.MORNING:
			Sound.play_far(&"world/morning", loud)


## The name of what is heard here.
static func place_at(ear: Vector2, world_state: WorldState) -> StringName:
	match ClinicInside.area_at(ear):
		ClinicInside.Area.ROOM:
			return &"clinic"
		ClinicInside.Area.SANCTUARY:
			return &"fernwood"
	# As far from everybody as the Hollow.
	if DenInside.has_place(ear) or IcehouseInside.has_place(ear):
		return &"hollow"
	if GladeInside.has_place(ear):
		return &"fernwood"
	if PondInside.has_place(ear):
		return &"pool_full"
	if FenInside.has_place(ear):
		return &"pool_low"
	if ExplorationWorld.is_at_farms(ear):
		return &"farmland"
	var goes_to := WaterDecision.made(world_state)
	if ear.distance_to(POOL_MIDDLE) < POOL_REACH:
		if goes_to == WaterDecision.TOWN:
			return &"pool_dry"
		var is_free: bool = world_state.get_fact(Pool.SNAGS_CLEARED, 0) >= Pool.SNAGS.size()
		return &"pool_full" if is_free or goes_to == WaterDecision.POOL else &"pool_low"
	if ear.x >= ExplorationWorld.HOLLOW_X:
		return &"hollow"
	if ear.x >= ExplorationWorld.SETTLEMENT_RIGHT:
		return &"fernwood"
	match goes_to:
		WaterDecision.TOWN:
			return &"town_water"
		WaterDecision.POOL:
			return &"town_still"
	return &"town"


func _on_player_frame() -> void:
	var sprite := world.player._sprite
	# Nobody hears boots on a line.
	if world.player.lift > 0.0 or not sprite.animation.begins_with("walk") or sprite.frame % STEP_FRAMES != 0:
		return
	var foot := sprite.frame / STEP_FRAMES % FEET_PITCHES.size()
	Sound.play(&"world/step_wood" if is_wood(world.player.position) else &"world/step_earth", FEET_PITCHES[foot])


func is_wood(place: Vector2) -> bool:
	if ClinicInside.area_at(place) == ClinicInside.Area.ROOM:
		return true
	if PondInside.has_place(place):
		return PondInside.is_wood(place)
	return _planks.any(func(planks: Rect2) -> bool: return planks.has_point(place))


func _hear(creature: VisibleCreature) -> void:
	if creature.behavior_rules == null:
		return
	var state := creature.behavior_rules.state
	var is_new: bool = _states.get(creature) != state
	_states[creature] = state
	if is_new and state in CALLING and _call_pause == 0.0 and not creature.is_away:
		_call_pause = CALL_PAUSE
		Sound.play_stream(ContentCatalog.creature(creature.creature_id()).voice)


func _on_fact_changed(key: StringName) -> void:
	match key:
		Pool.SNAGS_CLEARED:
			var is_last: bool = session.world_state.get_fact(key) >= Pool.SNAGS.size()
			Sound.play(&"world/pool_free" if is_last else &"world/snag")
		FarmsLayout.FOUND:
			Sound.play(&"world/landmark")
		_ when key in FarmsLayout.LANDMARKS:
			Sound.play(&"world/landmark")
		PathDecision.HERD_SEEN, PathDecision.HERD_SEEN_AGAIN, PathDecision.FACT:
			Sound.play(&"world/herd")
		PathDecision.PROPS, PathDecision.STONE, PathDecision.STAKES:
			Sound.play(&"world/snag")
		Pool.JOINED, &"befriended_galewit", &"befriended_frazel", &"befriended_drovewyrm", SlagWater.BEFRIENDED, &"befriended_tarrier":
			Sound.play(&"battle/friend")
		# Not yet when it goes home by itself, but when it greets the player there.
		&"tarrier_stays" when session.world_state.get_fact(key) == 2:
			Sound.play(&"battle/friend")
		&"adaptation_glow":
			Sound.play(&"world/glow")
		Familiar.BURROW_FACT, Familiar.TRACK_FACT, Familiar.SWIM_FACT, Familiar.MOVE_FACT, Familiar.GLIDE_FACT, Familiar.LISTEN_FACT:
			Sound.play(&"battle/friend")
		Familiar.REVEAL_FACT:
			Sound.play(&"world/glow", REVEALED_PITCH)
		&"graves_stone_laid":
			Sound.play(&"world/stone_laid")
		# Somebody very old sees that the player has understood.
		OldTalk.ANSWER, OldTalk.LINE_FOUND, RowWalk.WALKED:
			Sound.play(&"world/old_answers")
		SlagWater.DRUNK:
			if session.world_state.get_fact(key) >= SlagWater.Kind.CLEAR:
				Sound.play(&"world/pool_free")
		&"burrow_stones_cleared", &"tunnel_open", SlagWater.LIME_OPEN:
			Sound.play(&"world/snag")
		WaterDecision.FACT:
			var is_town := WaterDecision.made(session.world_state) == WaterDecision.TOWN
			Sound.play(&"world/water_town" if is_town else &"world/water_pool")
