extends RefCounted
## What the story player of version ef2a50cc does not visit: the icehouse, the burrow, the den,
## and the edges of the world. With `rest` it goes on from the save of a story that is over.

const Pond := preload("res://src/world/features/pond.gd")
const Burrow := preload("res://src/world/features/burrow.gd")
const Tunnel := preload("res://src/world/features/tunnel.gd")
## Along the upper edge, as near to it as that version lets anybody go, and in the nook
## before the rocks of the Hollow.
const UPPER_EDGE: Dictionary[String, Vector2] = {
	"edge_below": Vector2(1500, 1074), "edge_middle": Vector2(1390, 14), "edge_fernwood": Vector2(1600, 14),
	"edge_nook": Vector2(1880, 30), "edge_town": Vector2(620, 14), "edge_corner": Vector2(14, 14),
}

var player: Node


func play(story_player: Node, is_over: bool) -> void:
	player = story_player
	if is_over:
		await player.play_steps()
		await _step("open", 60, func() -> String: return await player.story._start_game("Continue"))
		await player.hands.finish_talking()
		await _step("glade_lesson", 300, player.story._learn_to_track)
		await _step("tracks", 1500, player.story._follow_tracks)
		await _step("glade", 200, player.story._visit_shelter)
		await _step("pond", 200, player.story._walk_to_pond)
		await _step("swim", 200, player.story._learn_to_swim)
		await _step("across", 200, player.story._cross_pond)
		await _step("pond_back", 200, player.story._come_back_over)
	else:
		await player.play_steps()
	await _step("icehouse", 200, _icehouse)
	await _step("burrow", 200, _burrow)
	await _step("den", 200, _den)
	for name in UPPER_EDGE:
		await _step(name, 120, _edge.bind(UPPER_EDGE[name]))
	await _step("edge_farms", 200, _edge.bind(FarmsLayout.AREA.position + Vector2(700, 14)))
	await _step("edge_farms_corner", 200, _edge.bind(FarmsLayout.AREA.end - Vector2(14, 14)))


func _step(id: String, limit: int, run: Callable) -> void:
	await player._run({"id": id, "title": id, "limit": limit, "needs": [], "run": run, "missing": func() -> String: return ""})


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
