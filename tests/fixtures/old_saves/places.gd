extends RefCounted
## What the story player of version ef2a50cc does not visit: the icehouse, the burrow, the den,
## the edges of the world, and ground that something stands on today.

const Burrow := preload("res://src/world/features/burrow.gd")
const Tunnel := preload("res://src/world/features/tunnel.gd")
## Mostly along the upper edge, as near to it as that version lets anybody go, and in the nook
## before the rocks of the Hollow.
const EDGES: Dictionary[String, Vector2] = {
	"edge_fernwood": Vector2(1600, 14), "edge_nook": Vector2(1880, 30), "edge_middle": Vector2(1390, 14),
	"edge_below": Vector2(1500, 1074), "edge_town": Vector2(620, 14), "edge_corner": Vector2(14, 14),
}
## Open ground then, where something stands today: a tree at the edge of the town, the log, the
## walls of the sand pit and the shelf over it.
const BUILT_ON: Dictionary[String, Vector2] = {
	"built_tree": Vector2(870, 216), "built_log": Vector2(1152, 645), "built_wall": Vector2(-1584, -222),
	"built_shelf": Vector2(-1500, -366),
}

var player: Node


func steps(story_player: Node) -> Array[Dictionary]:
	player = story_player
	var result: Array[Dictionary] = [
		_step("icehouse", _icehouse), _step("burrow", _burrow), _step("den", _den),
		_step("edge_farms", _edge.bind(FarmsLayout.AREA.position + Vector2(700, 14))),
		_step("edge_farms_corner", _edge.bind(FarmsLayout.AREA.end - Vector2(14, 14))),
	]
	for places: Dictionary[String, Vector2] in [EDGES, BUILT_ON]:
		for name in places:
			result.append(_step(name, _edge.bind(places[name])))
	return result


func _step(id: String, run: Callable) -> Dictionary:
	return {"id": id, "title": id, "limit": 200, "needs": [], "run": run, "missing": func() -> String: return ""}


func _icehouse() -> String:
	var hands = player.hands
	if not await hands.walk_to(IcehouseInside.DOOR + Vector2(0, 12), 8.0):
		return "cannot get to the icehouse"
	hands._hold(Vector2.UP)
	await hands.until(func() -> bool: return IcehouseInside.has_place(hands.world.player.position), 3.0)
	hands.let_go()
	await hands.finish_talking()
	if not IcehouseInside.has_place(hands.world.player.position):
		return "cannot get in"
	await player.take("inside")
	hands._hold(Vector2.DOWN)
	await hands.until(func() -> bool: return not IcehouseInside.has_place(hands.world.player.position), 6.0)
	hands.let_go()
	await hands.wait(0.5)
	return "" if hands.world.player.position.y < 1088 else "cannot get out"


func _burrow() -> String:
	var hands = player.hands
	for stone in 2:
		if not await hands.walk_to(Burrow.PLACE + Vector2(0, 80), 12.0):
			return "cannot get to the burrow"
		await hands.until(func() -> bool: return hands.world.get_node("Burrow")._stuck, 20.0)
		await hands.press(KEY_F)
		await hands.until(func() -> bool: return player.story._fact(Burrow.STONES, 0) > stone, 20.0)
		await hands.finish_talking()
		await player.take("stone")
	await hands.until(func() -> bool: return hands.main.session.familiar.digs(), 20.0)
	await hands.finish_talking()
	return "" if hands.main.session.familiar.digs() else "it has not learned to dig"


func _den() -> String:
	var hands = player.hands
	if not await hands.walk_to(Tunnel.DOOR + Vector2(0, 24), 8.0):
		return "cannot get to the stump"
	await hands.until(func() -> bool: return player.story._fact(Tunnel.OPEN), 15.0)
	await hands.finish_talking()
	for attempt in 3:
		if not DenInside.has_place(hands.world.player.position):
			await hands.press(KEY_F)
			await hands.until(func() -> bool: return DenInside.has_place(hands.world.player.position), 3.0)
	await hands.finish_talking()
	if not DenInside.has_place(hands.world.player.position):
		return "cannot get into the den"
	await player.take("inside")
	hands._hold(Vector2.DOWN)
	await hands.until(func() -> bool: return not DenInside.has_place(hands.world.player.position), 6.0)
	hands.let_go()
	await hands.wait(0.5)
	return "" if hands.world.player.position.y < 1088 else "cannot get out"


func _edge(place: Vector2) -> String:
	return "" if await player.hands.walk_to(place, 6.0) else "stopped at %s" % player.hands.world.player.position
