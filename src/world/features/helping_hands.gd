extends WorldFeature
## Work that waits for somebody after a decision, where people or creatures bear its price:
## the last sheaves behind the gate, the barrel for those who cannot carry water, and the last
## puddle of a dry pool. Nobody has to do it, nothing is paid for it, and it takes back
## nothing. But people remember it, see Remembrance.

const REACH := 62.0
const FADE_SECONDS := 0.6
## So long the work takes.
const WORK_SECONDS := 40.0
const NOT_NOW := "Not now"

## By the fact that it is done: the fact and the answer after which it waits, where, the
## pictures that lie there until then, how high the mark hangs in source pixels, and the words.
const WORK: Dictionary[StringName, Dictionary] = {
	Remembrance.SHEAVES: {
		"after": [PathDecision.FACT, PathDecision.THROUGH],
		"place": Vector2(-3438, 1200), "height": 30, "name": "The last sheaves",
		"picture": "farm/sheaves", "pictures": [Vector2(-3480, 1158), Vector2(-3396, 1176), Vector2(-3438, 1200)],
		"lines": [
			"The last of the barley, cut and bound by one person. Nobody has carried it in.",
			"There are three more scythes by the wall, wiped clean.",
		],
		"question": "Carry the sheaves to the barn? It will take a good while.", "yes": "Carry them in",
		"done": "Under the arch, over the yard and back, until it is dark in the barn. {name} carries one single ear, all the way, and very upright.",
	},
	Remembrance.BARREL: {
		"after": [WaterDecision.FACT, WaterDecision.POOL],
		"place": Vector2(132, 840), "height": 24, "name": "The barrel",
		"lines": [
			"A barrel for those who can no longer carry water. Two buckets stand beside it, and the bottom is dry.",
			"It is a long way down to the river, and a longer one back.",
		],
		"question": "Carry water up from the river? It will take a good while.", "yes": "Fill the barrel",
		"done": "Nine times down and nine times up. The last bucket runs over the rim, and {name} drinks what falls beside it.",
		"later": "The barrel is full to the brim, and somebody has laid a board on it.",
	},
	Remembrance.TADPOLES: {
		"after": [WaterDecision.FACT, WaterDecision.TOWN],
		"place": Vector2(1614, 819), "height": 14, "name": "The last puddle",
		"picture": "puddle_round", "flat": Vector2(1581, 780),
		"lines": [
			"In the deepest crack of the bed is one last puddle, as large as a hat. It moves.",
			"It is full of tadpoles, and tomorrow it will be as large as a hand.",
		],
		"question": "Carry them to the ice pond in your hat? It is a long way to walk slowly.", "yes": "Carry them there",
		"done": "You walk like somebody with a full cup, right through Brassleaf. At the pond you hold your hat under water until the last one has made up its mind.",
	},
}

var _is_busy := false
var _shade: ColorRect
var _lying: Dictionary[StringName, Array] = {}


func setup() -> void:
	y_sort_enabled = true
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_shade = ColorRect.new()
	_shade.color = Color(ExplorationWorld.HOLLOW_GROUND, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_shade)
	for fact in WORK:
		_lying[fact] = []
		for feet: Vector2 in WORK[fact].get("pictures", []):
			_lying[fact].append(WorldArt.stand(self, WorldArt.generated(WORK[fact].picture), feet))
		if WORK[fact].has("flat"):
			var picture := WorldArt.lay(self, WorldArt.generated(WORK[fact].picture), WORK[fact].flat)
			picture.z_index = WorldScenery.FLAT_Z
			_lying[fact].append(picture)
	session.world_state.changed.connect(func(_key: StringName) -> void: _show_state())
	_show_state()


## It waits to be done.
func waits(fact: StringName) -> bool:
	return _is_time(fact) and not session.world_state.get_fact(fact)


func mark_over(player_position: Vector2) -> Vector2:
	var fact := _near(player_position)
	return NOBODY if _is_busy or fact.is_empty() else WorldArt.over_height(WORK[fact].place, WORK[fact].height)


func is_busy() -> bool:
	return _is_busy


func interact(player_position: Vector2) -> bool:
	if _is_busy:
		return true
	var fact := _near(player_position)
	if fact.is_empty():
		return false
	if waits(fact):
		_offer(fact)
	else:
		dialogue.say(WORK[fact].name, [WORK[fact].later])
	return true


func _is_time(fact: StringName) -> bool:
	var after: Array = WORK[fact].after
	return str(session.world_state.get_fact(after[0], "")) == after[1]


## Where there is something to do, or to see of it later.
func _near(place: Vector2) -> StringName:
	for fact in WORK:
		if place.distance_to(WORK[fact].place) <= REACH and (waits(fact) or (_is_time(fact) and WORK[fact].has("later"))):
			return fact
	return &""


func _offer(fact: StringName) -> void:
	_is_busy = true
	var work := WORK[fact]
	await dialogue.say(work.name, work.lines)
	# The first answer changes nothing, because the player may be hurrying through.
	if await dialogue.choose(work.question, [NOT_NOW, work.yes]) == 1:
		world.set_player_input_enabled(false)
		await _fade_to(1.0).finished
		session.world_state.set_fact(fact, true)
		session.clock.advance(WORK_SECONDS)
		session.save()
		await _fade_to(0.0).finished
		await dialogue.say("", [work.done.replace("{name}", session.familiar.called())])
	_is_busy = false


func _show_state() -> void:
	for fact in _lying:
		for picture: Sprite2D in _lying[fact]:
			picture.visible = waits(fact)


func _fade_to(alpha: float) -> Tween:
	var fade := create_tween()
	fade.tween_property(_shade, "color:a", alpha, FADE_SECONDS)
	return fade
