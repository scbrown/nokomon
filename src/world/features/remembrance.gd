extends WorldFeature
## Shows in the world how people are to the player for what they did: who greets first and by
## name, who comes over with something small, who asks for help, who looks away, and who goes
## to the other side of the street. Remembrance has the rules and the words. What they say
## goes through whoever runs them: town_water.gd, farm_folk.gd, milliner.gd and clinic.gd ask
## here first.
##
## Nobody is ever missed for it: whoever looks away answers when they are spoken to again,
## and whoever goes aside goes only once and then stands still.

const Clinic := preload("res://src/world/features/clinic.gd")
const Milliner := preload("res://src/world/features/milliner.gd")

## They see the player from so far, and it is over when the player is as far as that.
const SEES := 240.0
const FORGETS := 420.0
## Whoever comes over stops so near to the player.
const BESIDE := 54.0
const GOES_ASIDE := 108.0
const WAYS := 16
const WAY_STEP := 6.0
const CALL_SECONDS := 3.5

## Who is meeting the player now, and what they do.
var _meeting: Dictionary[StringName, Remembrance.Act] = {}
## By person and memory, on which day they have called, said it, and been silent.
var _called: Dictionary[String, int] = {}
var _said: Dictionary[String, int] = {}
var _was_silent: Dictionary[String, int] = {}
var _words := WorldWords.new()
var _farm: Folk
var _town: Folk


func setup() -> void:
	marks_in = Rect2()
	_words.stays_above = true
	add_child(_words)
	session.world_state.changed.connect(func(key: StringName) -> void: Remembrance.note_fact(session, key))


func _physics_process(delta: float) -> void:
	if not world.player.input_enabled:
		return
	_words.pass_time(delta)
	for id in Remembrance.MEMORIES:
		if _meeting.has(id):
			_go_on(id)
		elif _sees_player(id):
			_begin(id)


## The folk that this one belongs to. The doctor and the milliner never leave their places.
func _folk_of(id: StringName) -> Folk:
	if _farm == null:
		_farm = world.get_node("FarmFolk")._folk
		_town = world.get_node("TownWater")._folk
	return _farm if _farm.knows(id) else _town if _town.knows(id) else null


func _place_of(id: StringName) -> Vector2:
	match id:
		&"doctor":
			return ClinicInside.at(ClinicInside.DOCTOR)
		&"milliner":
			return Milliner.FEET
	return _folk_of(id).step_of(id).place


func _sees_player(id: StringName) -> bool:
	if _place_of(id).distance_to(world.player.position) > SEES or not _knows_player(id):
		return false
	var folk := _folk_of(id)
	if folk != null and (not folk.is_here(id) or folk.is_led(id) or folk.step_of(id).where != PeopleDay.Where.OUT):
		return false
	return not Remembrance.of(id, session).is_empty()


## The doctor and the milliner first have to hear who this is.
func _knows_player(id: StringName) -> bool:
	match id:
		&"doctor":
			return session.world_state.get_fact(Clinic.LETTER_CAME)
		&"milliner":
			return session.world_state.get_fact(Millinery.MET)
	return true


func _begin(id: StringName) -> void:
	# One after the other, so that each can be read.
	var has_called: bool = _called.get(_key(id), 0) == session.clock.day
	if not has_called and _words.is_saying():
		return
	var act := Remembrance.act_of(id, session)
	_meeting[id] = act
	if not has_called:
		_called[_key(id)] = session.clock.day
		_words.say(Remembrance.call_of(id, session), _place_of(id), CALL_SECONDS)
	match act:
		Remembrance.Act.AWAY:
			_folk_of(id).lead(id, aside(_place_of(id)))
		Remembrance.Act.SILENT:
			# With their back to the player.
			_look(id, 2 * _place_of(id) - world.player.position)
		_:
			_look(id, world.player.position)
	_go_on(id)


func _go_on(id: StringName) -> void:
	var folk := _folk_of(id)
	var player := world.player.position
	var home := _place_of(id) if folk == null else PeopleDay.step_of(id, session.clock).place
	var is_over := home.distance_to(player) > FORGETS or Remembrance.of(id, session).is_empty()
	if is_over or (folk != null and PeopleDay.step_of(id, session.clock).where != PeopleDay.Where.OUT):
		_meeting.erase(id)
		if folk != null:
			folk.let_go(id)
	elif _meeting[id] == Remembrance.Act.COMES and Remembrance.is_told(id, session):
		# They have said what they came for.
		_meeting[id] = Remembrance.Act.GREETS
		if folk != null:
			folk.let_go(id)
	elif _meeting[id] == Remembrance.Act.COMES and folk != null:
		var at := _place_of(id)
		var to := player + player.direction_to(at) * BESIDE
		if at.distance_to(player) > BESIDE + ExplorationWorld.PIXEL and home.distance_to(to) <= Folk.LED_AT_MOST and is_free(at, to):
			folk.lead(id, to)


## Whether somebody can go there straight on.
func is_free(from: Vector2, to: Vector2) -> bool:
	var steps := maxi(1, ceili(from.distance_to(to) / WAY_STEP))
	for index in range(1, steps + 1):
		if world.is_solid(from.lerp(to, float(index) / steps)):
			return false
	return true


## The other side of the street: as far from the player as one gets from here in a few steps.
func aside(from: Vector2) -> Vector2:
	var best := from
	for index in WAYS:
		var to := from + Vector2.RIGHT.rotated(TAU * index / WAYS) * GOES_ASIDE
		if to.distance_to(world.player.position) > best.distance_to(world.player.position) and is_free(from, to) and _is_open(to):
			best = to
	return best


## Not where a way leads out of the town or off the farms.
func _is_open(place: Vector2) -> bool:
	var area := FarmsLayout.AREA if ExplorationWorld.is_at_farms(place) else Rect2(Vector2.ZERO, ExplorationWorld.WORLD_SIZE)
	return area.grow(-Folk.OUT_OF_VIEW).has_point(place)


func _look(id: StringName, place: Vector2) -> void:
	match id:
		&"doctor":
			world.get_node("Clinic").inside.turn_doctor(place)
		&"milliner":
			world.get_node("Milliner").look_at_place(place)
		_:
			_folk_of(id).look_at_place(id, place)


# --- For whoever runs them ----------------------------------------------------


## The player has spoken to somebody who says nothing, and that is told. The next time on the
## same day they answer.
func keeps_silent(id: StringName) -> bool:
	if not _knows_player(id) or Remembrance.of(id, session).is_empty():
		return false
	var silence := Remembrance.silence_of(id, session)
	if silence.is_empty() or _was_silent.get(_key(id), 0) == session.clock.day:
		return false
	_was_silent[_key(id)] = session.clock.day
	_look(id, 2 * _place_of(id) - world.player.position)
	dialogue.say("", [silence])
	# They talk the next time, so the next press is for them at once.
	world.has_more_to_say()
	return true


## What this one says before everything else, once a day, with something small if there is
## something; and then what their group proposes, see Proposals. Ask only when it is said, for
## then it counts as heard.
func words_for(id: StringName) -> PackedStringArray:
	if not _knows_player(id):
		return []
	var words := _remembered(id)
	words.append_array(_proposed(id))
	return words


func _remembered(id: StringName) -> PackedStringArray:
	if Remembrance.of(id, session).is_empty():
		return []
	var words: PackedStringArray = []
	if _said.get(_key(id), 0) != session.clock.day:
		_said[_key(id)] = session.clock.day
		words = Remembrance.words_of(id, session)
	words.append_array(Remembrance.give(id, session))
	if not Remembrance.has_heard_any(session):
		session.journal.noted.emit("New in your Field Journal: who knows you.")
	# Before the words, so that closing the game in the middle loses nothing.
	Remembrance.note_told(id, session)
	session.save()
	return words


## A proposal is said until it is heard; what they had asked for, once a day.
func _proposed(id: StringName) -> PackedStringArray:
	var facts := session.world_state
	var is_after_due: bool = facts.get_fact(Proposals.after_said(id), 0) != session.clock.day
	if not Proposals.has_new(id, facts) and not is_after_due:
		return []
	var words := Proposals.words_of(id, facts, is_after_due)
	if words.is_empty():
		return words
	if is_after_due and words.size() > Proposals.words_of(id, facts, false).size():
		facts.set_fact(Proposals.after_said(id), session.clock.day)
	if not Proposals.has_heard_any(facts) and Proposals.has_new(id, facts):
		session.journal.noted.emit("New in your Field Journal: what the neighbors propose.")
	# Before the words, so that closing the game in the middle loses nothing.
	Proposals.note_said(id, facts)
	session.save()
	return words


## The farmhouse has a bed for whoever is welcome there.
func has_bed() -> bool:
	return Remembrance.of(&"farmer", session).get("act", Remembrance.Act.SILENT) == Remembrance.Act.OPENS


func _key(id: StringName) -> String:
	return "%s=%s" % [id, Remembrance.of(id, session).get("id", "")]
