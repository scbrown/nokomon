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
## Between two trees and the rocks of the Hollow. The only way in was along the upper edge.
const NOOK := Rect2(1842, 0, 78, 72)
## The player reaches what is near them, and then a little farther the way they look.
const REACHES: Array[float] = [0.0, 24.0, 48.0]
## Whoever stands so near to the player may be talking to them.
const TALKS := 80.0
## Two who could answer are about equally near when one is no more than this farther away
## than the other. Then the way the player looks decides.
const ABOUT_AS_NEAR := 16.0
## Whoever has just talked to the player answers again only after a step, or after so many
## seconds: the press after the last line does not begin the same talk again.
const TALKED_SECONDS := 1.5
const STEP := 6.0
const FEATURES_FOLDER := "res://src/world/features/"
const CLINIC_DOOR := Vector2(634, 800)
## Brassleaf's ground is everything to the left of here, with all its buildings.
const SETTLEMENT_RIGHT := 864
## About half of what the window shows.
const SIGHT := 420.0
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
## Who answered the key last: a feature or a creature, and of the feature which one.
var _talked_with: Object
var _talked_id := &""
## Seconds until they answer again, and where the player stood when the talk was over.
var _talked_left := 0.0
var _talked_at := Vector2.INF
## Only the talk that a press began keeps its speaker quiet afterwards, not one the game
## began by itself later: the frame of the press, whether that talk is still open, and the
## frame in which a part of it closed (a talk may go on at once with a question).
var _pressed_frame := -10
var _talk_open := false
var _talk_closed_frame := -10


## Somebody who would take the interact key: a feature or a wild creature, which one of the
## feature (see WorldFeature.answerer()), the place it was asked for, the mark over it and
## where it stands. Without `who` nobody answers, because whoever has just talked keeps quiet.
class Answer:
	extends RefCounted
	var who: Object
	var id: StringName
	var place: Vector2
	var mark: Vector2
	var at: Vector2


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
		if not _has_marks(feature):
			feature.marks_in = Rect2()
	dialogue.opened.connect(func() -> void: get_tree().call_group(WorldWords.SAYING, &"let_talk"))
	dialogue.opened.connect(_begin_talk)
	dialogue.closed.connect(_end_talk)
	# Whoever has just talked may have something new to say once anything has changed.
	session.world_state.changed.connect(func(_key: StringName) -> void:
		if not _talk_open:
			_talked_left = 0.0
	)
	var place := waking_place(player.position)
	if place != player.position:
		place_player(place)


## Whether this feature's script has a mark_over() of its own. One without it has no mark
## anywhere and is not asked for one in every frame.
static func _has_marks(feature: WorldFeature) -> bool:
	var count := 0
	for method in feature.get_script().get_script_method_list():
		if method.name == &"mark_over":
			count += 1
	# The list has the method of WorldFeature, too.
	return count > 1


## Where a game goes on that was closed here. The world may have changed since then.
func waking_place(place: Vector2) -> Vector2:
	if _inside_world(place, place) != place:
		place = _into_the_open(place)
	for feature in _features:
		place = feature.wakes_at(place)
	# A house, a tree or a rock that no feature has answered for.
	return _into_the_open(place)


## The player and everybody who stands with them, as they are on the screen.
func who_talks() -> Array[Rect2]:
	var bodies: Array[Rect2] = [SeeThrough._body_of(player)]
	for group: StringName in [MakingRoom.PEOPLE, SeeThrough.SEEN]:
		for who: Node2D in get_tree().get_nodes_in_group(group):
			if who != player and who.is_visible_in_tree() and who.global_position.distance_to(player.global_position) <= TALKS:
				bodies.append(SeeThrough._body_of(who))
	for index in bodies.size():
		bodies[index] = get_canvas_transform() * bodies[index]
	return bodies


## The interact key was pressed. Whoever has the mark answers, and nobody else: the same
## _answer() decides for both. Without a mark only a feature in the middle of something takes
## the key (WorldFeature.is_busy()), so that the press does not tell of nobody near.
func try_interact() -> bool:
	var answer := _answer()
	if answer == null:
		return _features.any(func(feature: WorldFeature) -> bool: return feature.is_busy())
	if answer.who == null:
		# Whoever has just talked keeps the key for a moment, so that nobody behind them takes it.
		return true
	var took := true
	_pressed_frame = Engine.get_process_frames()
	_talk_open = false
	if answer.who is VisibleCreature:
		meet(answer.who)
	else:
		took = (answer.who as WorldFeature).interact(answer.place)
	if took:
		_talked_with = answer.who
		_talked_id = answer.id
		_talked_left = 0.0
	else:
		_talk_open = false
	return took


## Where the mark hangs over whoever would answer the interact key now, or
## WorldFeature.NOBODY. It is the one try_interact() asks.
func mark_place() -> Vector2:
	var answer := _answer()
	return answer.mark if answer != null else WorldFeature.NOBODY


## Whoever answers the key now, or null: the nearest of all, features and creatures alike.
## Of two about equally near, the one the player looks at. Those who answer last are asked
## only when nobody else answers. Whoever has just talked is left out for a moment, and
## while they would have answered, those who answer last are not asked either: then the
## answer has nobody in it.
func _answer() -> Answer:
	var creatures := _wild.close_to(player.position, REACHES[-1])
	var places: Array[Vector2] = []
	var ahead: Array[VisibleCreature] = []
	var waits := false
	for reach in REACHES:
		places.append(player.position + player.ahead() * reach)
		ahead.append(_wild.who_answers(places[-1], creatures))
		waits = waits or _wild.waits(ahead[-1])
	var in_turn := _in_turn(Rect2(player.position, Vector2.ZERO).grow(REACHES[-1] + 1.0), waits)
	var found: Array[Answer] = []
	var rests := false
	for index in places.size():
		var place := places[index]
		for feature in in_turn:
			var mark := feature.mark_over(place)
			if mark != WorldFeature.NOBODY:
				rests = _add_answer(found, feature, feature.answerer(place), place, mark, feature.answers_from(player.position, place, mark)) or rests
		var creature := ahead[index]
		if creature != null:
			rests = _add_answer(found, creature, &"", place, creature.mark_place(), creature.feet()) or rests
	if found.is_empty() and not rests:
		for feature in _features:
			var mark := feature.mark_over(player.position) if feature.answers_last() else WorldFeature.NOBODY
			if mark != WorldFeature.NOBODY:
				rests = _add_answer(found, feature, feature.answerer(player.position), player.position, mark, player.position) or rests
	if found.is_empty() and rests:
		var quiet := Answer.new()
		quiet.mark = WorldFeature.NOBODY
		return quiet
	return _nearest(found, player.position, player.ahead())


## Each one under each mark once, where they are first asked, and not whoever has just
## talked: one feature may have a mark for each thing in it, such as the reeds and the snag
## of the pool. True when
## this one was left out because they have just talked.
func _add_answer(found: Array[Answer], who: Object, id: StringName, place: Vector2, mark: Vector2, at: Vector2) -> bool:
	if _rests(who, id):
		return true
	for other in found:
		if other.who == who and other.id == id and other.mark == mark:
			return false
	var answer := Answer.new()
	answer.who = who
	answer.id = id
	answer.place = place
	answer.mark = mark
	answer.at = at
	found.append(answer)
	return false


## The nearest, or of those about as near as that one the one most straight ahead. The
## first that is asked wins where all else is equal.
static func _nearest(found: Array[Answer], from: Vector2, ahead: Vector2) -> Answer:
	var nearest := INF
	for answer in found:
		nearest = minf(nearest, from.distance_to(answer.at))
	var best: Answer = null
	var best_ahead := -INF
	for answer in found:
		if from.distance_to(answer.at) > nearest + ABOUT_AS_NEAR:
			continue
		var way := answer.at - from
		var straight := ahead.dot(way.normalized()) if not way.is_zero_approx() else 1.0
		if best == null or straight > best_ahead + 0.01:
			best = answer
			best_ahead = straight
	return best


## Whether this one has just talked, and the player has not moved since. They are known by
## who they are, not by where their mark hangs, which moves when they walk.
func _rests(who: Object, id: StringName) -> bool:
	if _talked_left <= 0.0 or not is_instance_valid(_talked_with) or who != _talked_with or id != _talked_id:
		return false
	return player.position.distance_to(_talked_at) <= STEP


## Whoever talks now has more to say the next time, as somebody who keeps silent at first:
## then they answer the next press at once, not only a moment later.
func has_more_to_say() -> void:
	_talk_open = false


## A talk opens: the one the press has just begun, or the next part of it.
func _begin_talk() -> void:
	var now := Engine.get_process_frames()
	_talk_open = now - _pressed_frame <= 1 or now - _talk_closed_frame <= 1
	if _talk_open:
		_talked_left = 0.0


## A talk closes. Only the end of one that a press began keeps its speaker quiet a moment.
func _end_talk() -> void:
	if not _talk_open or not is_instance_valid(_talked_with):
		return
	_talk_open = false
	_talk_closed_frame = Engine.get_process_frames()
	_talked_left = TALKED_SECONDS
	_talked_at = player.position


func _process(delta: float) -> void:
	# A door can take the press and finish fading before its first line opens.
	var now := Engine.get_process_frames()
	if now - _pressed_frame <= 1 and not _talk_open and _talked_with is WorldFeature and _talked_with.is_busy():
		_pressed_frame = now
	_talked_left = maxf(0.0, _talked_left - delta)


## The features in the order in which they are asked, without those who answer last, and
## without those that have no mark for any place in this area. Those who are meant before
## others are not meant while a creature waits beside the player.
## `somebody_waits` tells whether a creature waits, see WildCreatures.who_waits().
func _in_turn(area: Rect2, somebody_waits: bool) -> Array[WorldFeature]:
	var in_turn: Array[WorldFeature] = []
	var later: Array[WorldFeature] = []
	for feature in _features:
		if not feature.marks_in.intersects(area) or feature.answers_last():
			continue
		if not feature.answers_first():
			later.append(feature)
		elif not somebody_waits:
			in_turn.append(feature)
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
	# Somewhere else everybody answers at once again.
	_talked_left = 0.0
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


## Whether something stands here that nobody walks through now.
func is_solid(position_value: Vector2) -> bool:
	return _is_blocked(position_value)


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


## Where a saved game goes on that was closed at a place where nobody can stand now: closer to
## the upper edge than one can go, or where something has been built since. Below comes
## before above, and straight on before the sides. Nobody else is moved.
func _into_the_open(place: Vector2) -> Vector2:
	if _inside_world(place, place) == place and not _is_blocked(place):
		return place
	for distance in range(0, 480, 12):
		for side: float in [0.0, -1.0, 1.0]:
			for along in range(0, distance + 1, 12):
				for down: float in [1.0, -1.0]:
					var open := _inside_world(place, place) + Vector2(side * (distance - along), down * along)
					if _inside_world(open, place) == open and not _is_blocked(open):
						return open
	return place


## Inside the farms for whoever comes `from` there, else inside town and forest.
func _inside_world(position_value: Vector2, from := Vector2.ZERO) -> Vector2:
	var area := FarmsLayout.AREA if is_at_farms(from) else Rect2(Vector2.ZERO, WORLD_SIZE)
	area = area.grow(-EDGE_MARGIN).grow_side(SIDE_TOP, EDGE_MARGIN - HEAD_ROOM)
	return position_value.clamp(area.position, area.end)


func _is_blocked(position_value: Vector2) -> bool:
	if NOOK.has_point(position_value) or _scenery.blocks(position_value):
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


## Who can be seen from here, the nearest first.
func species_near(place: Vector2, reach := SIGHT) -> Array[StringName]:
	var near := _creatures.filter(func(creature: VisibleCreature) -> bool:
		return creature.is_visible_in_tree() and not creature.is_away and creature.feet().distance_to(place) <= reach)
	near.sort_custom(func(left: VisibleCreature, right: VisibleCreature) -> bool:
		return left.feet().distance_to(place) < right.feet().distance_to(place))
	var species: Array[StringName] = []
	for creature in near:
		if not species.has(creature.creature_id()):
			species.append(creature.creature_id())
	return species


func creature_named(creature_name: String) -> VisibleCreature:
	for creature in _creatures:
		if creature.creature_name == creature_name:
			return creature
	return null
