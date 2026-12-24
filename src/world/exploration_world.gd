class_name ExplorationWorld
extends Node2D

## The player wants to change who travels along.
signal sanctuary_requested
## Somebody in the world has something to wear for the player's friends, and it is in the
## satchel already.
signal outfit_requested(item_id: StringName)
## An encounter with a wild creature begins.
signal creature_met(creature: VisibleCreature)
## A creature has joined that was won over in the world, and everything about it is said.
signal friend_welcomed

## Stable ID of this map in save data; it is not shown to the player.
const REGION_ID := &"brassleaf_fernwood"
## World units per source pixel, for everything drawn in the world.
const PIXEL := 3
const WORLD_SIZE := Vector2i(2880, 1088)
## The player's middle stays this far from the edge of the world.
const EDGE_MARGIN := 12.0
## The same at the upper edge, where the player's whole picture stands above that place.
const HEAD_ROOM := 60.0
## The player reaches what is near them, and then a little farther the way they look.
const REACHES: Array[float] = [0.0, 24.0, 48.0]
const FEATURES_FOLDER := "res://src/world/features/"
const CLINIC_DOOR := Vector2(634, 800)
## Brassleaf's ground is everything to the left of here, with all its buildings.
const SETTLEMENT_RIGHT := 864
## No wild creature comes this near to the clinic, or attacks there.
const CLINIC_PEACE := 400.0
## Up to here a battle still has the town behind it: the rival's place on the path
## and all around it.
const TOWN_EDGE := 1096
## The Hollow is everything from here to the right. Fernwood ends here.
const HOLLOW_X := 1920
const HOLLOW_ENTRANCE_TOP := 400
const HOLLOW_ENTRANCE_BOTTOM := 620
## A strip of pasture lay here before the farms were built. A game saved in it goes on at
## the farms.
const FORMER_LANE := Rect2(576, 5376, 1344, 864)
const HOLLOW_GROUND := Color("#172422")

var player: PlayerController
## Runs a battle for battle(), with the same arguments and result. Main sets it.
var battle_runner: Callable
## Gives the party its EXP for reward_friendship(), with the same argument. Main
## sets it.
var friendship_rewarder: Callable
## Asks the player before a battle that nobody expects, see meet(). It gets the creature and
## whether that one attacks, and returns false when there is nothing to ask. A world feature
## sets it.
var greeter: Callable
var _camera: Camera2D
var _wild: WildCreatures
var _creatures: Array[VisibleCreature]:
	get:
		return _wild.creatures
var _features: Array[WorldFeature] = []
var _scenery := WorldScenery.new()


func _ready() -> void:
	# Whoever stands further down is drawn in front.
	y_sort_enabled = true
	add_child(_scenery)
	player = PlayerController.new()
	player.name = "Player"
	player.world = self
	player.position = Vector2(430, 500)
	player.add_to_group("player")
	add_child(player)
	_add_player_collision()

	_camera = WorldCamera.new()
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 7.0
	player.add_child(_camera)

	_wild = WildCreatures.new()
	_wild.name = "WildCreatures"
	_wild.world = self
	add_child(_wild)
	var see_through := SeeThrough.new()
	see_through.name = "SeeThrough"
	see_through.world = self
	add_child(see_through)
	var mark := InteractMark.new()
	mark.name = "InteractMark"
	mark.world = self
	add_child(mark)
	queue_redraw()


## Start everything in the features folder. Call this once, after loading.
func add_features(session: GameSession, dialogue: DialogueBox) -> void:
	# Unlike DirAccess, this also finds the scripts in an exported build.
	var file_names := ResourceLoader.list_directory(FEATURES_FOLDER)
	file_names.sort()
	for file_name in file_names:
		if not file_name.ends_with(".gd"):
			continue
		var feature: WorldFeature = load(FEATURES_FOLDER + file_name).new()
		feature.name = file_name.get_basename().to_pascal_case()
		feature.session = session
		feature.world = self
		feature.dialogue = dialogue
		_features.append(feature)
		add_child(feature)
	_wild.use_session(session)
	for feature in _features:
		feature.setup()
	# The world may have changed since the game was closed.
	var place := player.position
	for feature in _features:
		place = feature.wakes_at(place)
	if place != player.position:
		place_player(place)


func try_interact() -> bool:
	for reach in REACHES:
		var place := player.position + player.ahead() * reach
		if _in_turn(_wild.creatures).any(func(feature: WorldFeature) -> bool: return feature.interact(place)) or _wild.try_interact(place):
			return true
	return _features.any(func(feature: WorldFeature) -> bool: return feature.answers_last() and feature.interact(player.position))


## Where the mark hangs over whoever would answer the interact key now, or
## WorldFeature.NOBODY. It asks in the order of try_interact().
func mark_place() -> Vector2:
	var creatures := _wild.close_to(player.position, REACHES[-1])
	var in_turn := _in_turn(creatures, Rect2(player.position, Vector2.ZERO).grow(REACHES[-1] + 1.0))
	for reach in REACHES:
		var place := player.position + player.ahead() * reach
		for feature in in_turn:
			var mark := feature.mark_over(place)
			if mark != WorldFeature.NOBODY:
				return mark
		var creature := _wild.who_answers(place, creatures)
		if creature != null:
			return creature.mark_place()
	for feature in _features:
		if feature.answers_last():
			return feature.mark_over(player.position)
	return WorldFeature.NOBODY


## The features in the order in which they are asked, without the one who answers last, and
## without those that have no mark for any place in this area. Those who are meant before
## others are not asked while a creature waits beside the player.
func _in_turn(close: Array[VisibleCreature], area := WorldFeature.EVERYWHERE) -> Array[WorldFeature]:
	var is_awaited := _wild.who_waits(close) != null
	var in_turn: Array[WorldFeature] = []
	var later: Array[WorldFeature] = []
	for feature in _features:
		if not feature.marks_in.intersects(area) or feature.answers_last():
			continue
		if feature.answers_first():
			if not is_awaited:
				in_turn.append(feature)
		else:
			later.append(feature)
	in_turn.append_array(later)
	return in_turn


## Battle these creatures and wait for the end. Returns won, lost, withdrawn or
## befriended. After a loss the player already stands at the clinic.
func battle(opponents: Array[CreatureInstance], kind: BattleState.Kind) -> StringName:
	_wild.begin_encounter()
	var result: StringName = await battle_runner.call(opponents, kind)
	if result == &"lost":
		_wild.show_everybody()
	return result


## The EXP for a friend who was made without a battle. Call it once the friend has
## joined, and wait for it: it also saves, and shows the summary.
func reward_friendship(friend: CreatureInstance) -> void:
	await friendship_rewarder.call(friend)


## What lies around a battle that begins where the player stands: town, forest, hollow
## or farms.
func battle_place() -> StringName:
	if is_at_farms(player.position):
		return &"farms"
	if player.position.x >= HOLLOW_X:
		return &"hollow"
	return &"town" if player.position.x < TOWN_EDGE else &"forest"


## The player goes up to a wild creature, or it `attacks` and has reached them. That begins
## a battle, but not at once with whoever came over by itself or is much too strong.
func meet(found: VisibleCreature, attacks := false) -> void:
	if not greeter.is_valid() or not greeter.call(found, attacks):
		found.start_encounter()


## Battle a wild creature of the world. Whoever takes the place of a defeated one
## is a level higher.
func start_encounter(found: VisibleCreature) -> StringName:
	creature_met.emit(found)
	var wild := CreatureInstance.new(ContentCatalog.creature(found.creature_id()), found.level)
	var result := await battle([wild], BattleState.Kind.WILD)
	if result == &"won":
		found.level = mini(found.level + 1, found.spawn.highest_level)
	return result


## The world rests while the player may not move. An encounter is over when they
## may again.
func set_player_input_enabled(enabled: bool) -> void:
	if player.input_enabled and not enabled:
		# Whatever opens now is not walked through.
		HeldKeys.let_go_first()
	player.input_enabled = enabled
	if enabled:
		_wild.end_encounter()


## Move the player at once, without the camera gliding after them.
func place_player(position_value: Vector2) -> void:
	_wild.show_all()
	if FORMER_LANE.has_point(position_value):
		position_value = FarmsLayout.at(FarmsLayout.BY_ROAD_END)
	player.position = _inside_world(position_value, position_value)
	_camera.reset_smoothing()


## Where a step really ends: inside the world, out of what is solid, and
## sliding along it. A player who already stands in a blocked place may walk
## out, so that nothing can ever lock them in.
func limit_step(from: Vector2, to: Vector2) -> Vector2:
	return _slide(from, _inside_world(to, from), _is_blocked)


## The same for a wild creature, which stays in its home and off safe ground.
func limit_creature_step(from: Vector2, to: Vector2, home: Rect2) -> Vector2:
	to = to.clamp(home.position, home.end)
	# Whoever stands still may stay, wherever that is, and most of them do.
	return to if to == from else _slide(from, to, _is_closed_to_creatures)


## The settlement, the surroundings of the clinic, and the farmyard.
func is_safe_ground(position_value: Vector2) -> bool:
	if is_at_farms(position_value):
		return FarmsLayout.is_in(position_value, FarmsLayout.YARD)
	return position_value.x < SETTLEMENT_RIGHT or position_value.distance_to(CLINIC_DOOR) < CLINIC_PEACE


static func is_at_farms(position_value: Vector2) -> bool:
	return FarmsLayout.AREA.has_point(position_value)


func _slide(from: Vector2, to: Vector2, is_closed: Callable) -> Vector2:
	if not is_closed.call(to) or is_closed.call(from):
		return to
	for slide: Vector2 in [Vector2(to.x, from.y), Vector2(from.x, to.y)]:
		if not is_closed.call(slide):
			return slide
	return from


## Inside the farms for whoever comes `from` there, else inside town and forest.
func _inside_world(position_value: Vector2, from := Vector2.ZERO) -> Vector2:
	var area := FarmsLayout.AREA if is_at_farms(from) else Rect2(Vector2.ZERO, WORLD_SIZE)
	area = area.grow(-EDGE_MARGIN).grow_side(SIDE_TOP, EDGE_MARGIN - HEAD_ROOM)
	return position_value.clamp(area.position, area.end)


func _is_blocked(position_value: Vector2) -> bool:
	if _scenery.blocks(position_value):
		return true
	for feature in _features:
		if feature.blocks(position_value):
			return true
	return false


func _is_closed_to_creatures(position_value: Vector2) -> bool:
	return is_safe_ground(position_value) or _is_blocked(position_value)


func _add_player_collision() -> void:
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(20, 20)
	shape.shape = rectangle
	player.add_child(shape)


## The plain ground of the Hollow. Its own scenery comes from world features.
func _draw() -> void:
	draw_rect(Rect2(HOLLOW_X, 0, WORLD_SIZE.x - HOLLOW_X, WORLD_SIZE.y), HOLLOW_GROUND)


func creature_named(creature_name: String) -> VisibleCreature:
	for creature in _creatures:
		if creature.creature_name == creature_name:
			return creature
	return null
