extends WorldFeature
## The icehouse at the south edge of Brassleaf, its keeper, and the Frazel that came in
## with the ice. Warmth makes it faint, so it comes only to somebody who keeps the room
## cold and stands still. IcehouseInside knows the room, ColdBehavior the creature.
## Nothing here says what to do: the words tell what the creature does.

## World fact.
const FOUND := &"icehouse_found"
const SPAWN := &"frazel"

const FEET := Vector2(690, 996)
const DOOR := IcehouseInside.DOOR
const BASE := Rect2(576, 915, 228, 81)
## Whoever walks up here goes in.
const DOORWAY := Rect2(666, 996, 48, 24)
const REACH := 62.0
const KEEPER := Vector2(774, 1029)
const SLEDGE := Vector2(600, 1035)
const SLEDGE_BASE := Rect2(549, 1011, 102, 24)
const FADE_SECONDS := 0.18
## A familiar that glows warms the air this far around it.
const GLOW_WARMTH := 210.0

const SPEAKER := "Ice keeper"
const KEEPER_WORRIES: PackedStringArray = [
	"We cut the ice on the pond in February. With luck it lasts until the pears are in.",
	"Something came in with it, asleep in a block. Long and white. It woke up, and it stayed, and where it lies nothing melts.",
	"I am fond of it. But since it is here nobody dares to fetch ice, and without it I would sell water.",
]
const KEEPER_HAS_SEEN: PackedStringArray = [
	"You have been in to see it? By day it lies at the very back, always.",
	"When I look in at night, it is up and about, and the door may stand open as long as it likes.",
]
const KEEPER_AFTER: PackedStringArray = [
	"So it goes with you. I will miss it. It never cared for my lantern, or for me stamping about.",
	"The ice drips now, so I have laid on more sawdust. It will do until the pears. And look, people come for it again.",
]
const ARRIVED: PackedStringArray = [
	"Cold stands in the room like water in a well. Your breath hangs in the air.",
]
const ARRIVED_IN_THE_WARM := "Behind you the door stands open, and a warm draught goes in past your knees. At the back lies something long and white."
const ARRIVED_IN_THE_COLD := "Something long and white lifts its head at the back and looks at you."
const ICE_KEPT: PackedStringArray = ["Blocks from the pond, in layers of sawdust. They were cut in February, and every edge is still sharp."]
const ICE_LEFT: PackedStringArray = ["The top layer is gone, and the edges of the others are round. Water drips somewhere. It will do for a while."]
const HEAP: PackedStringArray = ["Dry sawdust, as high as your belt. It keeps the cold in and the warmth out."]

const WORDS_FAINT := "It lies flat on the floor. Water runs out of its coat."
const WORDS_RISES := "It lifts its head and shakes the water out of its coat."
const WORDS_STARTLED := "A step, and it is away to the other side."
const WORDS_SHRINKS := "It shrinks back from %s's light."
const WORDS_COMES := "It comes toward you, and its paws make no sound."
const WORDS_LIGHT := "It has come to the edge of %s's light, and goes no farther."
const WORDS_DRAUGHT := "It stops where the warm air begins."
const WORDS_SITS := "It has sat up beside you. The cold of its coat is on your hand."
const WORDS_MARGIN := 24.0

const BREATH_EVERY := 2.8
const BREATH_FRAME := 0.28
const BREATH_FRAMES := 3
## From the feet, in source pixels, for somebody who looks left. Of a face that looks
## down it is beside the mouth, not over it.
const MOUTH := Vector2(-11, -13)

var _room: IcehouseInside
var _familiar: WorldFeature
var _stoat: VisibleCreature
var _rules: ColdBehavior
var _sledge: Sprite2D
var _shade: ColorRect
var _words: Label
var _breath: Sprite2D
var _breathing := 0.0
var _outside_view: Rect2i
var _is_inside := false
var _is_fading := false
var _is_busy := false
var _is_shut := false
## The familiar is in the sawdust, or on its way there.
var _is_hidden := false
var _shown_state := CreatureBehavior.State.WANDER


func setup() -> void:
	y_sort_enabled = true
	_familiar = world.get_node("Familiar")
	WorldArt.stand(self, WorldArt.generated("icehouse_outside"), FEET)
	WorldArt.person(self, "ice_keeper", KEEPER)
	_sledge = WorldArt.stand(self, WorldArt.generated("icehouse_sledge"), SLEDGE)
	_room = IcehouseInside.new()
	_room.name = "Icehouse"
	add_child(_room)
	_add_stoat()
	_breath = WorldArt.lay(self, WorldArt.generated("icehouse_breath_0"), DOOR)
	_breath.z_index = 2
	_breath.hide()
	_words = Label.new()
	_words.label_settings = WorldArt.SIGN_LETTERS
	_words.size = Vector2(900, 36)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.z_index = 4
	_words.hide()
	add_child(_words)
	# It covers the world, but not the interface, which has the next layer.
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_shade = ColorRect.new()
	_shade.color = Color(IcehouseInside.NIGHT, 0.0)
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
		if IcehouseInside.has_place(world.player.position):
			session.player_position = DOOR
	)
	_show_ice()
	_show_door()


func _add_stoat() -> void:
	for creature in world._creatures:
		if creature.spawn.id == SPAWN:
			_stoat = creature
	# Touching it never starts an encounter.
	_stoat.monitoring = false
	var places: Array[Vector2] = [IcehouseInside.at(IcehouseInside.BED)]
	for corner in IcehouseInside.CORNERS:
		places.append(IcehouseInside.at(corner))
	_rules = ColdBehavior.new(_stoat.spawn.home, String(SPAWN).hash(), places, _species().recruitment.seconds)
	_rules.is_warm = _is_warm
	_stoat.behavior_rules = _rules


func blocks(position_value: Vector2) -> bool:
	return BASE.has_point(position_value) or SLEDGE_BASE.has_point(position_value)


## The Frazel is still here.
func is_kept_cold() -> bool:
	return not session.world_state.get_fact(_stoat.spawn.fact())


func interact(player_position: Vector2) -> bool:
	if _is_fading or _is_busy:
		return true
	if IcehouseInside.has_place(player_position):
		return _look_around(player_position)
	if player_position.distance_to(KEEPER) <= REACH:
		_greet_keeper()
	elif DOORWAY.grow(12).has_point(player_position):
		_go(IcehouseInside.at(IcehouseInside.BY_WAY_IN), "up")
	else:
		return false
	return true


func _greet_keeper() -> void:
	if not is_kept_cold():
		dialogue.say(SPEAKER, KEEPER_AFTER)
	elif session.world_state.get_fact(FOUND):
		dialogue.say(SPEAKER, KEEPER_HAS_SEEN)
	else:
		dialogue.say(SPEAKER, KEEPER_WORRIES)


func _look_around(place: Vector2) -> bool:
	if IcehouseInside.is_in(place, IcehouseInside.DOOR_REACH):
		_is_shut = not _is_shut
		Sound.play(&"world/door")
		_show_door()
	elif IcehouseInside.is_in(place, IcehouseInside.HEAP_REACH):
		_use_heap()
	elif IcehouseInside.is_in(place, IcehouseInside.ICE_REACH):
		dialogue.say("The ice", ICE_KEPT if is_kept_cold() else ICE_LEFT)
	else:
		return false
	return true


## The light on the familiar's ears is warm. Under the sawdust nobody feels it.
func _use_heap() -> void:
	var who := session.familiar.called()
	if _is_hidden:
		_call_familiar()
		dialogue.say(who, ["%s climbs out and sneezes three times." % who])
		return
	if not session.familiar.glows():
		dialogue.say("The sawdust", HEAP)
		return
	var picked := await dialogue.choose(
		"%s %s puts its nose into it, and its light goes out up to the ears." % [HEAP[0], who], ["Come along", "Let it dig in"]
	)
	if picked == 1:
		_is_hidden = _familiar.send_to(self, IcehouseInside.at(IcehouseInside.IN_HEAP), "idle_left")


func _call_familiar() -> void:
	if _is_hidden:
		_is_hidden = false
		_familiar.companion.show()
		_familiar.call_back(self)


func _physics_process(delta: float) -> void:
	_fit_to_place()
	if not _is_inside:
		if _can_walk() and DOORWAY.has_point(world.player.position) and world.player.velocity.normalized().y < -0.8:
			_go(IcehouseInside.at(IcehouseInside.BY_WAY_IN), "up")
		return
	_breathe(delta)
	_show_day()
	_rules.neighbor = Vector2.INF if _is_hidden else _familiar.companion.position
	_rules.is_all_warm = _is_warm_outside() and not _is_shut and not session.clock.is_raining()
	if _is_hidden and _familiar.is_there(self):
		_familiar.companion.hide()
	if is_kept_cold() and not _is_busy:
		_watch_stoat()
	if not _can_walk() or world.player.velocity.y <= 0.0:
		return
	if _is_shut and IcehouseInside.is_in(world.player.position, IcehouseInside.DOORSTEP):
		_is_shut = false
		Sound.play(&"world/door")
		_show_door()
	elif IcehouseInside.is_in(world.player.position, IcehouseInside.MAT):
		_go(DOOR, "down")


func _can_walk() -> bool:
	return world.player.input_enabled and not _is_fading and not _is_busy


# --- Warm and cold ------------------------------------------------------------


## At night the air outside is as cold as in here.
func _is_warm_outside() -> bool:
	return not session.clock.is_night()


func _is_warm(place: Vector2) -> bool:
	return _is_in_light(place) or _is_in_draught(place)


func _is_in_light(place: Vector2) -> bool:
	return (
		session.familiar.glows() and not _is_hidden
		and _familiar.companion.position.distance_to(place) < GLOW_WARMTH
	)


func _is_in_draught(place: Vector2) -> bool:
	return not _is_shut and _is_warm_outside() and IcehouseInside.is_in_draught(place, session.clock.is_raining())


# --- The Frazel ---------------------------------------------------------------


func _watch_stoat() -> void:
	var state := _rules.state
	_show_faint(state == CreatureBehavior.State.REST)
	if not world.player.input_enabled:
		_words.hide()
		return
	if state != _shown_state:
		var said := _words_for(state)
		# A look between two steps says nothing new.
		if not said.is_empty() or state != CreatureBehavior.State.WATCH:
			_words.text = said
		_shown_state = state
	_words.visible = not _words.text.is_empty()
	_place_words()
	if state == CreatureBehavior.State.WAIT:
		_welcome()


func _words_for(state: CreatureBehavior.State) -> String:
	var feet := _stoat.feet()
	var who := session.familiar.called()
	match state:
		CreatureBehavior.State.REST:
			return WORDS_FAINT
		CreatureBehavior.State.FLEE:
			if _is_in_light(feet):
				return WORDS_SHRINKS % who
			return "" if _rules.is_all_warm else WORDS_STARTLED
		CreatureBehavior.State.APPROACH:
			return WORDS_COMES
		CreatureBehavior.State.SETTLED:
			return WORDS_SITS
		CreatureBehavior.State.WATCH:
			if _shown_state == CreatureBehavior.State.REST:
				return WORDS_RISES
			if _shown_state == CreatureBehavior.State.APPROACH and _is_in_light(_rules.ahead):
				return WORDS_LIGHT % who
			if _shown_state == CreatureBehavior.State.APPROACH and _is_in_draught(_rules.ahead):
				return WORDS_DRAUGHT
	return ""


## Below the player, and never over the edge of the view.
func _place_words() -> void:
	var view := world._camera.get_screen_center_position().x
	var room := (get_viewport_rect().size.x / world._camera.zoom.x - _words.get_minimum_size().x) / 2 - WORDS_MARGIN
	var middle := clampf(world.player.position.x, view - room, view + room)
	_words.position = Vector2(middle - _words.size.x / 2, world.player.position.y + 24)


func _show_faint(is_faint: bool) -> void:
	var picture := WorldArt.generated("frazel_warm") if is_faint else _species().battle_texture
	if _stoat.creature_texture != picture:
		_stoat.creature_texture = picture
		_stoat.queue_redraw()
		# It does not sleep, as the sign for a rest would say.
		_stoat._sign.visible = not is_faint


func _welcome() -> void:
	_is_busy = true
	_words.hide()
	await dialogue.say("The stoat", [
		"It puts a paw on your boot, and the leather goes white with frost.",
		"It looks at the door, and then up at you. Out there it is summer. It seems to think that you will know where the cold is.",
	])
	var species := _species()
	var given: String = await dialogue.ask("%s wants to come along. What will you call it?" % species.species_name, species.species_name)
	var friend := CreatureInstance.new(species, _stoat.level, given)
	var in_party := session.add_friend(friend)
	session.world_state.set_fact(_stoat.spawn.fact(), true)
	_stoat.leave(0.0)
	_call_familiar()
	_show_ice()
	# This saves the EXP and the new friend together.
	await world.reward_friendship(friend)
	await dialogue.say(given, [
		"%s joins your party." % given if in_party
		else "Your party is full, so %s goes ahead to the sanctuary behind the clinic." % given
	])
	_is_busy = false


func _species() -> CreatureDefinition:
	return ContentCatalog.creature(SPAWN)


# --- The place ----------------------------------------------------------------


func _go(place: Vector2, facing: String) -> void:
	_is_fading = true
	world.player.indoor_limits = func(from: Vector2, _to: Vector2) -> Vector2: return from
	Sound.play(&"world/door")
	await _fade_to(1.0).finished
	world.player.position = place
	world.player.face(facing)
	_is_inside = IcehouseInside.has_place(place)
	_arrange()
	_is_fading = false
	_fade_to(0.0)
	if _is_inside and not session.world_state.get_fact(FOUND):
		session.world_state.set_fact(FOUND, true)
		session.save()
		dialogue.say("", ARRIVED + PackedStringArray([ARRIVED_IN_THE_WARM if _is_warm_outside() else ARRIVED_IN_THE_COLD]))


## Another feature may move the player away at any time.
func _fit_to_place() -> void:
	var is_inside := IcehouseInside.has_place(world.player.position)
	if is_inside == _is_inside:
		return
	_is_inside = is_inside
	if is_inside or ClinicInside.area_at(world.player.position) == ClinicInside.Area.OUTSIDE:
		_arrange()
	else:
		_leave_room()


## What is different in here: the camera, and where the player can walk.
func _arrange() -> void:
	world.player.indoor_limits = _room.limit_step if _is_inside else Callable()
	var view := _outside_view
	if _is_inside:
		view = Rect2i(IcehouseInside.at(IcehouseInside.VIEW.position), IcehouseInside.VIEW.size * IcehouseInside.PIXEL)
	else:
		_leave_room()
	var camera := world._camera
	camera.limit_left = view.position.x
	camera.limit_top = view.position.y
	camera.limit_right = view.end.x
	camera.limit_bottom = view.end.y
	camera.reset_smoothing()


## Whoever comes in next comes through an open door.
func _leave_room() -> void:
	_is_shut = false
	_show_door()
	_call_familiar()
	_words.hide()
	_words.text = ""
	_breath.hide()


func _show_door() -> void:
	_room.show_door(_is_shut)
	_show_day()


func _show_day() -> void:
	_room.show_day(_is_warm_outside() and not _is_shut, session.clock.is_raining())


func _show_ice() -> void:
	_room.show_ice(is_kept_cold())
	_sledge.texture = WorldArt.generated("icehouse_sledge" if is_kept_cold() else "icehouse_sledge_loaded")


## A small cloud in front of the player's face, again and again.
func _breathe(delta: float) -> void:
	_breathing = fmod(_breathing + delta, BREATH_EVERY)
	var frame := int(_breathing / BREATH_FRAME)
	_breath.visible = frame < BREATH_FRAMES and world.player._facing != "up"
	if not _breath.visible:
		return
	_breath.texture = WorldArt.generated("icehouse_breath_%d" % frame)
	var side: float = {"left": 1.0, "right": -1.0, "down": -0.8}[world.player._facing]
	var at := Vector2((MOUTH.x - frame) * side, MOUTH.y - frame)
	_breath.position = world.player.position + (at - _breath.texture.get_size() / 2).round() * ExplorationWorld.PIXEL


func _fade_to(alpha: float) -> Tween:
	var fade := create_tween()
	fade.tween_property(_shade, "color:a", alpha, FADE_SECONDS)
	return fade
