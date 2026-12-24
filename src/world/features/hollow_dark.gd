extends WorldFeature
## The Hollow is too dark to enter until the familiar glows. Then a circle around
## the player and the familiar is lit, and the way in is open.
##
## The ground and the trees lie here twice, dark and lit, and a shader shows the
## lit ones only inside the circle. A shade over everything else keeps whatever
## other features put into the Hollow dark until the light reaches it. Where no
## light is, nobody has a shadow. A second circle, for a hole in the leaves, stays where it is.

const DARK: TileSet = preload("res://assets/gen/godot/hollow_dark_tileset.tres")
const LIT: TileSet = preload("res://assets/world/hollow_lit_tileset.tres")
const TILE := 32 * ExplorationWorld.PIXEL
const EDGE := ExplorationWorld.HOLLOW_X
const RADIUS := 270.0
## The trees along the edge stand this deep, open only at the entrance.
const EDGE_DEPTH := 96
## The player must walk this far back before the dark turns them away again.
const STEP_BACK := 60.0
const TOO_DARK: PackedStringArray = [
	"Past these trees it is black as a tunnel. You cannot see your own boots, so you turn back.",
	"You would need a light that walks beside you. There is one in the ferns north of the pool, for whoever stands still.",
]

const GROUND := Vector2i(0, 0)
const LITTER := Vector2i(1, 0)
const ROOTS := Vector2i(2, 0)
const MUSHROOMS := Vector2i(4, 0)
const TREE_TOP: Array[Vector2i] = [Vector2i(5, 0), Vector2i(6, 0)]
const TREE_MIDDLE: Array[Vector2i] = [Vector2i(7, 0), Vector2i(0, 1)]
const TREE_FOOT: Array[Vector2i] = [Vector2i(1, 1), Vector2i(2, 1)]

## Shared by both shaders: 0 outside the light, 1 inside, in whole source pixels
## with a broken rim.
const LIGHT_CODE := "
shader_type canvas_item;
uniform vec2 light;
uniform float radius = 0.0;
uniform vec2 gap;
uniform float gap_radius = 0.0;
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float lit(vec2 where) {
	vec2 cell = floor(where / 3.0);
	vec2 middle = cell * 3.0 + 1.5;
	float rim = mod(cell.x + cell.y, 2.0) < 0.5 ? 0.0 : 18.0;
	return distance(middle, light) + rim < radius || distance(middle, gap) + rim < gap_radius ? 1.0 : 0.0;
}
"
const LIT_CODE := LIGHT_CODE + "
void fragment() {
	COLOR.a *= lit(at);
}
"
## The shade deepens in three steps past the edge of Fernwood.
const SHADE_CODE := LIGHT_CODE + "
uniform float edge;

void fragment() {
	float depth = min(floor((at.x - edge) / 48.0), 2.0);
	COLOR.a = (0.45 + 0.17 * depth) * (1.0 - lit(at));
}
"

var _lit_material := ShaderMaterial.new()
var _shade_material := ShaderMaterial.new()
var _radius := 0.0
## What the shaders have been told.
var _shown_light := Vector2.INF
var _shown_radius := -1.0
var _turned_back := false
## Where the sky shows through the leaves, and how far around it is light. The feature that
## makes the hole sets them.
var gap := Vector2.ZERO
var gap_radius := 0.0
var _shown_gap := Vector3.INF


func setup() -> void:
	y_sort_enabled = true
	add_to_group(SeeThrough.ROOTED)
	_lit_material.shader = Shader.new()
	_lit_material.shader.code = LIT_CODE
	_shade_material.shader = Shader.new()
	_shade_material.shader.code = SHADE_CODE
	_shade_material.set_shader_parameter("edge", float(EDGE))
	_build_ground()
	_build_trees()
	_build_shade()
	_radius = RADIUS if is_open() else 0.0
	_move_light()


func is_open() -> bool:
	return session.world_state.get_fact(&"adaptation_glow") == true


func blocks(position_value: Vector2) -> bool:
	if position_value.x < EDGE:
		return false
	if not is_open():
		return true
	return position_value.x < EDGE + EDGE_DEPTH and not _in_entrance(position_value)


func _in_entrance(position_value: Vector2) -> bool:
	return (
		position_value.y >= ExplorationWorld.HOLLOW_ENTRANCE_TOP
		and position_value.y <= ExplorationWorld.HOLLOW_ENTRANCE_BOTTOM
	)


func _physics_process(_delta: float) -> void:
	var player := world.player
	if player.position.x < EDGE - STEP_BACK:
		_turned_back = false
	if _turned_back or is_open() or dialogue.visible or player.velocity.x <= 0.0:
		return
	if absf(player.position.x - EDGE) < 6.0 and _in_entrance(player.position):
		_turned_back = true
		dialogue.say("", TOO_DARK)


func _process(delta: float) -> void:
	_radius = move_toward(_radius, RADIUS if is_open() else 0.0, RADIUS * delta)
	_move_light()


func _move_light() -> void:
	var center := world.player.position
	var familiar := get_tree().get_first_node_in_group(&"familiar") as Node2D
	if familiar != null:
		center = (center + familiar.position) * 0.5
	# Every value that is set draws the world anew, even if it is the same.
	if center != _shown_light or _radius != _shown_radius:
		_shown_light = center
		_shown_radius = _radius
		for material_value: ShaderMaterial in [_lit_material, _shade_material]:
			material_value.set_shader_parameter("light", center)
			material_value.set_shader_parameter("radius", _radius)
	var hole := Vector3(gap.x, gap.y, gap_radius)
	if hole != _shown_gap:
		_shown_gap = hole
		for material_value: ShaderMaterial in [_lit_material, _shade_material]:
			material_value.set_shader_parameter("gap", gap)
			material_value.set_shader_parameter("gap_radius", gap_radius)
	for shadow: Node2D in get_tree().get_nodes_in_group(WorldArt.SHADOWS):
		var is_dark := shadow.global_position.x >= EDGE and shadow.global_position.distance_to(center) > _radius and shadow.global_position.distance_to(gap) > gap_radius
		shadow.self_modulate.a = 0.0 if is_dark else 1.0


func _build_ground() -> void:
	var floor_cells := {}
	var overlay_cells := {}
	for y in ceili(float(ExplorationWorld.WORLD_SIZE.y) / TILE):
		for x in (ExplorationWorld.WORLD_SIZE.x - EDGE) / TILE:
			floor_cells[Vector2i(x, y)] = LITTER if (x * 5 + y * 3) % 7 < 3 else GROUND
	for cell: Vector2i in [Vector2i(2, 3), Vector2i(4, 7), Vector2i(5, 1), Vector2i(8, 8), Vector2i(5, 10), Vector2i(5, 6)]:
		overlay_cells[cell] = MUSHROOMS
	for cell: Vector2i in [Vector2i(3, 10), Vector2i(4, 10), Vector2i(3, 2)]:
		overlay_cells[cell] = ROOTS
	_add_tiles(floor_cells, Vector2(EDGE, 0))
	_add_tiles(overlay_cells, Vector2(EDGE, 0))


func _build_trees() -> void:
	# A closed row along the edge, above and below the entrance.
	for foot: Vector2 in [
		Vector2(1959, 105), Vector2(1974, 204), Vector2(1959, 300), Vector2(1971, 396),
	]:
		_add_tree(foot, 1)
	for foot: Vector2 in [
		Vector2(1968, 822), Vector2(1956, 918), Vector2(1974, 1014), Vector2(1962, 1110),
	]:
		_add_tree(foot, 0)
	# Clear of the guardian's place, of the way to the sluice and of the cleft in the north.
	for foot: Vector2 in [
		Vector2(2766, 270), Vector2(2760, 984),
	]:
		_add_tree(foot, 1)
	# Low ones, clear of the dead tree behind them.
	for foot: Vector2 in [Vector2(2121, 1146), Vector2(2394, 1170)]:
		_add_tree(foot, 0)


## `foot` is the middle of the roots.
func _add_tree(foot: Vector2, middles: int) -> void:
	var rows: Array[Array] = [TREE_FOOT]
	for index in middles:
		rows.append(TREE_MIDDLE)
	rows.append(TREE_TOP)
	var cells := {}
	for row in rows.size():
		for side in 2:
			cells[Vector2i(side - 1, -1 - row)] = rows[row][side]
	_add_tiles(cells, foot).add_to_group(SeeThrough.TALL)


## Cell -> atlas tile, once dark and once lit over it.
func _add_tiles(cells: Dictionary, origin: Vector2) -> TileMapLayer:
	var dark := TileMapLayer.new()
	dark.tile_set = DARK
	var lit := TileMapLayer.new()
	lit.tile_set = LIT
	lit.material = _lit_material
	for layer: TileMapLayer in [dark, lit]:
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		for cell: Vector2i in cells:
			layer.set_cell(cell, 0, cells[cell])
	dark.position = origin
	dark.scale = Vector2.ONE * ExplorationWorld.PIXEL
	dark.add_child(lit)
	add_child(dark)
	return dark


func _build_shade() -> void:
	var shade := ColorRect.new()
	shade.color = Color("#172422")
	shade.position = Vector2(EDGE, 0)
	shade.size = Vector2(ExplorationWorld.WORLD_SIZE.x - EDGE, ExplorationWorld.WORLD_SIZE.y)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.z_index = 3
	shade.material = _shade_material
	add_child(shade)
