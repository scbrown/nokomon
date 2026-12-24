extends WorldFeature
## The old sluice at the spring, where the player decides who gets the water.
## Roots close the way to it until the guardian is calm.

const FEET := Vector2(2721, 513)
const REACH := 90.0
## A row of trees from top to bottom with one gap, which the roots close.
const WALL := Rect2(2544, 0, 96, ExplorationWorld.WORLD_SIZE.y)
const GAP_TOP := 400.0
const GAP_BOTTOM := 610.0
const TREES: Array[Vector2] = [
	Vector2(2601, 78), Vector2(2580, 183), Vector2(2604, 288), Vector2(2592, 393),
	Vector2(2592, 900), Vector2(2607, 999), Vector2(2583, 1086),
]
const ROOTS_REACH := 80.0
const TREE_ROWS: Array[String] = ["top", "middle", "foot"]
const TREE_PART := "res://assets/gen/godot/hollow_trunk_%s_%s.tres"
const ROOT: Texture2D = preload("res://assets/gen/godot/hollow_roots.tres")
const ROOT_END: Texture2D = preload("res://assets/gen/godot/hollow_roots_end.tres")
## Across the gap, from the middle of the wall.
const ROOT_COLUMNS: Array[float] = [-39, -12, 15, 39]
const TILE := 32 * ExplorationWorld.PIXEL
const RIVAL_DISTANCE := 96.0

const CLOSED: PackedStringArray = [
	"Roots have closed the way, too thick to climb. Water runs somewhere behind them.",
	"They tighten when you touch them. Whoever keeps this place is not calm.",
]
const SPEAKER := "Old sluice"
const EXPLANATION: PackedStringArray = [
	"One spring, two dry channels. One sign shows a house, the other a reed leaf. The lever still moves.",
	"To the town: the mill turns and the garden lives. The pool dries out, and its wild Brackenewts are gone.",
	"To the pool: it has water again, and what lives there can stay. The mill stands still, and the mill keeper has to leave.",
	"There is not enough water for both. Once a gate is open, the lever will not move again.",
]
const QUESTION := "Where should the water go?"
const CONFIRM := {
	WaterDecision.TOWN: ["Send the water to the town? The pool will dry out for good.", "Yes, to the town"],
	WaterDecision.POOL: ["Send the water back to the pool? The mill will stand still for good.", "Yes, back to the pool"],
}
const DECIDED := {
	WaterDecision.TOWN: "The lever has rusted fast. The water runs down to the town.",
	WaterDecision.POOL: "The lever has rusted fast. The water runs back to the pool.",
}
const PICTURE := {
	WaterDecision.UNDECIDED: "sluice_shut",
	WaterDecision.TOWN: "sluice_town",
	WaterDecision.POOL: "sluice_pool",
}

var _gate: Sprite2D
var _roots: Array[Sprite2D] = []


func setup() -> void:
	y_sort_enabled = true
	for feet in TREES:
		_plant_tree(feet)
	for index in ROOT_COLUMNS.size():
		_grow_root(ROOT_COLUMNS[index], index % 2 == 0)
	_gate = WorldArt.stand(self, WorldArt.generated("sluice_shut"), FEET)
	session.world_state.changed.connect(func(_key: StringName) -> void: _show_state())
	_show_state()


func interact(player_position: Vector2) -> bool:
	if not _is_open():
		if not _is_at_roots(player_position):
			return false
		dialogue.say("Roots", CLOSED)
		return true
	if player_position.distance_to(FEET) > REACH:
		return false
	var goes_to := WaterDecision.made(session.world_state)
	if goes_to == WaterDecision.UNDECIDED:
		_decide()
	else:
		dialogue.say(SPEAKER, [DECIDED[goes_to]])
	return true


func blocks(position_value: Vector2) -> bool:
	if not WALL.has_point(position_value):
		return false
	return not _is_open() or position_value.y < GAP_TOP or position_value.y > GAP_BOTTOM


func _is_open() -> bool:
	return bool(session.world_state.get_fact(&"guardian_calmed"))


func _is_at_roots(player_position: Vector2) -> bool:
	return (
		player_position.y >= GAP_TOP and player_position.y <= GAP_BOTTOM
		and absf(player_position.x - WALL.get_center().x) <= WALL.size.x / 2 + ROOTS_REACH
	)


func _decide() -> void:
	await dialogue.say(SPEAKER, EXPLANATION)
	var picked := await dialogue.choose(QUESTION, ["To the town", "Back to the pool", "Leave it for now"])
	if picked == 2:
		return
	var goes_to: String = [WaterDecision.TOWN, WaterDecision.POOL][picked]
	# The careful answer comes first, so that pressing on by habit decides nothing.
	if await dialogue.choose(CONFIRM[goes_to][0], ["Not yet", CONFIRM[goes_to][1]]) == 0:
		return
	session.world_state.set_fact(WaterDecision.FACT, goes_to)
	session.save()
	await _react(goes_to)


func _react(goes_to: String) -> void:
	var familiar := WaterDecision.familiar_name(session.world_state)
	await dialogue.say(familiar, [WaterDecision.familiar_line(goes_to, familiar)])
	# The rival has followed the player up here, says his piece and goes.
	var beside := (world.player.position - Vector2(RIVAL_DISTANCE, 0)).snappedf(ExplorationWorld.PIXEL)
	var rival := WorldArt.person(self, "corin", beside, &"idle_right")
	await dialogue.say("Corin Vale", WaterDecision.rival_lines(goes_to))
	rival.queue_free()


func _show_state() -> void:
	_gate.texture = WorldArt.generated(PICTURE[WaterDecision.made(session.world_state)])
	for root in _roots:
		root.visible = not _is_open()


func _plant_tree(feet: Vector2) -> void:
	for row in TREE_ROWS.size():
		for column in 2:
			var part: Texture2D = load(TREE_PART % [TREE_ROWS[row], ["left", "right"][column]])
			var sprite := WorldArt.stand(self, part, feet)
			sprite.offset = Vector2((column - 1) * 32, (row - TREE_ROWS.size()) * 32)


## A root across the gap in two parts. Its thin end points down, or up.
func _grow_root(across: float, down: bool) -> void:
	var middle := Vector2(WALL.get_center().x + across, (GAP_TOP + GAP_BOTTOM) / 2)
	var direction := Vector2.DOWN if down else Vector2.UP
	for part: Texture2D in [ROOT, ROOT_END]:
		var sprite := WorldArt.lay(self, part, middle + direction * TILE * (-0.5 if part == ROOT else 0.5))
		sprite.centered = true
		sprite.rotation = direction.angle()
		_roots.append(sprite)
