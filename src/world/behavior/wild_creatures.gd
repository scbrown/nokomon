class_name WildCreatures
extends Node2D
## Puts the creatures of src/data/spawns/ into the world, moves them as their
## CreatureBehavior decides, and settles what becomes of them after an encounter.
## Nothing moves while the player may not: in a menu, a dialogue or a battle.

const TOUCH_RADIUS := 78.0
## Nobody hunts the player for so long after an encounter.
const SAFE_SECONDS := 8.0
## How long a creature that ran away stays hidden. After an encounter it is seen again as
## soon, but it is tired and rests at its place for the rest of its time.
const HIDE_SECONDS := 6.0
## Creatures do not come back while the player is this near to their place.
const RETURN_DISTANCE := 260.0
## Whoever only wanders about this far from the player, and whose picture is this far
## out of the view, is out of sight. The sign over its head has room in that.
const FAR_AWAY := 500.0
const OUT_OF_VIEW := 60.0

var world: ExplorationWorld
## Null until the save is loaded. Without one nobody can be befriended.
var session: GameSession
var creatures: Array[VisibleCreature] = []
var _player := CreatureBehavior.PlayerView.new()
var _safe_seconds := 0.0
var _in_encounter := false
## The creature in it, or null when a world feature started it.
var _met: VisibleCreature
var _friends_before := 0


func _ready() -> void:
	y_sort_enabled = true
	for spawn in ContentCatalog.spawns():
		_add_creature(spawn)


## Creatures that joined the player before are gone, and their successors here.
func use_session(game_session: GameSession) -> void:
	session = game_session
	session.is_resting = is_resting
	# So that the fact is in the first save after the new friend has joined.
	session.saving.connect(_note_friendship)
	for creature in creatures:
		if _is_gone(creature.spawn):
			creature.leave(0.0)
		elif creature.is_away and _may_return(creature.spawn):
			creature.come_back()


## Whether the creature of this spawn is tired after a battle.
func is_resting(spawn: SpawnDefinition) -> bool:
	return creatures.any(func(creature: VisibleCreature) -> bool: return creature.spawn.id == spawn.id and creature.is_resting())


## Meet the nearest creature in reach of this place.
func try_interact(place := world.player.position) -> bool:
	var creature := who_answers(place)
	if creature == null:
		return false
	world.meet(creature)
	return true


## The nearest creature in reach of this place, or null. `among` may leave out whoever is
## not close enough for certain, see close_to().
func who_answers(place: Vector2, among := creatures) -> VisibleCreature:
	var nearest: VisibleCreature = null
	var distance := INF
	for creature in among:
		var away := creature.feet().distance_squared_to(place)
		if away < distance and creature.is_in_reach(place):
			nearest = creature
			distance = away
	return nearest


## All creatures that could be in reach of some place that is not farther from here than this.
func close_to(place: Vector2, distance: float) -> Array[VisibleCreature]:
	var close: Array[VisibleCreature] = []
	for creature in creatures:
		if creature._player_nearby or creature.feet().distance_to(place) <= distance + TOUCH_RADIUS + 1.0:
			close.append(creature)
	return close


## The creature that has come over to the player and waits with a heart, or null. It is
## meant before a person who stands there, until the player has left it be. `among` may
## leave out whoever is not close enough for certain, see close_to().
func who_waits(among := creatures) -> VisibleCreature:
	if not world.player.input_enabled:
		return null
	for reach in ExplorationWorld.REACHES:
		var creature := who_answers(world.player.position + world.player.ahead() * reach, among)
		if waits(creature):
			return creature
	return null


## Whether this one, who answers at some place, has come over and waits; see who_waits().
func waits(creature: VisibleCreature) -> bool:
	if creature == null or not world.player.input_enabled:
		return false
	var rules := creature.behavior_rules as CuriousBehavior
	return rules != null and creature.waits_for_player() and not rules.is_left_be


## Any encounter, with one of these creatures or with one of a world feature.
func begin_encounter() -> void:
	_in_encounter = true
	_friends_before = _friend_count()


## The player may walk again. A creature that made friends meanwhile now travels
## with the player; any other goes home and is tired for a while.
func end_encounter() -> void:
	if not _in_encounter:
		return
	_in_encounter = false
	_safe_seconds = SAFE_SECONDS
	if _met != null:
		_note_friendship()
		if _met.spawn.roams:
			_met.leave(HIDE_SECONDS, _met.spawn.return_seconds - HIDE_SECONDS)
		else:
			_met.leave(_met.spawn.return_seconds)
		_met = null


## After a lost battle the player wakes far away. Whoever was only out of sight for a
## moment is home before they are back, so that the woods are not empty. Those who move
## in after somebody else still take their time.
func show_everybody() -> void:
	for creature in creatures:
		if creature.is_away and creature.away_seconds <= HIDE_SECONDS and _may_return(creature.spawn) and _is_far_from_home(creature):
			creature.come_back()


## Nobody hunts the player for a while.
func give_peace() -> void:
	_safe_seconds = SAFE_SECONDS


func _physics_process(delta: float) -> void:
	var view := WorldArt.view_of(self).grow(OUT_OF_VIEW)
	for creature in creatures:
		creature.is_in_sight = not _is_far(creature, view)
	if not world.player.input_enabled:
		return
	_look_at_player(delta)
	for creature in creatures:
		if creature.is_away:
			_wait_to_return(creature, delta)
		elif not _is_time_for(creature.spawn):
			if creature.fade_out(delta):
				creature.leave(0.0)
		elif creature.behavior_rules != null:
			_move(creature, delta)
		if not world.player.input_enabled:
			return  # That one started an encounter.


## For a player who comes from far away at once.
func show_all() -> void:
	for creature in creatures:
		creature.is_in_sight = true


## `view` is what is in the window, and a little around it.
func _is_far(creature: VisibleCreature, view: Rect2) -> bool:
	return (
		creature.behavior_rules != null
		and creature.behavior_rules.state in [CreatureBehavior.State.WANDER, CreatureBehavior.State.ON_ITS_WAY]
		and creature.feet().distance_to(world.player.position) > FAR_AWAY
		and not view.intersects(creature.picture_rect())
	)


func _look_at_player(delta: float) -> void:
	_safe_seconds = maxf(0.0, _safe_seconds - delta)
	_player.place = world.player.position
	_player.may_be_attacked = _safe_seconds == 0.0 and not world.is_safe_ground(_player.place)
	if world.player.velocity.is_zero_approx():
		_player.still_seconds += delta
	else:
		_player.still_seconds = 0.0
		_player.facing = world.player.velocity.normalized()


func _move(creature: VisibleCreature, delta: float) -> void:
	var rules := creature.behavior_rules
	if session != null:
		var spawn := creature.spawn
		# Most of them have no such habits, and then there is no need to ask the clock.
		rules.is_sleepy = spawn.sleeps != 0 and spawn.is_asleep(session.clock)
		rules.is_gentle = spawn.gentle != 0 and spawn.is_gentle(session.clock)
		rules.shelter = spawn.rain_shelter if spawn.takes_shelter(session.clock) else Vector2.INF
	var from := creature.feet()
	var wanted := rules.step(delta, from, _player)
	var to := _climb(creature, from + wanted * delta)
	if not creature.is_up:
		to = world.limit_creature_step(from, from + wanted * delta, rules.bounds())
	creature.move_feet(to, _player.place, delta)
	match rules.event:
		CreatureBehavior.Event.LEFT:
			creature.leave(HIDE_SECONDS)
		CreatureBehavior.Event.ATTACKED:
			world.meet(creature, true)


## On the way to a shelter that is on top of something solid, and down from it again, nothing
## solid is in the way. Whoever is up there is drawn in front of it.
func _climb(creature: VisibleCreature, to: Vector2) -> Vector2:
	var shelter := creature.spawn.rain_shelter
	var may_climb := (
		creature.behavior_rules.state in [CreatureBehavior.State.SHELTER, CreatureBehavior.State.ON_ITS_WAY]
		and shelter != Vector2.ZERO and world.is_solid(shelter)
	)
	var is_up := may_climb and world.is_solid(to)
	if is_up != creature.is_up:
		creature.is_up = is_up
	return to


func _wait_to_return(creature: VisibleCreature, delta: float) -> void:
	if not _may_return(creature.spawn):
		return
	creature.away_seconds -= delta
	if creature.away_seconds <= 0.0 and _is_far_from_home(creature):
		creature.come_back()


## The player is, so nobody appears before their eyes.
func _is_far_from_home(creature: VisibleCreature) -> bool:
	return creature.spawn.position.distance_to(world.player.position) > RETURN_DISTANCE


func _may_return(spawn: SpawnDefinition) -> bool:
	return _is_time_for(spawn) and not _is_gone(spawn) and (spawn.after.is_empty() or _is_befriended(spawn.after))


## Without a session there is no time of day yet.
func _is_time_for(spawn: SpawnDefinition) -> bool:
	return session == null or spawn.comes == SpawnDefinition.Comes.ALWAYS or spawn.is_about(session.clock)


## Its place stays empty from now on.
func _is_gone(spawn: SpawnDefinition) -> bool:
	return _is_befriended(spawn.id) and not spawn.always_another


func _is_befriended(spawn_id: StringName) -> bool:
	return session != null and session.world_state.get_fact(ContentCatalog.spawn(spawn_id).fact())


func _note_friendship() -> void:
	if _met != null and _friend_count() > _friends_before:
		session.world_state.set_fact(_met.spawn.fact(), true)


## Every new friend joins through GameSession.add_friend, into one of these.
func _friend_count() -> int:
	return session.party.size() + session.sanctuary.size() if session != null else 0


func _on_approached(creature: VisibleCreature) -> void:
	_met = creature
	world.start_encounter(creature)


func _add_creature(spawn: SpawnDefinition) -> void:
	var definition := ContentCatalog.creature(spawn.creature)
	var creature := VisibleCreature.new()
	creature.name = String(spawn.id).to_pascal_case()
	creature.spawn = spawn
	creature.level = spawn.lowest_level
	creature.creature_name = definition.species_name
	creature.behavior = definition.behavior
	creature.wants_battle = definition.recruitment == null
	creature.affinity_color = ContentCatalog.affinity(definition.affinity).color
	creature.creature_texture = definition.battle_texture
	creature.position = spawn.position
	if spawn.roams:
		creature.behavior_rules = _make_behavior(definition.behavior, spawn)
		creature.behavior_rules.way_to_bed = spawn.way_to_bed
	creature.add_to_group(VisibleCreature.WILD)
	creature.approached.connect(_on_approached.bind(creature).unbind(2))
	if not spawn.after.is_empty():
		creature.leave(spawn.return_seconds)
	elif spawn.comes != SpawnDefinition.Comes.ALWAYS:
		creature.leave(0.0)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = TOUCH_RADIUS
	shape.shape = circle
	shape.position.y = VisibleCreature.GROUND
	creature.add_child(shape)
	add_child(creature)
	creatures.append(creature)


func _make_behavior(behavior: String, spawn: SpawnDefinition) -> CreatureBehavior:
	var random_seed := String(spawn.id).hash()
	match behavior:
		"curious":
			return CuriousBehavior.new(spawn.home, random_seed)
		"wary":
			return WaryBehavior.new(spawn.home, random_seed)
	return AggressiveBehavior.new(spawn.home, random_seed)
