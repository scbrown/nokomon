extends WorldFeature
## The farms west of Brassleaf: the way there and back, the ground and all that stands on
## it, and the hay where everybody may sleep. FarmsLayout says what is where. The farms lie
## truly west of the town, a little apart from it, so whoever leaves the town along the
## path or the rails is on the road there after a short dark.

const Clinic := preload("res://src/world/features/clinic.gd")
## The end of the town, on the path and on the rails.
const TOWN_END := Rect2(0, 390, 15, 210)
const BACK_IN_TOWN := Vector2(30, 456)
## In the town, clear of barrels and rails.
const TOWN_SIGNPOST := Vector2(162, 414)
const TOWN_SIGN := ["West: the farms.", "East: Fernwood."]
const FARM_SIGN := ["East: Brassleaf.", "West: the mill. Hay by the barn is free to whoever is tired."]
const ARRIVED: PackedStringArray = [
	"The road leaves the last lamp behind. Barley, a long low roof, and sails that turn against the sky.",
	"{name} stops and sniffs at the ground. Somebody with a great many hooves has been here before you.",
]
## Where one can read or do something, from the corner of the farms in source pixels.
const SIGNPOST := Vector2(1226, 262)
const HAY := Vector2(1096, 246)
const REACH := 72.0
const HAY_DRY := "The hay is dry and smells of July. Nobody in your party is tired or hurt."
const HAY_QUESTION := "The hay is dry and smells of July. Will you sleep here for a while?"
const HAY_WAIT := "Wait for dusk"
const HAY_DUSK := "The light has gone red. Somewhere in the north a twig breaks, and then another."
const HAY_SLEPT := "Something small has slept between you and left a barley ear. Everyone is rested and well again."
const BED_SLEPT := "You wake under a low roof. Everyone is rested, and somebody has put your boots by the stove."
const FADE_SECONDS := 0.18

var scenery: FarmScenery
var _is_here := false
var _is_fading := false
var _shade: ColorRect


func setup() -> void:
	y_sort_enabled = true
	WorldArt.stand(self, FarmScenery.picture("signpost"), TOWN_SIGNPOST)
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_shade = ColorRect.new()
	_shade.color = Color(ExplorationWorld.HOLLOW_GROUND, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_shade)
	session.world_state.changed.connect(func(key: StringName) -> void:
		if key in [FarmsLayout.FIELD_LEFT, FarmsLayout.UNDERPASS_BUILT, PathDecision.FACT]:
			_show_state()
	)
	_show_state()


## In the order of interact().
func mark_over(player_position: Vector2) -> Vector2:
	if _is_fading:
		return NOBODY
	if _is_at_town_sign(player_position):
		return WorldArt.over_height(TOWN_SIGNPOST, FarmScenery.picture("signpost").get_height())
	const things: Dictionary[String, Vector2] = {"signpost": SIGNPOST, "haystack": HAY}
	for thing in things:
		if _is_near(player_position, things[thing]):
			return WorldArt.over_height(FarmsLayout.at(things[thing]), FarmScenery.picture(thing).get_height())
	return NOBODY


## The elder's door is beside it, and may be the nearer one.
func _is_at_town_sign(player_position: Vector2) -> bool:
	var away := player_position.distance_to(TOWN_SIGNPOST)
	return away <= REACH and not world.get_node("TownWater").has_somebody_nearer(player_position, away)


func is_busy() -> bool:
	return _is_fading


func interact(player_position: Vector2) -> bool:
	if _is_fading:
		return true
	if _is_at_town_sign(player_position):
		dialogue.say("Signpost", TOWN_SIGN)
	elif _is_near(player_position, SIGNPOST):
		dialogue.say("Signpost", FARM_SIGN)
	elif _is_near(player_position, HAY):
		_offer_rest()
	else:
		return false
	return true


func blocks(place: Vector2) -> bool:
	if WorldScenery.base_of("signpost", TOWN_SIGNPOST).has_point(place):
		return true
	return scenery != null and FarmsLayout.AREA.has_point(place) and scenery.blocks(place - FarmsLayout.CORNER)


func _physics_process(_delta: float) -> void:
	var player := world.player
	_fit_to_place()
	if _is_fading or not player.input_enabled:
		return
	if _is_here:
		if FarmsLayout.is_in(player.position, FarmsLayout.ROAD_END) and player.velocity.x > 0.0:
			_go(BACK_IN_TOWN, "right")
	elif TOWN_END.has_point(player.position) and player.velocity.x < 0.0:
		_go(FarmsLayout.at(FarmsLayout.BY_ROAD_END), "left")


## Another feature may move the player away at any time, and a saved game may go on here.
func _fit_to_place() -> void:
	var is_here := ExplorationWorld.is_at_farms(world.player.position)
	if is_here == _is_here:
		return
	_is_here = is_here
	_rest_unless_seen()
	# The rooms of the clinic and the den have a view of their own.
	if is_here:
		_show(FarmsLayout.AREA)
	elif Rect2(Vector2.ZERO, ExplorationWorld.WORLD_SIZE).has_point(world.player.position):
		_show(Rect2(Vector2.ZERO, ExplorationWorld.WORLD_SIZE))


func _go(to: Vector2, facing: String) -> void:
	_is_fading = true
	world.player.indoor_limits = func(from: Vector2, _to: Vector2) -> Vector2: return from
	await _fade_to(1.0, FADE_SECONDS).finished
	world.player.indoor_limits = Callable()
	world.player.position = to
	world.player.face(facing)
	_fit_to_place()
	_is_fading = false
	_fade_to(0.0, FADE_SECONDS)
	if _is_here and not session.world_state.get_fact(FarmsLayout.FOUND):
		session.world_state.set_fact(FarmsLayout.FOUND, true)
		session.save()
		dialogue.say("", Array(ARRIVED).map(func(line: String) -> String:
			return line.replace("{name}", session.familiar.called())
		))


func _show(view: Rect2) -> void:
	var camera := world._camera
	camera.limit_left = int(view.position.x)
	camera.limit_top = int(view.position.y)
	camera.limit_right = int(view.end.x)
	camera.limit_bottom = int(view.end.y)
	camera.reset_smoothing()


## As good as the straw behind the clinic, and as free. By day anybody may also wait here
## for the evening.
func _offer_rest() -> void:
	var is_tired := not session.patients().is_empty()
	# The first option changes nothing.
	var options: PackedStringArray = ["Not now"]
	if is_tired:
		options.append("Sleep in the hay")
	if session.clock.part() == WorldClock.Part.MORNING:
		options.append(HAY_WAIT)
	if options.size() == 1:
		dialogue.say("", [HAY_DRY])
		return
	var picked := options[await dialogue.choose(HAY_QUESTION if is_tired else HAY_DRY, options)]
	if picked == options[0]:
		return
	world.set_player_input_enabled(false)
	await _fade_to(1.0, 3 * FADE_SECONDS).finished
	if picked == HAY_WAIT:
		session.sleep_until(WorldClock.Part.EVENING)
	else:
		session.heal_party()
		session.clock.advance(Clinic.NAP_SECONDS)
	session.save()
	await _fade_to(0.0, 3 * FADE_SECONDS).finished
	dialogue.say("", [HAY_DUSK if picked == HAY_WAIT else HAY_SLEPT])


## In the farmhouse, once its door is open to the player, see Remembrance.
func sleep_until_morning() -> void:
	world.set_player_input_enabled(false)
	await _fade_to(1.0, 3 * FADE_SECONDS).finished
	session.sleep_until(WorldClock.Part.MORNING)
	session.save()
	await _fade_to(0.0, 3 * FADE_SECONDS).finished
	dialogue.say("", [BED_SLEPT])


func _is_near(player_position: Vector2, inside: Vector2) -> bool:
	return player_position.distance_to(FarmsLayout.at(inside)) <= REACH


func _show_state() -> void:
	if scenery != null:
		scenery.free()
	var facts := session.world_state
	scenery = FarmScenery.new(
		FarmsLayout.place(PathDecision.made(facts)), not facts.get_fact(FarmsLayout.FIELD_LEFT), facts.get_fact(FarmsLayout.UNDERPASS_BUILT)
	)
	scenery.position = FarmsLayout.CORNER
	add_child(scenery)
	_rest_unless_seen()


## Nothing turns or sways for a player who is somewhere else.
func _rest_unless_seen() -> void:
	scenery.visible = _is_here
	scenery.process_mode = Node.PROCESS_MODE_INHERIT if _is_here else Node.PROCESS_MODE_DISABLED


func _fade_to(alpha: float, seconds: float) -> Tween:
	var fade := create_tween()
	fade.tween_property(_shade, "color:a", alpha, seconds)
	return fade
