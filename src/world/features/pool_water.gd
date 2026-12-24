extends WorldFeature
## The pool before and after the water decision: its water, its reeds, what
## lives there, and the tracks that tell what it needs.

const PLACE := Rect2(1518, 537, 288, 288)
## The player can wade along the shore of the full pool, but not through here.
const DEEP := Rect2(1587, 609, 153, 144)
const REEDS: Array[Vector2] = [Vector2(1578, 636), Vector2(1743, 639), Vector2(1740, 783)]
const TRACKS := Vector2(1815, 612)
const TRACKS_MIDDLE := TRACKS + Vector2(48, 36)
const REACH := 62.0
const NEWCOMER_PLACE := Vector2(1587, 831)
const NEWCOMER_REACH := 84.0

const TRACKS_NEED: PackedStringArray = [
	"Small webbed prints go round and round the last of the water. Some lead away, stop in the dry grass and turn back.",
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
	_clear_place()
	WorldArt.lay(self, WorldArt.generated("newt_tracks"), TRACKS).z_index = -1
	session.world_state.changed.connect(_on_fact_changed)
	_show_state()


func interact(player_position: Vector2) -> bool:
	if _newcomer != null and _newcomer.interact():
		return true
	if player_position.distance_to(TRACKS_MIDDLE) > REACH:
		return false
	dialogue.say("Webbed prints", _tracks_lines())
	return true


func blocks(position_value: Vector2) -> bool:
	return WaterDecision.made(session.world_state) == WaterDecision.POOL and DEEP.has_point(position_value)


func _tracks_lines() -> PackedStringArray:
	var goes_to := WaterDecision.made(session.world_state)
	if goes_to == WaterDecision.UNDECIDED:
		return TRACKS_NEED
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
			_draw_pool("pool_dry", "reeds_dry")
			_send_newts_away()
		WaterDecision.POOL:
			_draw_pool("pool_full", "reeds_green")
			_add_newcomer()
		_:
			# Until then the pool belongs to the feature that clears it, if there is one.
			if world.get_node_or_null(^"Pool") == null:
				_draw_pool("pool_low", "reeds_choked")


func _draw_pool(basin: String, reeds: String) -> void:
	# At the top of the world, so that it lies behind all that stands.
	var ground := Node2D.new()
	_shown.add_child(ground)
	WorldArt.lay(ground, WorldArt.generated(basin), PLACE.position)
	for feet in REEDS:
		WorldArt.stand(_shown, WorldArt.generated(reeds), feet)


func _send_newts_away() -> void:
	var newt := world.creature_named("Brackenewt")
	if newt != null:
		newt.hide()
		newt.monitoring = false
		newt.process_mode = Node.PROCESS_MODE_DISABLED
	var clearing := world.get_node_or_null(^"Pool") as WorldFeature
	if clearing != null:
		clearing.hide()


## The grown form of the newts has not been seen here until the water is back.
func _add_newcomer() -> void:
	var definition := ContentCatalog.creature(&"mirewarden")
	_newcomer = VisibleCreature.new()
	_newcomer.name = "Newcomer"
	_newcomer.creature_name = definition.species_name
	_newcomer.behavior = definition.behavior
	_newcomer.creature_texture = definition.battle_texture
	_newcomer.position = NEWCOMER_PLACE
	_newcomer.approached.connect(world.encounter_requested.emit)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = NEWCOMER_REACH
	shape.shape = circle
	_newcomer.add_child(shape)
	_shown.add_child(_newcomer)


## Shrubs that grew where the pool is.
func _clear_place() -> void:
	var shrubs := world.get_node_or_null(^"FernwoodShrubs") as TileMapLayer
	if shrubs == null:
		return
	for cell in shrubs.get_used_cells():
		var corner := Vector2(cell * ExplorationWorld.GRID_SIZE)
		if PLACE.intersects(Rect2(corner, Vector2.ONE * ExplorationWorld.GRID_SIZE)):
			shrubs.erase_cell(cell)
