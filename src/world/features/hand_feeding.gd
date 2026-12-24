extends WorldFeature
## Food from the hand. A creature that has come over and waits with a heart can be offered
## a treat right there, without a battle. Whether it takes one is up to its
## RecruitmentCondition, as in a battle, and the player may still battle it.

const OFFER := "Offer a %s"
const BATTLE := "Battle it"
const LEAVE := "Leave it be"
const NO_FOOD := "Your satchel holds no food."

## From the feet, in world units: the hand of the player and the mouth of the creature.
const HAND := Vector2(0, -21)
const MOUTH := Vector2(0, -18)
## How far the treat stays away from the middle of a creature.
const NOSE := 27.0
const REACH_SECONDS := 0.5
## The creature eats at this distance beside the player, so that both are seen.
const BESIDE := 62.0
const STEP_SPEED := 130.0
const BITE_SECONDS := 0.28

## A crumbly treat, one letter for each source pixel, as large as a hand can hold.
const TREAT: PackedStringArray = [".####.", "#+++o#", "#+o++#", "#o++o#", ".####."]
const COLORS: Dictionary[String, Color] = {
	"#": Color("#5b3a21"), "+": Color("#c98f4a"), "o": Color("#ecc987"),
}
## It is eaten so many source pixels at a time.
const BITE := 2

var _busy := false
var _treat: Node2D
var _bites := 0
## The creature eats it from the right.
var _from_right := true


func setup() -> void:
	world.hand_feeder = _greet
	_treat = Node2D.new()
	_treat.name = "Treat"
	_treat.z_index = 2
	_treat.draw.connect(_draw_treat)
	_treat.hide()
	add_child(_treat)


## Nothing else happens while a creature eats.
func answers_first() -> bool:
	return _busy


func interact(_player_position: Vector2) -> bool:
	return _busy


## False when this creature takes no food as it is now. Then it is met like any other.
func _greet(creature: VisibleCreature) -> bool:
	var wild := CreatureInstance.new(ContentCatalog.creature(creature.creature_id()), creature.level)
	var condition := wild.definition.recruitment
	if condition == null or not condition.accepts_treat(wild):
		return false
	_ask(creature, wild)
	return true


func _ask(creature: VisibleCreature, wild: CreatureInstance) -> void:
	_busy = true
	var treat := session.inventory.first_treat()
	# Whoever goes on without reading battles nobody.
	var options: PackedStringArray = [LEAVE, BATTLE]
	if treat != null:
		options = [OFFER % treat.display_name, BATTLE, LEAVE]
	var hint := wild.definition.recruitment.hint if treat != null else NO_FOOD
	# The first of them gives food away, so one press too many must not choose it.
	var question := "%s has come over to you. %s" % [wild.nickname, hint]
	var picked := options[await dialogue.choose(question, options, true)]
	match picked:
		LEAVE:
			var rules := creature.behavior_rules as CuriousBehavior
			if rules != null:
				rules.is_left_be = true
		BATTLE:
			creature.start_encounter()
		_:
			await _feed(creature, wild, treat)
	_busy = false


func _feed(creature: VisibleCreature, wild: CreatureInstance, treat: InventoryItemDefinition) -> void:
	world.creature_met.emit(creature)
	world.set_player_input_enabled(false)
	await _hold_out(creature)
	var species := wild.definition.species_name
	await dialogue.say(species, [
		"It eats the %s out of your hand, down to the last crumb." % treat.display_name,
		"Then it looks up at you and does not go back.",
	])
	wild.nickname = await dialogue.ask("%s wants to come along. What will you call it?" % species, species)
	# All at once, so that whoever closes the game before this still has the food.
	var in_party := session.add_friend(wild)
	session.world_state.set_fact(creature.spawn.fact(), true)
	session.inventory.remove_item(treat.id)
	creature.leave(creature.spawn.return_seconds)
	# This saves the EXP and the new friend together.
	await world.reward_friendship(wild)
	await dialogue.say(wild.nickname, [
		"%s joins your party." % wild.nickname if in_party
		else "Your party is full, so %s goes ahead to the sanctuary behind the clinic." % wild.nickname
	])
	world.friend_welcomed.emit()


## The creature steps to the side of the player where the familiar is not, or to the
## other one if there is no room.
func _come_beside(creature: VisibleCreature) -> void:
	var place := world.player.position
	var familiar: Node2D = world.get_node("Familiar").companion
	var side := -1.0 if familiar.position.x > place.x else 1.0
	for step: float in [side, -side]:
		var spot := place + Vector2(step * BESIDE, 0)
		if world.limit_creature_step(creature.feet(), spot, creature.behavior_rules.home) != spot:
			continue
		while creature.feet().distance_to(spot) > 0.5:
			var delta := get_physics_process_delta_time()
			creature.move_feet(creature.feet().move_toward(spot, STEP_SPEED * delta), place, delta)
			await get_tree().physics_frame
		return


## The treat goes from the hand to the creature, which eats it bite by bite.
func _hold_out(creature: VisibleCreature) -> void:
	var player := world.player
	await _come_beside(creature)
	var to_right := creature.position.x > player.position.x
	player.face("right" if to_right else "left")
	_from_right = to_right
	_eat(0)
	var side := -1.0 if to_right else 1.0
	_treat.position = player.position + HAND
	_treat.show()
	var way := create_tween()
	way.tween_property(_treat, "position", creature.feet() + MOUTH + Vector2(side * NOSE, 0), REACH_SECONDS)
	for bite in TREAT[0].length() / BITE:
		way.tween_callback(creature.nod.bind(true))
		way.tween_interval(BITE_SECONDS / 2)
		way.tween_callback(creature.nod.bind(false))
		way.tween_callback(_eat.bind(bite + 1))
		way.tween_interval(BITE_SECONDS / 2)
	await way.finished
	_treat.hide()


func _eat(bites: int) -> void:
	_bites = bites
	_treat.queue_redraw()


## What is left of it.
func _draw_treat() -> void:
	var size := Vector2i(TREAT[0].length(), TREAT.size())
	for y in size.y:
		for x in size.x:
			var eaten := size.x - 1 - x if _from_right else x
			if TREAT[y][x] == "." or eaten < _bites * BITE:
				continue
			var at := (Vector2(x, y) - Vector2(size) / 2) * ExplorationWorld.PIXEL
			_treat.draw_rect(Rect2(at, Vector2.ONE * ExplorationWorld.PIXEL), COLORS[TREAT[y][x]])
