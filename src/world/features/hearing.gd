extends WorldFeature
## What the player hears in the world: the place they are in, their own steps, wild
## creatures that notice them, and the great moments. It only listens to what the
## other features do, so none of them has to know of it.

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

var _planks: Array[Rect2] = []
var _states: Dictionary[VisibleCreature, CreatureBehavior.State] = {}
var _call_pause := 0.0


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
	Sound.stay_in(place_at(ear, session.world_state))


## The name of what is heard here.
static func place_at(ear: Vector2, world_state: WorldState) -> StringName:
	match ClinicInside.area_at(ear):
		ClinicInside.Area.ROOM:
			return &"clinic"
		ClinicInside.Area.SANCTUARY:
			return &"fernwood"
	# As dark and as far from everybody as the Hollow.
	if DenInside.has_place(ear):
		return &"hollow"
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
	if not sprite.animation.begins_with("walk") or sprite.frame % STEP_FRAMES != 0:
		return
	var foot := sprite.frame / STEP_FRAMES % FEET_PITCHES.size()
	Sound.play(&"world/step_wood" if is_wood(world.player.position) else &"world/step_earth", FEET_PITCHES[foot])


func is_wood(place: Vector2) -> bool:
	if ClinicInside.area_at(place) == ClinicInside.Area.ROOM:
		return true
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
		Pool.JOINED, &"befriended_galewit":
			Sound.play(&"battle/friend")
		&"adaptation_glow":
			Sound.play(&"world/glow")
		Familiar.BURROW_FACT:
			Sound.play(&"battle/friend")
		&"burrow_stones_cleared", &"tunnel_open":
			Sound.play(&"world/snag")
		WaterDecision.FACT:
			var is_town := WaterDecision.made(session.world_state) == WaterDecision.TOWN
			Sound.play(&"world/water_town" if is_town else &"world/water_pool")
