extends WorldFeature
## Corin Vale waits where the path leaves the town. He wants the spring for his
## family, says why, and battles whoever has two creatures fit for it. He can
## always be walked around.

const BEATEN := &"rival_beaten"
const ENCOUNTER := &"corin_vale"
const SPEAKER := "Corin Vale"
const FIT_NEEDED := 2

const ON_THE_PATH := Vector2(1014, 501)
## Beside the path, once he has lost. Both places are outside the home of the
## Mossling, so that nobody gets him when they reach for it.
const ASIDE := Vector2(1014, 603)
const REACH := 72.0
## Half the ground he stands on.
const BODY := Vector2(27, 15)
const STEP_SECONDS := 0.6

## Who he is. The first thing that he says to anybody.
const NAME := "Corin Vale, surveyor's apprentice. The railway pays me to look for water. I would look for it without the pay."
## To somebody whose only friend is the one they came with.
const NOT_READY := "I would like a battle, but not against one alone. Come back when you have made some friends. Four or five would be wise."
## To somebody whose friends could not battle now.
const TIRED_OUT := "Yours can hardly stand. The doctor in town asks for nothing. Come back when they are well."
## What he wants, for whoever could win against him or battles him all the same.
const EXPLANATION: PackedStringArray = [
	"My family lives in Brassleaf. The well is dry, and my mother carries water up from the river, every day, twice.",
	"There is a spring in the Hollow and one old sluice. Before anyone decides where that water goes, I want to know whose hands it is in.",
]
const AGAIN: PackedStringArray = ["Everyone back on their feet? So are mine, and they come in the same order."]
const READY_NOW: PackedStringArray = ["Back already? Mine are ready when yours are."]
## When six come against him, somebody else wants to battle, too.
const FULL_PARTY: PackedStringArray = [
	"Six of you! Then Plumb comes along as well. She finds water where I only find maps.",
]
## What he would do. He turns nobody away for it.
const TIRED: PackedStringArray = [
	"Yours look tired from the walk. In your place I would see the doctor first. I am not going anywhere.",
]
const WOULD_WAIT := "May I be honest? In your place I would wait."
const ONE_BLOW := "One good blow from %s, and %s is down."
const MORE_FRIENDS := "With %s as strong as these it would be a fair match. But it is your choice."
const MORE_PRACTICE := "More friends alone will not do. Let them grow stronger in Fernwood first. But it is your choice."
const QUESTION := "Battle Corin and his %s creatures?"
const NUMBERS := {3: "three", 4: "four", 5: "five"}
const ANSWERS: PackedStringArray = ["Not yet", "Yes, we are ready"]
const LATER: PackedStringArray = ["Take your time. The spring has waited longer than I have."]
const WON: PackedStringArray = [
	"That settles it. Lantern, Clinker, Datum: well done, all of you.",
	"Then the water is in good hands. When you stand at the sluice, think of the people who carry it up the hill.",
	"I will not tell you that it is easy. I have seen the pool, too.",
]
const BEATEN_LINES: PackedStringArray = [
	"The guardian sat by that spring before there was a town. It has its reasons, as I have mine. Go carefully.",
]
const CALMED_LINES: PackedStringArray = [
	"It has gone quiet in there. So nothing stands between you and the sluice now.",
	"You know what I would ask you for.",
]

## Once the old path at the farms is decided he asks for one more battle, and the answer
## has brought him somebody new.
const BEATEN_AGAIN := &"rival_beaten_again"
const ENCOUNTERS_AGAIN: Dictionary[String, StringName] = {
	PathDecision.THROUGH: &"corin_through", PathDecision.AROUND: &"corin_around", PathDecision.LANE: &"corin_lane",
}
const NEW_FRIEND: Dictionary[String, String] = {
	PathDecision.THROUGH: "Furlong came down the old path behind the herd, and stayed with my measuring chain. Would you like to meet?",
	PathDecision.AROUND: "Nobody disturbs the bank any more, so somebody has moved in there. Fathom came along with me. Would you like to meet?",
	PathDecision.LANE: "Offset nested between the ropes of your lane, and now walks ahead of me wherever I measure. Would you like to meet?",
}
const QUESTION_AGAIN := "Battle Corin's three creatures once more?"
const WON_AGAIN: PackedStringArray = ["Well fought. I shall draw all of this on the map, with you in the middle."]

var _corin: AnimatedSprite2D
## Since the game was started he has said who he is, told his story, and asked for a battle.
var _is_known := false
var _explained := false
var _has_asked := false
## He has won against the player since the game was started.
var _has_won := false
## He has come back from his travels and said so, since the game was started.
var _has_asked_full := false
## While he talks, battles or walks, the key does nothing else here.
var _busy := false


func setup() -> void:
	y_sort_enabled = true
	_corin = WorldArt.person(self, "corin", ON_THE_PATH, &"idle_left")
	session.world_state.changed.connect(func(_key: StringName) -> void: _take_place())
	_take_place()


func answers_first() -> bool:
	return true


func mark_over(player_position: Vector2) -> Vector2:
	return WorldArt.over_person(_corin.position) if player_position.distance_to(_corin.position) <= REACH else NOBODY


## Whether Corin is in reach of this place and nearer than this. Then the key is for him,
## or for a creature that waits beside the player, and not for what lies beside him.
func is_nearer(place: Vector2, distance: float) -> bool:
	return place.distance_to(_corin.position) < minf(distance, REACH)


func interact(player_position: Vector2) -> bool:
	if mark_over(player_position) == NOBODY:
		return false
	if not _busy:
		_meet(player_position)
	return true


func blocks(position_value: Vector2) -> bool:
	# Another feature may ask while it is set up, before this one is.
	return _corin != null and Rect2(_corin.position - BODY, BODY * 2).has_point(position_value)


func _meet(player_position: Vector2) -> void:
	_busy = true
	WorldArt.play(_corin, "idle_" + _direction_to(player_position))
	if _is_done():
		var is_full := FullMatch.is_open(session.world_state)
		var again := _is_open_again()
		if again or not is_full:
			await dialogue.say(SPEAKER, _later_lines())
		# The one that was open first comes first, and only one of the two in a talk. Whoever
		# does not want it, or cannot win it, still gets to the full match.
		var has_battled := again and await _offer_again()
		if is_full and not has_battled:
			await _full_match()
	elif _fit_creatures() < FIT_NEEDED:
		await dialogue.say(SPEAKER, _name() + PackedStringArray([_unfit_words()]))
	else:
		await _challenge()
	_busy = false


func _challenge() -> void:
	var encounter := ContentCatalog.encounter(ENCOUNTER)
	var opponents := encounter.create_party(_fit_creatures())
	var readiness := Readiness.of(session.party, session.world_state, encounter)
	if _has_asked:
		await dialogue.say(SPEAKER, AGAIN if _has_won else READY_NOW)
	elif readiness == Readiness.WEAK:
		# Nobody has to hear all of it only to be told to wait.
		if not _is_known:
			await dialogue.say(SPEAKER, _name())
	else:
		await _explain()
	if opponents.size() > encounter.creatures.size():
		await dialogue.say(SPEAKER, FULL_PARTY)
	if readiness == Readiness.TIRED:
		await dialogue.say(SPEAKER, TIRED)
	elif readiness == Readiness.WEAK:
		await dialogue.say(SPEAKER, _honest_words(encounter, opponents))
	_has_asked = true
	# The first answer changes nothing, because the player may be hurrying through.
	if await dialogue.choose(QUESTION % NUMBERS[opponents.size()], ANSWERS) == 0:
		await dialogue.say(SPEAKER, LATER)
		return
	if not _explained:
		await _explain()
	if not await wins_against(encounter, opponents):
		_has_won = true
		return
	session.world_state.set_fact(BEATEN, true)
	session.save()
	await dialogue.say(SPEAKER, WON)
	WorldArt.play(_corin, &"walk_down")
	await create_tween().tween_property(_corin, "position", ASIDE, STEP_SECONDS).finished
	WorldArt.play(_corin, &"idle_left")


## His name, once.
func _name() -> PackedStringArray:
	var words: PackedStringArray = [] if _is_known else [NAME]
	_is_known = true
	return words


func _explain() -> void:
	_explained = true
	await dialogue.say(SPEAKER, _name() + EXPLANATION)


## The old path is decided, that battle is not won yet, and the player could battle now.
func _is_open_again() -> bool:
	var facts := session.world_state
	return PathDecision.made(facts) != PathDecision.UNDECIDED and not facts.get_fact(BEATEN_AGAIN) and _fit_creatures() >= FIT_NEEDED


## Only for whoever wants it. Nothing depends on it. Whether there was a battle.
func _offer_again() -> bool:
	var goes := PathDecision.made(session.world_state)
	await dialogue.say(SPEAKER, [NEW_FRIEND[goes]])
	if await dialogue.choose(QUESTION_AGAIN, ANSWERS) == 0:
		return false
	var encounter := ContentCatalog.encounter(ENCOUNTERS_AGAIN[goes])
	if await wins_against(encounter, encounter.create_party(_fit_creatures())):
		session.world_state.set_fact(BEATEN_AGAIN, true)
		session.save()
		await dialogue.say(SPEAKER, WON_AGAIN)
	return true


## After all three decisions, all of his against all of the player's, once in a day until it
## is won. See FullMatch.
func _full_match() -> void:
	var facts := session.world_state
	if FullMatch.is_won(facts):
		await dialogue.say(SPEAKER, FullMatch.WON_LINES)
		return
	if _fit_creatures() < FIT_NEEDED:
		await dialogue.say(SPEAKER, [_unfit_words()])
		return
	var day := session.clock.day
	if not FullMatch.asks_today(facts, day):
		await dialogue.say(SPEAKER, FullMatch.TODAY)
		return
	var encounter := FullMatch.encounter(facts, session.party)
	var words: PackedStringArray = [FullMatch.ASK % FullMatch.names(encounter)]
	if not _has_asked_full:
		words.insert(0, FullMatch.BACK)
	_has_asked_full = true
	await dialogue.say(SPEAKER, words)
	var question := FullMatch.question(encounter.creatures.size(), _fit_creatures())
	if await dialogue.choose(question, FullMatch.ANSWERS) == 0:
		FullMatch.note_asked(facts, day)
		session.save()
		await dialogue.say(SPEAKER, FullMatch.NOT_TODAY)
		return
	# Noted now, but a battle is saved only once it is over, and a rival's cannot be left: a
	# loss is saved together with the day, and whoever closes the game in the match is asked
	# again at once.
	FullMatch.note_asked(facts, day)
	if not await wins_against(encounter, encounter.create_party(_fit_creatures())):
		return
	facts.set_fact(FullMatch.WON, true)
	session.inventory.add_item(ContentCatalog.item(FullMatch.GIFT))
	session.save()
	await dialogue.say(SPEAKER, [FullMatch.valley_line(facts)])
	await dialogue.say("", [FullMatch.GIVES])
	await dialogue.say(SPEAKER, FullMatch.AFTER)


## How many friends it takes, or that they are not strong enough yet.
func _honest_words(encounter: EncounterDefinition, opponents: Array[CreatureInstance]) -> PackedStringArray:
	var words: PackedStringArray = [WOULD_WAIT]
	var blow := Readiness.one_blow(session.party, opponents)
	if not blow.is_empty():
		words[0] += " " + ONE_BLOW % [blow[0].called(), blow[1].called()]
	var number := Readiness.number_needed(session.party, session.world_state, encounter, StoryGuide.COMPANY)
	words.append(MORE_PRACTICE if number == 0 else MORE_FRIENDS % NUMBERS[number])
	return words


## Where the saved facts say he is. During a meeting he walks there by himself.
func _take_place() -> void:
	if _is_done() and not _busy:
		_corin.position = ASIDE


## Nothing is left to battle about: he has lost, or the water has been given away.
func _is_done() -> bool:
	return session.world_state.get_fact(BEATEN) or WaterDecision.made(session.world_state) != WaterDecision.UNDECIDED


func _later_lines() -> PackedStringArray:
	var goes := PathDecision.made(session.world_state)
	if goes != PathDecision.UNDECIDED:
		return PathDecision.rival_lines(goes)
	var goes_to := WaterDecision.made(session.world_state)
	if goes_to != WaterDecision.UNDECIDED:
		return WaterDecision.rival_lines(goes_to)
	return CALMED_LINES if session.world_state.get_fact(&"guardian_calmed") else BEATEN_LINES


## To somebody with fewer than FIT_NEEDED who could battle now.
func _unfit_words() -> String:
	return NOT_READY if session.party.size() < FIT_NEEDED else TIRED_OUT


func _fit_creatures() -> int:
	return session.party.filter(func(creature: CreatureInstance) -> bool: return not creature.is_fainted()).size()


func _direction_to(place: Vector2) -> String:
	var way := place - _corin.position
	if absf(way.x) > absf(way.y):
		return "right" if way.x > 0.0 else "left"
	return "down" if way.y > 0.0 else "up"
