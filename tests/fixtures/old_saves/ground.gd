extends SceneTree
## Writes down where one could walk in an older version of the game, and so where a game of that
## version can have been closed. Like write_saves.gd it runs in a checkout of that version:
##
##     godot --headless --path OLD --script res://tests/ground.gd -- SAVE ground.json
##
## SAVE is a game in which every way is open. Each area is a list of rows: how far down the row
## is and then where each piece of open ground begins and ends, all counted in steps.

const STEP := 12.0
const FARMS := "res://src/world/scenery/farms_layout.gd"

var _world: Node2D


func _initialize() -> void:
	_write.call_deferred()


func _write() -> void:
	var words := OS.get_cmdline_user_args()
	var folder := DirAccess.create_temp("nokomon_old_ground")
	var path := folder.get_current_dir().path_join("save.json")
	DirAccess.copy_absolute(words[0], path)
	var main: Node = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(path)
	root.add_child(main)
	await process_frame
	_world = main.world
	var ground := {"step": STEP, "town": _rows(Vector2(432, 504))}
	if ResourceLoader.exists(FARMS):
		var layout: GDScript = load(FARMS)
		ground["farms"] = _rows(layout.at(layout.BY_ROAD_END))
	FileAccess.open(words[1], FileAccess.WRITE).store_string(JSON.stringify(ground).replace("],[", "],\n[") + "\n")
	quit()


func _rows(from: Vector2) -> Array:
	var seen: Dictionary[Vector2i, bool] = {Vector2i((from / STEP).round()): true}
	var open: Array[Vector2i] = seen.keys()
	while not open.is_empty():
		var cell: Vector2i = open.pop_back()
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next := cell + side
			var place := next * STEP
			# Nobody's way leads from there, so a step ends there only if it is open.
			if not seen.has(next) and _world.limit_step(from, place) == place:
				seen[next] = true
				open.append(next)
	var rows := {}
	for cell in seen:
		rows.get_or_add(cell.y, []).append(cell.x)
	var result := []
	var downs := rows.keys()
	downs.sort()
	for down: int in downs:
		var row: Array = rows[down]
		row.sort()
		var pieces := [down]
		for index in row.size():
			if index == 0 or row[index - 1] != row[index] - 1:
				pieces.append(row[index])
			if index == row.size() - 1 or row[index + 1] != row[index] + 1:
				pieces.append(row[index])
		result.append(pieces)
	return result
