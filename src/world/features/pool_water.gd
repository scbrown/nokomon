extends WorldFeature
## What the water decision does to the pool: it dries out, or something new
## comes to live there. Until then the tracks beside it tell what it needs.
## While there is water, pool.gd draws it.

const Pool := preload("res://src/world/features/pool.gd")
const TRACKS := Vector2(1824, 663)
const TRACKS_MIDDLE := TRACKS + Vector2(48, 36)
const TRACKS_MARK := Vector2(0, -30)
const REACH := 62.0
const NEWCOMER_PLACE := Vector2(1512, 852)
const NEWCOMER_REACH := 84.0
## Fully grown, so no weaker than a Brackenewt that grows up.
const NEWCOMER_LEVELS := Vector2i(8, 10)

const TRACKS_CHOKED := "Small webbed prints go round and round the last of the water. Some lead away, stop in the dry grass and turn back."
const TRACKS_CLEARED := "Small webbed prints go round and round the pool. The water is clear now, but it stands a little lower every day."
const TRACKS_NEED: PackedStringArray = [
	"No other water is near enough. When this pool is gone, the ones who made these prints are gone, too.",
	"The bed of a stream comes down from the Hollow. Nothing has run in it for a long time.",
]
const TRACKS_LATER := {
	WaterDecision.TOWN: "The mud has cracked into plates. There are no new prints.",
	WaterDecision.POOL: "Clear water, and new reeds along the bank. Among the small prints is one as wide as your hat.",
}
const FRIEND_LATER := {
	WaterDecision.TOWN: "%s stands at the edge for a long time and makes no sound.",
	WaterDecision.POOL: "%s slips in and comes up again on the other side.",
}

var _shown: Node2D
var _newcomer: VisibleCreature


func setup() -> void:
	y_sort_enabled = true
	WorldArt.lay(self, WorldArt.generated("newt_tracks"), TRACKS).z_index = -1
	session.world_state.changed.connect(_on_fact_changed)
	_show_state()


## Like the other wild creatures it stays away for a while after an encounter, and
## comes back when the player is not near.
func _physics_process(delta: float) -> void:
	if _newcomer == null or not _newcomer.is_away or not world.player.input_enabled:
		return
	_newcomer.away_seconds -= delta
	var distance := NEWCOMER_PLACE.distance_to(world.player.position)
	if _newcomer.away_seconds <= 0.0 and distance > WildCreatures.RETURN_DISTANCE:
		_newcomer.is_away = false
		_newcomer.show()


func mark_over(player_position: Vector2) -> Vector2:
	if _newcomer != null and _newcomer.is_in_reach(player_position):
		return _newcomer.mark_place()
	return TRACKS_MIDDLE + TRACKS_MARK if player_position.distance_to(TRACKS_MIDDLE) <= REACH else NOBODY


func interact(player_position: Vector2) -> bool:
	if _newcomer != null and _newcomer.is_in_reach(player_position):
		world.meet(_newcomer)
		return true
	if player_position.distance_to(TRACKS_MIDDLE) > REACH:
		return false
	dialogue.say("Webbed prints", _tracks_lines())
	return true


func _tracks_lines() -> PackedStringArray:
	var goes_to := WaterDecision.made(session.world_state)
	if goes_to == WaterDecision.UNDECIDED:
		var cleared: bool = session.world_state.get_fact(Pool.SNAGS_CLEARED, 0) >= Pool.SNAGS.size()
		return PackedStringArray([TRACKS_CLEARED if cleared else TRACKS_CHOKED]) + TRACKS_NEED
	var lines: PackedStringArray = [TRACKS_LATER[goes_to]]
	for friend in session.party:
		if friend.definition.id in [&"brackenewt", &"mirewarden"]:
			lines.append(FRIEND_LATER[goes_to] % friend.nickname)
			break
	return lines


func _on_fact_changed(key: StringName) -> void:
	if key == WaterDecision.FACT:
		_show_state()


func _show_state() -> void:
	if _shown != null:
		_shown.queue_free()
		_newcomer = null
	_shown = Node2D.new()
	_shown.y_sort_enabled = true
	add_child(_shown)
	match WaterDecision.made(session.world_state):
		WaterDecision.TOWN:
			_draw_dry_pool()
		WaterDecision.POOL:
			_add_newcomer()


func _draw_dry_pool() -> void:
	# At the top of the world, so that it lies behind all that stands.
	var ground := Node2D.new()
	_shown.add_child(ground)
	WorldArt.lay(ground, WorldArt.generated("pool_dry"), Pool.ORIGIN)
	for place in Pool.REED_PLACES:
		var reeds := WorldArt.generated("reeds_dry")
		var to_feet := Vector2(reeds.get_width() / 2.0, reeds.get_height()) * ExplorationWorld.PIXEL
		WorldArt.stand(_shown, reeds, Pool.ORIGIN + place + to_feet)


## The grown form of the newts has not been seen here until the water is back.
func _add_newcomer() -> void:
	var definition := ContentCatalog.creature(&"mirewarden")
	var spawn := SpawnDefinition.new()
	spawn.position = NEWCOMER_PLACE
	spawn.lowest_level = NEWCOMER_LEVELS.x
	spawn.highest_level = NEWCOMER_LEVELS.y
	_newcomer = VisibleCreature.new()
	_newcomer.spawn = spawn
	_newcomer.level = spawn.lowest_level
	_newcomer.name = "Newcomer"
	_newcomer.creature_name = definition.species_name
	_newcomer.behavior = definition.behavior
	_newcomer.creature_texture = definition.battle_texture
	_newcomer.position = NEWCOMER_PLACE
	_newcomer.add_to_group(VisibleCreature.WILD)
	_newcomer.approached.connect(_meet_newcomer.unbind(2))
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = NEWCOMER_REACH
	shape.shape = circle
	_newcomer.add_child(shape)
	_shown.add_child(_newcomer)


func _meet_newcomer() -> void:
	var met := _newcomer
	await world.start_encounter(met)
	met.leave(met.spawn.return_seconds)
