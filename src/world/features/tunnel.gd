extends WorldFeature
## The old stump at the edge of the north thicket. A familiar that can dig opens the
## way under its roots by itself, and the way leads to a den where the party can rest.
## DenInside knows the den.

## World facts.
const OPEN := &"tunnel_open"
const FOUND := &"den_found"

const STUMP := Vector2(1335, 288)
const DOOR := DenInside.STUMP
## The roots reach a little farther than the thicket behind them.
const BASE := Rect2(1254, 258, 162, 33)
## Whoever walks up here goes in.
const DOORWAY := Rect2(1311, 288, 48, 24)
const REACH := 78.0
const MARK := Vector2(0, -90)
const NEAR := 200.0
const FAR := 290.0
const DIG_SECONDS := 2.6
const FADE_SECONDS := 0.18

const PACKED: PackedStringArray = [
	"The roots of an old stump hold a hollow together. It is packed with earth, but a warm draught comes through the crack.",
	"{name} pushes its nose into the crack and will not come away. It scratches once, and does not know how to go on.",
]
const OPENED: PackedStringArray = [
	"Roots and earth give way. Behind them a passage goes down, just high enough for you.",
	"{name} is in it up to its ears, and waits for you.",
]
const ARRIVED: PackedStringArray = [
	"The passage opens into a warm, round room. Many paws have dug it, over a very long time.",
	"It smells of ash and dry moss. Nobody would mind if you rested here.",
]
const MURAL: PackedStringArray = [
	"Creatures walk along the wall in a long row, rubbed into the earth with ochre.",
	"All of them go the same way. There is no road under their feet. When this was made, there was none.",
	"The last in the row is long and low, with four stones on its back. It looks at the others. Behind it the ground is smooth.",
]
## Once it was read, see drove.gd.
const MURAL_READ := &"drove_wall_read"
const STORE: PackedStringArray = ["Seeds and nuts, sorted by size. The Cindervole opens one eye until you step back."]

var _den: DenInside
var _stump: Sprite2D
var _familiar: WorldFeature
var _sleeper: VisibleCreature
var _signs: Node2D
## What the signs were drawn from. They are drawn anew only when it changes.
var _shown_signs := []
var _shade: ColorRect
var _outside_view: Rect2i
var _is_inside := false
var _is_fading := false
var _dug := 0.0


func setup() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_familiar = world.get_node("Familiar")
	_stump = WorldArt.stand(self, WorldArt.generated("tunnel_open" if _is_open() else "tunnel_shut"), STUMP)
	_den = DenInside.new()
	_den.name = "Den"
	add_child(_den)
	_sleeper = VisibleCreature.new()
	var definition := ContentCatalog.creature(&"cindervole")
	_sleeper.creature_name = definition.species_name
	_sleeper.creature_texture = definition.battle_texture
	_sleeper.monitoring = false
	_sleeper.position = DenInside.at(DenInside.SLEEPER) - Vector2(0, VisibleCreature.GROUND)
	_den.add_child(_sleeper)
	var sleeps := CreatureSign.new()
	sleeps.position = Vector2(0, -60)
	sleeps.show_state(CreatureBehavior.State.REST, 0.0)
	_sleeper.add_child(sleeps)
	_signs = Node2D.new()
	_signs.z_index = 2
	_signs.draw.connect(_draw_signs)
	add_child(_signs)
	# It covers the world, but not the interface, which has the next layer.
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_shade = ColorRect.new()
	_shade.color = Color(DenInside.NIGHT, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_shade)
	var camera := world._camera
	_outside_view = Rect2i(
		camera.limit_left, camera.limit_top,
		camera.limit_right - camera.limit_left, camera.limit_bottom - camera.limit_top
	)
	# As with the clinic, a saved game continues outside.
	session.saving.connect(func() -> void:
		if DenInside.has_place(world.player.position):
			session.player_position = DOOR
	)


func blocks(position_value: Vector2) -> bool:
	return BASE.has_point(position_value)


func mark_over(player_position: Vector2) -> Vector2:
	if _is_fading:
		return NOBODY
	if DenInside.has_place(player_position):
		for thing: Array in [
			[DenInside.MURAL_REACH, DenInside.MURAL_MARK], [DenInside.STORE_REACH, DenInside.STORE_MARK],
			[DenInside.NEST_REACH, DenInside.NEST_MARK],
		]:
			if DenInside.is_in(player_position, thing[0]):
				return DenInside.at(thing[1])
		return NOBODY
	return DOOR + MARK if player_position.distance_to(DOOR) <= REACH else NOBODY


## Outside it is measured by the stump, which its mark hangs high over.
func answers_from(player_position: Vector2, place: Vector2, mark: Vector2) -> Vector2:
	return DOOR if mark == DOOR + MARK else super(player_position, place, mark)


func interact(player_position: Vector2) -> bool:
	if _is_fading:
		return true
	if DenInside.has_place(player_position):
		return _look_around(player_position)
	if player_position.distance_to(DOOR) > REACH:
		return false
	if _is_open():
		_go(DenInside.at(DenInside.BY_WAY_IN), "up")
	elif not session.familiar.digs():
		_tell("The old stump", PACKED)
	return true


func _look_around(place: Vector2) -> bool:
	if DenInside.is_in(place, DenInside.MURAL_REACH):
		session.world_state.set_fact(MURAL_READ, true)
		_tell("The wall", MURAL)
	elif DenInside.is_in(place, DenInside.STORE_REACH):
		_tell("The store", STORE)
	elif DenInside.is_in(place, DenInside.NEST_REACH):
		_offer_rest()
	elif DenInside.is_in(place, DenInside.MAT):
		_go(DOOR, "down")
	else:
		return false
	return true


func _physics_process(delta: float) -> void:
	_fit_to_place()
	_show_signs()
	var player := world.player
	if _is_fading or not player.input_enabled:
		return
	if _is_inside:
		if DenInside.is_in(player.position, DenInside.MAT) and player.velocity.y > 0.0:
			_go(DOOR, "down")
		return
	if _is_open():
		_wait_in_door(player.position)
		if DOORWAY.has_point(player.position) and player.velocity.normalized().y < -0.8:
			_go(DenInside.at(DenInside.BY_WAY_IN), "up")
	elif session.familiar.digs():
		_open_way(delta)


## Of its own accord, as soon as the player comes near.
func _open_way(delta: float) -> void:
	var away := world.player.position.distance_to(DOOR)
	if away > FAR:
		_familiar.call_back(self)
		_dug = 0.0
	if away > NEAR or not _familiar.send_to(self, DOOR, "dig_up"):
		return
	if not _familiar.is_there(self):
		return
	_dug += delta
	if _dug < DIG_SECONDS:
		return
	session.world_state.set_fact(OPEN, true)
	session.save()
	_stump.texture = WorldArt.generated("tunnel_open")
	_tell(session.familiar.called(), OPENED)


## Until the player has been down there, it looks out of the way in and waits.
func _wait_in_door(player_position: Vector2) -> void:
	if session.world_state.get_fact(FOUND) or player_position.distance_to(DOOR) > FAR:
		_familiar.call_back(self)
	elif player_position.distance_to(DOOR) < NEAR:
		_familiar.send_to(self, STUMP + Vector2(3, 3), "peek_down")


func _go(place: Vector2, facing: String) -> void:
	_is_fading = true
	world.player.indoor_limits = func(from: Vector2, _to: Vector2) -> Vector2: return from
	await _fade_to(1.0, FADE_SECONDS).finished
	world.player.position = place
	world.player.face(facing)
	_is_inside = DenInside.has_place(place)
	_arrange()
	_is_fading = false
	_fade_to(0.0, FADE_SECONDS)
	if _is_inside and not session.world_state.get_fact(FOUND):
		session.world_state.set_fact(FOUND, true)
		session.save()
		_tell("", ARRIVED)


## Another feature may move the player away at any time.
func _fit_to_place() -> void:
	var is_inside := DenInside.has_place(world.player.position)
	if is_inside == _is_inside:
		return
	_is_inside = is_inside
	if ClinicInside.area_at(world.player.position) == ClinicInside.Area.OUTSIDE:
		_arrange()


## What is different down here: the camera, where the player can walk, and the
## creatures outside, which rest.
func _arrange() -> void:
	world.player.indoor_limits = _den.limit_step if _is_inside else Callable()
	world._wild.set_physics_process(not _is_inside)
	var view := _outside_view
	if _is_inside:
		view = Rect2i(DenInside.at(DenInside.VIEW.position), DenInside.VIEW.size * DenInside.PIXEL)
	var camera := world._camera
	camera.limit_left = view.position.x
	camera.limit_top = view.position.y
	camera.limit_right = view.end.x
	camera.limit_bottom = view.end.y
	camera.reset_smoothing()


func _offer_rest() -> void:
	if session.patients().is_empty():
		_tell("", ["The ash is warm and the moss is deep. Nobody in your party is tired or hurt."])
		return
	var picked := await dialogue.choose("The ash is warm and the moss is deep. Will you rest here for a while?", ["Not now", "Rest"])
	if picked == 0:
		return
	world.set_player_input_enabled(false)
	await _fade_to(1.0, 3 * FADE_SECONDS).finished
	session.heal_party()
	session.save()
	await _fade_to(0.0, 3 * FADE_SECONDS).finished
	_tell("", ["You sleep without a dream. When you wake, everyone is rested and well again."])


func _fade_to(alpha: float, seconds: float) -> Tween:
	var fade := create_tween()
	fade.tween_property(_shade, "color:a", alpha, seconds)
	return fade


func _tell(speaker: String, lines: PackedStringArray) -> void:
	dialogue.say(speaker, Array(lines).map(func(line: String) -> String:
		return line.replace("{name}", session.familiar.called())
	))


func _is_open() -> bool:
	return session.world_state.get_fact(OPEN)


func _show_signs() -> void:
	var signs := [_is_open(), _dug, _familiar.is_there(self)]
	if signs != _shown_signs:
		_shown_signs = signs
		_signs.queue_redraw()


func _draw_signs() -> void:
	if not _is_open() and _dug > 0.0 and _familiar.is_there(self):
		WorldArt.draw_clods(_signs, DOOR + Vector2(9, -9), 1.0, _dug)
		WorldArt.draw_clods(_signs, DOOR + Vector2(-9, -9), -1.0, _dug)
