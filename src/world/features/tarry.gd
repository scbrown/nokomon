extends WorldFeature
## The Tarrier, a small dog that a railway guard told to stay when the last train was gone.
## By day it hunts rats in Brassleaf, and every evening it sits on his coat by the rails and
## looks down the line. What wins it over is no trick: to come back, on another evening, and
## then on another. On the third it goes along to the end of the town and sits down there.
## Whoever comes back for it has a companion. Whoever goes on has a friend in Brassleaf, who
## has stopped waiting and lives beside the porter. The rules are in TarryBehavior.
##
## Nobody is sent here. The porter speaks of the dog only to somebody who has kept it company.

## It has made up its mind to come along, it has its nose in something beside the player, and
## it lies down for the night.
signal barked
signal sniffed
signal lay_down

const Farms := preload("res://src/world/features/farms.gd")

const SPAWN := &"tarrier"
## World facts. On how many evenings the player kept it company, up to EVENINGS_NEEDED,
## and the day of the last one.
const EVENINGS := &"tarrier_evenings"
const LAST_DAY := &"tarrier_last_day"
const EVENINGS_NEEDED := 2
## How it became a friend who stays: 1 once it has gone back into the town by itself, 2 once
## it has greeted the player there.
const STAYS := &"tarrier_stays"
## What the porter has told: 1 where it comes from, 2 what he thinks of how it ended.
const TOLD := &"tarrier_told"
## The day of the last romp.
const ROMPED := &"tarrier_romped"

## In front of the engine's buffers, where the way to the farms goes past.
const RAILS := Vector2(84, 477)
const BOWL := Vector2(132, 501)
## Beside the place where the porter stands by day, once it lives there.
const HOME := Vector2(750, 540)
const HOME_BOWL := Vector2(792, 561)
const SIGNPOST: Vector2 = Farms.TOWN_SIGNPOST
## The barrels at the ochre house, the coat, and the engine's front wheels.
const ROUND: Array[Vector2] = [Vector2(117, 393), RAILS, Vector2(129, 531), RAILS]
const HOME_ROUND: Array[Vector2] = [HOME, Vector2(846, 600), HOME, Vector2(696, 474)]
## Between the way to the farms and the last house on the street, a good way before the porter.
const TOWN := Rect2(24, 60, 716, 1010)
const COAT_MIDDLE := Vector2(20, 11)

const REACH := 62.0
## So near is company, in the evening.
const COMPANY := 170.0
## On the third evening it has seen the player from so far.
const LOOKS_OUT := 420.0
const LOOK_SECONDS := 2.2
## The view does not look back at it any longer than this.
const SEEN_BEHIND := 300.0
## In Brassleaf it comes to the player from so far, once it lives there.
const GREETS := 330.0
const TURNED_TO := 0.5
## Its sigh is heard from so far.
const SIGH_REACH := 330.0
const COMPANION_REACH := 145.0
const WORDS_SECONDS := 4.0
const DOG_HEIGHT := 28
const COAT_HEIGHT := 10

const PUNCH := "Punch"
const DOG := "The dog"
const COAT: PackedStringArray = [
	"A railway guard's coat, spread on the ground with care. In the middle is a hollow, just as large as a small dog.",
	"The bowl beside it is not empty. Somebody sees to that.",
]
const COAT_LEFT: PackedStringArray = ["The coat has been brushed and folded. Somebody will send it down the line."]
const AT_WORK: PackedStringArray = [
	"It has its nose under a board and no time for you. The rats of Brassleaf do not catch themselves.",
	"The hair around its neck is worn thin. There was a collar once.",
]
const WAITING: PackedStringArray = [
	"It sits on a guard's coat and looks down the line to the west. The rails there are red with rust.",
	"It does not mind you. In the evening it minds nobody.",
]
const KNOWS_YOU: PackedStringArray = ["It smells at your hand, as one looks up a name in a book. Then it looks down the line again."]
const ASLEEP: PackedStringArray = ["It sleeps on the coat, with its nose to the west."]
const ASLEEP_AT_HOME: PackedStringArray = ["It sleeps on the coat, beside the porter's crate, and its paws are running. It is not waiting for anything."]
const GOES_ALONG: PackedStringArray = ["It looks up at you, and then ahead. Wherever you are going, it is ready."]

## In the evenings, by what has gone before: at first, after a while, and at the end.
const COMPANY_WORDS: Array[Array] = [
	["It looks down the line. It does not look at you.", "No train comes. It goes on looking.", "It has looked at you, once. People have stopped here before. Once."],
	["One ear turns round. It knows your step.", "It moves over a little. There is room on the coat.", "It leans on your leg, and looks down the line past your knee."],
]
const IN_THE_RAIN := "The rain runs off its nose. It looks down the line."
const NOT_THE_LINE := "It is not looking down the line this evening. It has been looking out for you."
const SITS_DOWN := "It has sat down by the last house. It was told to stay once, and it is good at that."
const LOOKS_AFTER := "It looks after you. You could go back for it, or go on. It will not think less of you."
const GOES_HOME := "It gets up, shakes itself and trots back into the town. It does not go to the rails."

const FETCHED: PackedStringArray = [
	"It hears you before it sees you, and stands up.",
	"It smells at your left boot, at your right boot, and at the left one again. Nobody has come back for it before, and it wants to be sure.",
	"Then it walks past you, over the edge of the town, and looks round to see where you are.",
]
const ASK_WITH_NAME := "The porter says that it was called %s. What will you call it?"
const ASK_WITHOUT := "It had a name once, and nobody has told you. What will you call it?"
const GREETING: PackedStringArray = [
	"It has seen you first, and comes running with everything behind its ears wagging.",
	"In its mouth is a brass button from a guard's coat. It puts it down on your boot, looks at you, and takes it back again.",
	"The coat lies beside the porter's crate now. The dog has carried it there by itself, one sleeve at a time.",
	"It is not coming with you, and it is not waiting for a train. It lives here. But it will always know your step.",
]
const LIVES_HERE := "The Tarrier stays in Brassleaf, and is your friend."
const QUESTION := "The dog leans on your leg. What now?"
const ANSWERS: PackedStringArray = ["Scratch it behind the ear", "Have a romp with it"]
const SCRATCHED: PackedStringArray = ["It shuts its eyes, and the ear that always hangs down goes up as well."]
const ROMPED_OUT: PackedStringArray = ["It lies on its back with its tongue out, and is sure that it has won. Tomorrow again."]

const PORTER_STORY: PackedStringArray = [
	"I have seen you, by the rails with the dog. A tarrier, we say here. It came with the guard of the last train. Punch, he called it, after the thing for the tickets.",
	"When the trains stopped he found work down the line, and a bed in a house that takes no dogs. So he spread his coat out and told it to stay. For a week, he said. That was four winters ago.",
	"He is not a bad man. He writes at Christmas and asks how it is, and I write back that it eats well. That is true.",
	"We all put something down for it. So it is everybody's dog. In the evening I sometimes think that this is another word for nobody's.",
]
const PORTER_ON_FETCHED: PackedStringArray = [
	"So somebody came back for it. I will write to him tonight. He will be glad, and I do not think that he will sleep.",
]
const PORTER_ON_STAYING: PackedStringArray = [
	"It came up the street with the coat in its teeth and lay down on my feet. I never asked it to. I have not moved much since.",
	"You did that, you know. We fed it for four winters, and you came back three times. I did not know that this was what it was hungry for.",
]

var _dog: VisibleCreature
var _rules: TarryBehavior
var _coat: Sprite2D
var _bowl: Sprite2D
var _words := WorldWords.new()
## Seconds of company on this evening.
var _company := 0.0
var _looked_for := 0.0
var _was_searching := false
## As if it had slept before: whoever finds it asleep does not hear it lie down.
var _was_asleep := true
## What was said last, so that each thing is said once.
var _said := ""
var _busy := false


func setup() -> void:
	y_sort_enabled = true
	for creature in world._creatures:
		if creature.spawn.id == SPAWN:
			_dog = creature
	# Touching it never starts an encounter.
	_dog.monitoring = false
	_rules = TarryBehavior.new(_dog.spawn.home, String(SPAWN).hash(), RAILS, ROUND, TOWN)
	_dog.behavior_rules = _rules
	_coat = WorldArt.lay(self, WorldArt.generated("tarry_coat"), Vector2.ZERO)
	_coat.name = "Coat"
	_coat.z_index = WorldScenery.FLAT_Z
	_bowl = WorldArt.stand(self, WorldArt.generated("tarry_bowl"), BOWL)
	_bowl.name = "Bowl"
	add_child(_words)
	session.rested.connect(_on_rested)
	_settle()
	_put_at_post()


# --- What there is to know ----------------------------------------------------


func is_friend_here() -> bool:
	return _count(STAYS) > 0


func _is_fetched() -> bool:
	return session.world_state.get_fact(_dog.spawn.fact())


func _evenings() -> int:
	return _count(EVENINGS)


func _count(key: StringName) -> int:
	return session.world_state.get_fact(key, 0)


func _is_evening() -> bool:
	return session.clock.part() == WorldClock.Part.EVENING


## It has had its company for this evening.
func _is_done_today() -> bool:
	return _count(LAST_DAY) == session.clock.day


## This is the evening on which it goes along.
func _looks_out() -> bool:
	return not is_friend_here() and _evenings() >= EVENINGS_NEEDED and _is_evening() and not _is_done_today()


func _is_indoors() -> bool:
	var place := world.player.position
	return not Rect2(Vector2.ZERO, ExplorationWorld.WORLD_SIZE).has_point(place) and not ExplorationWorld.is_at_farms(place)


## In the evening and in the rain the porter answers at the door of the cab.
func porter_place() -> Vector2:
	return PeopleDay.step_of(&"porter", session.clock).place


## What the porter could tell now that he has not told, or 0.
func _news() -> int:
	var told := _count(TOLD)
	if (_is_fetched() or _count(STAYS) > 1) and told < 2:
		return 2
	return 1 if _evenings() > 0 and told < 1 else 0


# --- The key ------------------------------------------------------------------


## For the porter, who has news only now and then, and has other things to say as well; and
## for the dog beside the signpost to the farms, for whoever is nearer to the dog.
func answers_first() -> bool:
	if _dog == null:
		return false
	var place := world.player.position
	if _news() > 0 and place.distance_to(porter_place()) <= REACH + ExplorationWorld.REACHES[-1]:
		return true
	return not _is_fetched() and not _rules.is_along and place.distance_to(_dog.feet()) < place.distance_to(SIGNPOST)


## While it is at the player's heels it is always near, like the familiar.
func answers_last() -> bool:
	return _rules != null and _rules.is_along and not answers_first()


func _has_news_for(place: Vector2) -> bool:
	return _news() > 0 and place.distance_to(porter_place()) <= REACH


func mark_over(player_position: Vector2) -> Vector2:
	match _thing_at(player_position):
		&"porter":
			return WorldArt.over_person(porter_place())
		&"dog", &"companion":
			return _dog.mark_place()
		&"coat":
			return WorldArt.over_height(_rules.post, COAT_HEIGHT)
	return NOBODY


func interact(player_position: Vector2) -> bool:
	match _thing_at(player_position):
		&"porter":
			_hear_porter()
		&"companion":
			if is_friend_here():
				_ask()
			else:
				dialogue.say(DOG, GOES_ALONG)
		&"dog":
			var lines := _about_dog()
			if lines == KNOWS_YOU:
				sniffed.emit()
			dialogue.say(DOG, lines)
		&"coat":
			dialogue.say("The coat", COAT_LEFT if _is_fetched() else COAT)
		_:
			return false
	return true


func _thing_at(place: Vector2) -> StringName:
	if _busy:
		return &""
	if _has_news_for(place):
		return &"porter"
	if _rules.is_along:
		var way := _dog.feet() - place
		var is_turned_to := way.length() <= COMPANION_REACH and way.normalized().dot(world.player.ahead()) > TURNED_TO
		return &"companion" if is_turned_to else &""
	if not _is_fetched() and _is_nearest(place, _dog.feet()):
		return &"dog"
	return &"coat" if _is_nearest(place, _rules.post) else &""


## Within reach, and nobody who could talk is nearer.
func _is_nearest(place: Vector2, thing: Vector2) -> bool:
	var away := place.distance_to(thing)
	return away <= REACH and not world.get_node("TownWater").has_somebody_nearer(place, away)


func _about_dog() -> PackedStringArray:
	if _rules.state == CreatureBehavior.State.SLEEP:
		return ASLEEP_AT_HOME if is_friend_here() else ASLEEP
	if _is_evening():
		return KNOWS_YOU if _evenings() > 0 else WAITING
	return AT_WORK


func _hear_porter() -> void:
	var lines: PackedStringArray = world.get_node("TownWater").greeting(&"porter")
	if _count(TOLD) < 1:
		lines.append_array(PORTER_STORY)
	if _news() == 2:
		lines.append_array(PORTER_ON_FETCHED if _is_fetched() else PORTER_ON_STAYING)
	session.world_state.set_fact(TOLD, _news())
	session.save()
	dialogue.say("Porter", lines)


func _ask() -> void:
	if await dialogue.choose(QUESTION, ANSWERS) == 0:
		dialogue.say(DOG, SCRATCHED)
	elif _count(ROMPED) == session.clock.day:
		dialogue.say(DOG, ROMPED_OUT)
	else:
		session.world_state.set_fact(ROMPED, session.clock.day)
		# As strong as whoever leads, so that both enjoy it.
		var level := session.next_fighter().level
		world.battle([CreatureInstance.new(_species(), level, PUNCH if _count(TOLD) > 0 else "")] as Array[CreatureInstance], BattleState.Kind.WILD)


# --- What it does -------------------------------------------------------------


func _physics_process(delta: float) -> void:
	if _is_fetched() or _busy:
		return
	_rules.is_player_inside = _is_indoors()
	_rules.is_waiting = _is_evening()
	_rules.notices = COMPANY if is_friend_here() or _evenings() > 0 else 0.0
	_show_pose()
	if not world.player.input_enabled:
		return
	_let_hear()
	_words.pass_time(delta)
	if is_friend_here():
		_live_here()
	elif _rules.is_along:
		_go_along()
	elif _is_evening() and _rules.is_at_post(_dog.feet()):
		_keep_company(delta)
	else:
		_company = 0.0
		_looked_for = 0.0


func _let_hear() -> void:
	var is_asleep := _rules.state == CreatureBehavior.State.SLEEP
	if is_asleep and not _was_asleep and _rules.distance <= SIGH_REACH:
		lay_down.emit()
	_was_asleep = is_asleep
	if _rules.is_searching and not _was_searching and _rules.distance <= COMPANY:
		sniffed.emit()
	_was_searching = _rules.is_searching


func _come_along() -> void:
	_rules.is_along = true
	barked.emit()


func _keep_company(delta: float) -> void:
	var distance := world.player.position.distance_to(_dog.feet())
	if _looks_out():
		if distance <= LOOKS_OUT:
			_show_dog()
			_say(NOT_THE_LINE)
			_looked_for += delta
			if _looked_for >= LOOK_SECONDS:
				_come_along()
		return
	if distance > COMPANY:
		return
	if not session.journal.has_seen_hour(SPAWN, "waits"):
		session.journal.note_hour(SPAWN, "waits")
	if _is_done_today() or _evenings() >= EVENINGS_NEEDED:
		return
	_company += delta
	var needed := _species().recruitment.seconds
	var words := COMPANY_WORDS[_evenings()]
	if _company >= needed:
		_say(words[2])
		session.world_state.set_fact(LAST_DAY, session.clock.day)
		session.world_state.set_fact(EVENINGS, _evenings() + 1)
		session.save()
	elif _company >= needed / 2:
		_say(words[1])
	else:
		_say(IN_THE_RAIN if _evenings() == 0 and session.clock.is_raining() else words[0])


func _go_along() -> void:
	if session.clock.is_night() and _rules.distance >= TarryBehavior.VANISHED:
		# They are at the farms, and it is late. There will be another evening.
		_give_up()
	elif _rules.state == CreatureBehavior.State.WAIT:
		_welcome()
	elif _rules.has_gone_on():
		_say(GOES_HOME)
		session.world_state.set_fact(LAST_DAY, session.clock.day)
		session.world_state.set_fact(STAYS, 1)
		_rules.is_along = false
		_settle()
		session.save()
	elif _rules.is_left_behind():
		_say(LOOKS_AFTER)
		if _rules.distance <= SEEN_BEHIND:
			_show_dog()
	elif _rules.has_sat_down:
		_say(SITS_DOWN)


## The words are about it, so it is in sight on a phone as well.
func _show_dog() -> void:
	world._camera.show_too(Rect2(_dog.feet(), Vector2.ZERO).grow_individual(48, 66, 48, 6))


## With the player through the town, as far as it goes, and home again.
func _live_here() -> void:
	if session.clock.is_night():
		_rules.is_along = false
		return
	var distance := _dog.feet().distance_to(world.player.position)
	if _rules.is_along:
		if _rules.is_left_behind():
			_rules.is_along = false
		elif _count(STAYS) == 1 and distance <= TarryBehavior.START_GAP:
			_greet()
	elif distance <= GREETS and TOWN.has_point(world.player.position):
		_come_along()


func _on_rested() -> void:
	_company = 0.0
	if not _is_fetched():
		_give_up()


## Back to where it belongs. Nothing is lost by it.
func _give_up() -> void:
	_rules.is_along = false
	_looked_for = 0.0
	_said = ""
	if not WorldArt.is_near_view(self, _dog.feet(), 100.0):
		_put_at_post()


func _put_at_post() -> void:
	_dog.position = _rules.post - Vector2(0, VisibleCreature.GROUND)
	_dog._feet = _rules.post


## The coat and the bowl lie where it lives.
func _settle() -> void:
	var is_home := is_friend_here()
	_rules.post = HOME if is_home else RAILS
	_rules.stops = HOME_ROUND if is_home else ROUND
	_coat.texture = WorldArt.generated("tarry_folded" if _is_fetched() else "tarry_coat")
	var middle := (_coat.texture.get_size() / 2).floor() if _is_fetched() else COAT_MIDDLE
	_coat.position = _rules.post - middle * ExplorationWorld.PIXEL
	_bowl.position = HOME_BOWL if is_home else BOWL
	_bowl.visible = not _is_fetched()


## It sits wherever it waits for something.
func _show_pose() -> void:
	var state := _rules.state
	if state == CreatureBehavior.State.SLEEP or _dog._awake_texture != null:
		# Down the line, or toward the porter.
		_dog._pose(is_friend_here(), Vector2i.ZERO, 0)
		return
	var is_at_post := _rules.is_waiting and not _rules.is_along and _rules.is_at_post(_dog.feet())
	var sits := is_at_post or _rules.has_sat_down or state == CreatureBehavior.State.SHELTER
	var picture := WorldArt.generated("tarrier_sits") if sits else _species().battle_texture
	if _dog.creature_texture != picture:
		_dog.creature_texture = picture
		_dog.queue_redraw()
	if is_at_post and state == CreatureBehavior.State.WANDER:
		# Down the line, or up the street where the player comes from.
		_dog._pose(_looks_out() or is_friend_here(), Vector2i.ZERO, 0)


# --- How it ends --------------------------------------------------------------


func _welcome() -> void:
	_busy = true
	_words.be_quiet()
	barked.emit()
	var species := _species()
	await dialogue.say(DOG, FETCHED)
	var is_told := _count(TOLD) > 0
	var given: String = await dialogue.ask(
		ASK_WITH_NAME % PUNCH if is_told else ASK_WITHOUT, PUNCH if is_told else species.species_name
	)
	var friend := CreatureInstance.new(species, _dog.level, given)
	session.journal.note_met(SPAWN, "came_back")
	var in_party := session.add_friend(friend)
	session.world_state.set_fact(LAST_DAY, session.clock.day)
	session.world_state.set_fact(_dog.spawn.fact(), true)
	_rules.is_along = false
	_dog.leave(0.0)
	_settle()
	# This saves the EXP and the new friend together.
	await world.reward_friendship(friend)
	await dialogue.say(given, [
		"%s joins your party." % given if in_party
		else "Your party is full, so %s goes ahead to the sanctuary behind the clinic." % given
	])
	_busy = false


## A friendship like any other, and it brings as much.
func _greet() -> void:
	_busy = true
	_words.be_quiet()
	session.world_state.set_fact(STAYS, 2)
	session.journal.note_friend_who_stays(SPAWN, "came_back")
	await dialogue.say(DOG, GREETING)
	await world.reward_friendship(CreatureInstance.new(_species(), _dog.level))
	await dialogue.say("", [LIVES_HERE])
	_busy = false


func _species() -> CreatureDefinition:
	return ContentCatalog.creature(SPAWN)


## Each line stands there for a while and is said once, until there is another.
func _say(text: String) -> void:
	if text != _said:
		_said = text
		_words.say(text, world.player.position, WORDS_SECONDS)
