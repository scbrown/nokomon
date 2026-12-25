extends WorldFeature
## The player writes the Field Journal on the way: whoever comes into sight gets a
## picture, whoever stands still near a wild creature learns how it lives, and what the
## night and the rain change for one is written down as soon as it is seen. Friends who
## walk along for long enough show what hurts them.

const Pool := preload("res://src/world/features/pool.gd")

## How near a creature has to be to be drawn or watched.
const SIGHT := 300.0
## A creature that hides is not seen.
const CLEAR := 0.6
const WATCH_SECONDS := 4.0
## Walking together goes into the journal in pieces of so many seconds.
const TRAVEL_STEP := 10
## Above the head of the player while they write.
const NOTEBOOK_PLACE := Vector2(0, -72)
const NOTEBOOK: Array[Texture2D] = [
	preload("res://assets/gen/journal_writing_0.png"),
	preload("res://assets/gen/journal_writing_1.png"),
	preload("res://assets/gen/journal_writing_2.png"),
]

## Seconds of watching so far, by species. Walking on interrupts it and loses nothing.
var _watched: Dictionary[StringName, float] = {}
## Seconds of walking that the journal has not counted yet.
var _walked := 0.0
var _notebook: Sprite2D


func setup() -> void:
	_notebook = WorldArt.lay(self, NOTEBOOK[0], Vector2.ZERO)
	_notebook.name = "Notebook"
	_notebook.centered = true
	_notebook.z_index = 4
	_notebook.hide()
	world.creature_met.connect(_on_creature_met)


func _physics_process(delta: float) -> void:
	var player := world.player
	if not player.input_enabled:
		_notebook.hide()
		return
	_travel(delta)
	var nearest: VisibleCreature
	for creature in _creatures_in_sight():
		var species := creature.creature_id()
		if not session.journal.has_seen(species) or not session.journal.has_sighted(species):
			# This goes into the next save. Walking about does not write one.
			session.journal.note_seen(species, place_of(creature))
		var habit := hour_of(creature)
		if not habit.is_empty():
			session.journal.note_hour(species, habit)
		if not session.journal.has_watched(species) and (nearest == null or _distance(creature) < _distance(nearest)):
			nearest = creature
	if nearest != null and player.velocity.is_zero_approx():
		_watch(nearest.creature_id(), delta)
	else:
		_notebook.hide()


func _travel(delta: float) -> void:
	if world.player.velocity.is_zero_approx():
		return
	_walked += delta
	if _walked < TRAVEL_STEP:
		return
	_walked -= TRAVEL_STEP
	if session.journal.note_travel(session.party, TRAVEL_STEP):
		session.save()


func _watch(species: StringName, delta: float) -> void:
	_watched[species] = _watched.get(species, 0.0) + delta
	var part := _watched[species] / WATCH_SECONDS
	_notebook.position = world.player.position + NOTEBOOK_PLACE
	_notebook.texture = NOTEBOOK[mini(int(part * NOTEBOOK.size()), NOTEBOOK.size() - 1)]
	_notebook.visible = part < 1.0
	if part >= 1.0:
		session.journal.note_watched(species)
		session.save()


func _creatures_in_sight() -> Array[VisibleCreature]:
	var result: Array[VisibleCreature] = []
	for creature: VisibleCreature in get_tree().get_nodes_in_group(VisibleCreature.WILD):
		if creature.is_visible_in_tree() and creature.self_modulate.a >= CLEAR and _distance(creature) <= SIGHT:
			result.append(creature)
	return result


func _distance(creature: VisibleCreature) -> float:
	return creature.feet().distance_to(world.player.position)


## The start of an encounter with a wild creature, while it still does what it did.
func _on_creature_met(creature: VisibleCreature) -> void:
	session.journal.note_seen(creature.creature_id(), place_of(creature))
	session.journal.note_met(creature.creature_id(), way_of(creature))


## As in FieldJournal.PLACES, or the spawn that says where it lives.
static func place_of(creature: VisibleCreature) -> String:
	if ContentCatalog.spawn(creature.spawn.id) != null and not creature.spawn.whereabouts.is_empty():
		return creature.spawn.id
	if ExplorationWorld.is_at_farms(creature.position):
		return "farms"
	var pool := Rect2(Pool.ORIGIN, Vector2.ONE * float(Pool.SIZE))
	return "pool" if pool.grow(SIGHT).has_point(creature.position) else "forest"


## What the hour or the rain makes it do now: a key of FieldJournal.HOURS, or "".
static func hour_of(creature: VisibleCreature) -> String:
	match creature.spawn.comes:
		SpawnDefinition.Comes.AT_NIGHT:
			return "night"
		SpawnDefinition.Comes.IN_THE_RAIN:
			return "rain"
	if creature.behavior_rules == null:
		return ""
	match creature.behavior_rules.state:
		CreatureBehavior.State.SLEEP:
			return "asleep"
		CreatureBehavior.State.SHELTER:
			return "climbs" if creature.is_up else "shelters"
		CreatureBehavior.State.APPROACH, CreatureBehavior.State.WAIT:
			return "gentle" if creature.behavior_rules.is_gentle else ""
	return ""


static func way_of(creature: VisibleCreature) -> String:
	if creature.behavior_rules == null:
		return "reached"
	match creature.behavior_rules.state:
		CreatureBehavior.State.APPROACH, CreatureBehavior.State.WAIT:
			return "came"
		CreatureBehavior.State.SETTLED:
			return "trusted"
		CreatureBehavior.State.CHARGE:
			return "charged"
	return "reached"
