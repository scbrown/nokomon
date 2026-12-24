extends WorldFeature
## Drovewyrm and the old path through Fernwood. It walks last, behind everybody who comes
## this way, and since nobody does it lies at the path like a row of four stones. Three
## signs tell of it: the stone at the west end, the wall in the den (see tunnel.gd) and the
## skin it casts in the rain. For somebody who has understood all three it gets up, once
## they are in sight, and goes along behind them. The rules are in LastInLineBehavior.
##
## Nobody is sent here: neither the guide nor anybody in the town knows of it.

const SPAWN := &"drovewyrm"
## World facts, one for each sign.
const SIGNS: Array[StringName] = [&"drove_stone_read", &"drove_wall_read", &"drove_skin_read"]
## It has been seen to get up.
const SEEN := &"drove_seen"

const STONE := Vector2(993, 858)
const STONE_BASE := Rect2(966, 837, 57, 21)
const SKIN := Vector2(1560, 903)
## Whoever is farther south has the thicket in front of them and not the skin.
const SKIN_SOUTH := 24.0
const END := Rect2(912, 816, 216, 150)
const REACH := 72.0

## Whoever is in sight, but not beside it, is seen by it.
const SEES_FROM := 240.0
const SEES_TO := 390.0
## Of the way to it, so much must be straight ahead of somebody who is looking at it.
const IN_FRONT := 0.5
## It lies still for so long before it gets up again.
const PAUSE := 3.0
## How long each line about its getting up stands there, the first time.
const LINE_SECONDS := 3.2
## And how long it lies there with its chin on the ground.
const BOW_SECONDS := 2.4
## So far ahead one had better wait.
const FAR_AHEAD := 400.0
const FAMILIAR_ASIDE := Vector2(-57, 6)
## For the mark, in source pixels.
const ROW_HEIGHT := 28
const SKIN_HEIGHT := 26
const BED_HEIGHT := 15

const STONE_LINES: PackedStringArray = [
	"Hoof, paw and boot are cut into the stone. All of them go west.",
	"Under them, behind the last, runs one long wave. It is on every side of the stone, and it is always behind the last.",
]
const SKIN_LINES: PackedStringArray = [
	"A cast skin, as long as a cart and still wet. Whoever crept out of it has gone, and the ground behind is as smooth as a table.",
	"Four stiff plates stand along the back, one behind the other. The first is the tallest, the last no longer than your hand.",
]
const ROW_LINES: PackedStringArray = [
	"Four stones in a row. The first is the tallest, the last no longer than your hand.",
	"The moss between them has had about three summers to grow.",
]
const ROW_AT_NIGHT := "They are as cold as the ground."
const ROW_BY_DAY := "They are warm. That will be the sun."
const BED_LINES: PackedStringArray = ["The moss is pressed flat here, and there are four hollows in it. {name} lay here for three summers."]
const RISING: PackedStringArray = [
	"The four stones are getting up.",
	"It looks past you, down the path to the west.",
	"Somebody ought to be walking there.",
]
const QUESTION := "Four stones, and they breathe. What do you do?"
const ANSWERS: PackedStringArray = ["Leave it in peace.", "Knock on the tallest stone."]
const RESTS := "The stones do not move. It has had enough for today."
const COLD := "It is asleep, and as cold as the ground. It needs the sun to get up."

const LOOKS := "It looks past you, down the path."
const BOWS := "It lays its chin on the ground beside your boots and breathes out."
const COMES := "It is coming along behind you, without any hurry."
const FALLS_BEHIND := "It is falling behind. Somebody ought to wait for the last."
const WAITS := "It has stopped as well, and waits until you go on."
const AT_END := "Here the tracks end. Stand still until the last one is here."
const IS_THERE := "It has come up to the stone. Stay as you are."
const CROWDED := "It lies down again. It does not want to be fetched."
const LOST := "Nobody walks ahead of it any more. It has lain down again."

var _wyrm: VisibleCreature
var _rules: LastInLineBehavior
var _familiar: WorldFeature
var _stone: Sprite2D
var _row: Sprite2D
var _bed: Sprite2D
var _skin: Sprite2D
var _words := WorldWords.new()
## Where its feet are, also while it is a row of stones.
var _place: Vector2
var _pause := 0.0
var _up := 0.0
## It is there and awake, or asleep with everybody knowing what it is.
var _is_shown := false
var _busy := false


func setup() -> void:
	y_sort_enabled = true
	_familiar = world.get_node("Familiar")
	for creature in world._creatures:
		if creature.spawn.id == SPAWN:
			_wyrm = creature
	_place = _wyrm.spawn.position + Vector2(0, VisibleCreature.GROUND)
	_rules = LastInLineBehavior.new(_wyrm.spawn.home, String(SPAWN).hash(), END, _species().recruitment.seconds)
	_stone = WorldArt.stand(self, WorldArt.generated("drove_stone"), STONE + Vector2(0, 12))
	_stone.name = "Stone"
	_skin = WorldArt.stand(self, WorldArt.generated("drove_skin"), SKIN)
	_skin.name = "Skin"
	_bed = WorldArt.lay(self, WorldArt.generated("drove_bed"), Vector2.ZERO)
	_bed.name = "Bed"
	_bed.position = _place - Vector2(_bed.texture.get_width() / 2.0, _bed.texture.get_height() - 3) * ExplorationWorld.PIXEL
	_bed.z_index = WorldScenery.FLAT_Z
	_row = WorldArt.stand(self, WorldArt.generated("drovewyrm_asleep"), _place)
	_row.name = "Row"
	add_child(_words)
	_lie_down()


func blocks(position_value: Vector2) -> bool:
	return STONE_BASE.has_point(position_value)


func mark_over(player_position: Vector2) -> Vector2:
	if player_position.distance_to(STONE) <= REACH:
		return WorldArt.over(_stone)
	if _is_at_skin(player_position):
		return WorldArt.over_height(SKIN, SKIN_HEIGHT)
	if player_position.distance_to(_place) > REACH:
		return NOBODY
	if _is_friend():
		return WorldArt.over_height(_place, BED_HEIGHT)
	return _wyrm.mark_place() if _is_shown else WorldArt.over_height(_place, ROW_HEIGHT)


func interact(player_position: Vector2) -> bool:
	if player_position.distance_to(STONE) <= REACH:
		_read(SIGNS[0], "The stone", STONE_LINES)
	elif _is_at_skin(player_position):
		_read(SIGNS[2], "The skin", SKIN_LINES)
	elif player_position.distance_to(_place) > REACH:
		return false
	elif _is_friend():
		dialogue.say("The old path", [BED_LINES[0].replace("{name}", _species().species_name)])
	elif not session.world_state.get_fact(SEEN):
		dialogue.say("Four stones", ROW_LINES + PackedStringArray([ROW_AT_NIGHT if session.clock.is_night() else ROW_BY_DAY]))
	elif session.clock.is_night():
		dialogue.say(_species().species_name, [COLD])
	elif not _is_shown and _pause > PAUSE:
		dialogue.say(_species().species_name, [RESTS])
	else:
		_ask()
	return true


func _is_at_skin(place: Vector2) -> bool:
	return _skin.visible and place.distance_to(SKIN) <= REACH and place.y <= SKIN.y + SKIN_SOUTH


func _read(fact: StringName, title: String, lines: PackedStringArray) -> void:
	if not session.world_state.get_fact(fact):
		session.world_state.set_fact(fact, true)
		session.save()
	dialogue.say(title, lines)


## A battle is possible, but it is not the way to its trust.
func _ask() -> void:
	if await dialogue.choose(QUESTION, ANSWERS) != 1:
		return
	if not _is_shown:
		_get_up()
	_wyrm.start_encounter()


func _physics_process(delta: float) -> void:
	_skin.visible = has_cast_skin(session.clock)
	if _busy or _is_friend():
		return
	if _is_shown and _wyrm.is_away:
		_after_it_left()
	if not world.player.input_enabled:
		return
	_words.pass_time(delta)
	if _is_shown:
		_go_along(delta)
	else:
		_pause = maxf(0.0, _pause - delta)
		if _may_get_up():
			_get_up()


## After each shower the skin lies there until the day is over.
static func has_cast_skin(clock: WorldClock) -> bool:
	return clock.seconds >= clock.shower().y


## For whoever has not read all the signs there are four stones, and nothing more.
func _may_get_up() -> bool:
	var player := world.player.position
	if not session.world_state.get_fact(SEEN):
		# Nobody should miss this, so not behind their back.
		if world.player.ahead().dot(player.direction_to(_place)) < IN_FRONT:
			return false
		if session.clock.is_night() or not SIGNS.all(func(fact: StringName) -> bool: return session.world_state.get_fact(fact)):
			return false
	if _pause > 0.0:
		return false
	var distance := player.distance_to(_place)
	# At night one sees it sleep from anywhere.
	return distance <= SEES_TO and (distance >= SEES_FROM or session.clock.is_night())


func _get_up() -> void:
	_is_shown = true
	_up = 0.0
	_wyrm.behavior_rules = _rules
	_wyrm.come_back()
	_wyrm.self_modulate.a = 1.0
	_wyrm.position = _place - Vector2(0, VisibleCreature.GROUND)
	_row.hide()


func _lie_down() -> void:
	_is_shown = false
	# It comes back only when this feature says so.
	_wyrm.leave(INF)
	_wyrm.behavior_rules = null
	_row.position = _place
	_row.visible = not _is_friend()
	_bed.visible = _is_friend()


func _after_it_left() -> void:
	_familiar.call_back(self)
	# After a battle it is away for longer than after it has only lain down.
	var was_met := _wyrm.away_seconds > WildCreatures.HIDE_SECONDS
	_pause = _wyrm.away_seconds if was_met else PAUSE
	_lie_down()
	if not was_met:
		_say(CROWDED if _rules.was_crowded else LOST)


func _go_along(delta: float) -> void:
	_place = _wyrm.feet()
	_up += delta
	_rules.is_wet = session.clock.wetness() > 0.0
	if _rules.state == CreatureBehavior.State.SLEEP:
		return
	if not session.world_state.get_fact(SEEN):
		var line := int(_up / LINE_SECONDS)
		if line < RISING.size() and _rules.state == CreatureBehavior.State.WATCH:
			_say(RISING[line])
			return
		session.world_state.set_fact(SEEN, true)
		session.save()
	if _rules.is_wet and _rules.state == CreatureBehavior.State.APPROACH:
		session.journal.note_hour(SPAWN, "glides")
	var is_at_end := END.has_point(world.player.position)
	match _rules.state:
		CreatureBehavior.State.WATCH:
			_say(LOOKS)
		CreatureBehavior.State.APPROACH:
			_familiar.call_back(self)
			if is_at_end:
				_say(AT_END)
			else:
				_say(FALLS_BEHIND if world.player.position.distance_to(_place) > FAR_AHEAD else COMES)
		CreatureBehavior.State.SETTLED:
			if _rules.calm > 0.0:
				# Its head needs the room beside the player.
				_familiar.send_to(self, world.player.position + FAMILIAR_ASIDE, "idle_right")
				_say(IS_THERE)
			else:
				_familiar.call_back(self)
				_say(AT_END if is_at_end else WAITS)
		CreatureBehavior.State.WAIT:
			_welcome()


func _welcome() -> void:
	_busy = true
	var species := _species()
	# The dialogue would cover it, so this is seen before anything is said.
	world.set_player_input_enabled(false)
	_wyrm.creature_texture = species.battle_poses[&"spent"]
	_wyrm.queue_redraw()
	_say(BOWS)
	await get_tree().create_timer(BOW_SECONDS).timeout
	_words.be_quiet()
	await dialogue.say(species.species_name, [
		"You have walked ahead of it, and waited where the path ends. It seems that this was all that was missing.",
	])
	var given: String = await dialogue.ask("%s goes where you go, behind the last of you. What will you call it?" % species.species_name, species.species_name)
	var friend := CreatureInstance.new(species, _wyrm.level, given)
	session.journal.note_met(SPAWN, "followed")
	var in_party := session.add_friend(friend)
	session.world_state.set_fact(_wyrm.spawn.fact(), true)
	_wyrm.creature_texture = species.battle_texture
	_place = _wyrm.spawn.position + Vector2(0, VisibleCreature.GROUND)
	_lie_down()
	# This saves the EXP and the new friend together.
	await world.reward_friendship(friend)
	await dialogue.say(given, [
		"%s joins your party." % given if in_party
		else "Your party is full, so %s goes ahead to the sanctuary behind the clinic." % given
	])
	_familiar.call_back(self)
	_busy = false


func _is_friend() -> bool:
	return session.world_state.get_fact(_wyrm.spawn.fact())


func _species() -> CreatureDefinition:
	return ContentCatalog.creature(SPAWN)


func _say(text: String) -> void:
	# The moss may have something to say there, too.
	if world.get_node("Footprints")._words.visible:
		_words.be_quiet()
	else:
		_words.say(text, world.player.position)
