extends WorldFeature
## Things that somebody buried. A familiar that can dig turns them up by itself when
## the player comes near, and the player picks them up. Before that the turned earth
## can be seen, but nothing more. Each is found once; the pit stays.

const DIG_SECONDS := 1.6
## The familiar runs ahead when the player is this near, and gives up this far away.
const NEAR := 160.0
const FAR := 330.0
const REACH := 54.0
## Where the familiar digs, beside the place.
const BESIDE := Vector2(-42, 3)
const PICTURE := Vector2(24, 14)
const MARK := Vector2(0, -36)
## A line under the find for so long.
const TELL_SECONDS := 3.0

const TOO_DEEP := "Somebody turned the earth here, long ago. It is packed too hard for your hands."
const FINDS: Array[Dictionary] = [
	{
		"id": "winter_seeds", "place": Vector2(900, 627), "item": &"honeyed_seed", "count": 2,
		"line": "Seeds in a scrap of cloth, still sweet. Somebody put them by for a winter and forgot where.",
	},
	{
		"id": "wire_ends", "place": Vector2(1128, 339), "item": &"copper_scrap", "count": 4,
		"line": "Ends of copper wire. The telegraph went up along the line last spring, and somebody meant to come back.",
	},
	{
		"id": "grove_spores", "place": Vector2(1593, 198), "item": &"ghostcap_spores", "count": 2,
		"line": "A twist of cloth with pale spores in it. They are still a little bright.",
	},
	{
		"id": "lunch_tin", "place": Vector2(1824, 378), "item": &"moss_biscuit", "count": 2,
		"line": "A track layer's lunch, wrapped twice and buried against the ants. The biscuits have outlasted the job.",
	},
	{
		"id": "hollow_seeds", "place": Vector2(2250, 768), "item": &"honeyed_seed", "count": 3,
		"line": "Seeds again, here in the dark, and pressed in deep by a very large hoof. A gift, perhaps, or a plan.",
	},
]
## Where the words begin, from what was found.
const BELOW := Vector2(0, 45)

var _familiar: WorldFeature
var _grounds: Array[Sprite2D] = []
var _bundles: Array[Sprite2D] = []
var _signs: Node2D
var _words := WorldWords.new()
## What the signs were drawn from. They are drawn anew only when it changes.
var _shown_signs := []
## Turned up, but not yet picked up.
var _uncovered: Dictionary[int, bool] = {}
## The one the familiar has run to, or -1.
var _target := -1
var _dug := 0.0
var _told := 0.0
var _told_at := Vector2.ZERO


func setup() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_familiar = world.get_node("Familiar")
	for find in FINDS:
		var ground := WorldArt.lay(self, null, find.place - PICTURE * ExplorationWorld.PIXEL / 2)
		ground.z_index = -1
		_grounds.append(ground)
		_bundles.append(WorldArt.stand(self, WorldArt.generated("buried_find"), find.place + Vector2(0, 6)))
	_signs = Node2D.new()
	_signs.z_index = 2
	_signs.draw.connect(_draw_signs)
	add_child(_signs)
	add_child(_words)
	_show_finds()


func mark_over(player_position: Vector2) -> Vector2:
	var index := _find_near(player_position)
	return FINDS[index].place + MARK if index >= 0 else NOBODY


func interact(player_position: Vector2) -> bool:
	var index := _find_near(player_position)
	if index < 0:
		return false
	if _uncovered.has(index):
		_take(index)
	else:
		dialogue.say("", [TOO_DEEP, _paws_line().replace("{name}", session.familiar.called())])
	return true


## The one within reach that is still there, or -1.
func _find_near(place: Vector2) -> int:
	for index in FINDS.size():
		if place.distance_to(FINDS[index].place) <= REACH and not _is_taken(index):
			return index
	return -1


func _paws_line() -> String:
	if session.familiar.digs():
		return "{name} pushes your hands aside. This is work for paws."
	return "{name} sniffs at it and looks at its paws, as if they ought to know what to do."


func _physics_process(delta: float) -> void:
	_told = maxf(_told - delta, 0.0)
	if session.familiar.digs() and world.player.input_enabled:
		_seek(delta)
	_show_signs()


func _seek(delta: float) -> void:
	var player := world.player.position
	if _target < 0:
		_target = _nearest(player)
		_dug = 0.0
	if _target < 0:
		return
	var place: Vector2 = FINDS[_target].place
	var may_go: bool = _familiar.send_to(self, place + BESIDE, "dig_right")
	if not may_go or player.distance_to(place) > FAR:
		_familiar.call_back(self)
		_target = -1
		return
	if not _familiar.is_there(self):
		return
	_dug += delta
	if _dug < DIG_SECONDS:
		return
	_uncovered[_target] = true
	_told = TELL_SECONDS
	_told_at = place
	_target = -1
	_familiar.call_back(self)
	_show_finds()


func _nearest(player: Vector2) -> int:
	var nearest := -1
	var distance := NEAR
	for index in FINDS.size():
		var away := player.distance_to(FINDS[index].place)
		if away < distance and not _is_taken(index) and not _uncovered.has(index):
			nearest = index
			distance = away
	return nearest


func _take(index: int) -> void:
	var find := FINDS[index]
	var item := ContentCatalog.item(find.item)
	# Before the talk, so that closing the game in the middle loses nothing.
	session.inventory.add_item(item, find.count)
	session.world_state.set_fact(_fact(index), true)
	session.save()
	_uncovered.erase(index)
	_told = 0.0
	_show_finds()
	dialogue.say(item.display_name, [find.line, "%d of them go into your satchel." % find.count])


func _fact(index: int) -> StringName:
	return StringName("dug_up_" + FINDS[index].id)


func _is_taken(index: int) -> bool:
	return session.world_state.get_fact(_fact(index))


func _show_finds() -> void:
	for index in FINDS.size():
		var is_open := _is_taken(index) or _uncovered.has(index)
		_grounds[index].texture = WorldArt.generated("buried_pit" if is_open else "buried_patch")
		_bundles[index].visible = _uncovered.has(index)


func _show_signs() -> void:
	_words.visible = _told > 0.0
	if _words.visible:
		_words.text = "%s has found something." % session.familiar.called()
		_words.stand_at(_told_at + BELOW)
	var signs := [_target, _dug, _familiar.is_there(self)]
	if signs != _shown_signs:
		_shown_signs = signs
		_signs.queue_redraw()


func _draw_signs() -> void:
	if _target >= 0 and _familiar.is_there(self):
		WorldArt.draw_clods(_signs, FINDS[_target].place + Vector2(-6, 0), 1.0, _dug)
