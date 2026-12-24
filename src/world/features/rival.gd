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

const NOT_READY: PackedStringArray = [
	"Off to the Hollow? What lives in there does not step aside for one tired creature.",
	"Come back with two that are fit to battle. The woods are full of friends, and the doctor asks for nothing.",
]
const EXPLANATION: PackedStringArray = [
	"Corin Vale, surveyor's apprentice. The railway pays me to look for water. I would look for it without the pay.",
	"My family lives in Brassleaf. The well is dry, and my mother carries water up from the river, every day, twice.",
	"There is a spring in the Hollow and one old sluice. Before anyone decides where that water goes, I want to know whose hands it is in.",
]
const AGAIN: PackedStringArray = ["Everyone back on their feet? So are mine. The same three, in the same order."]
const READY_NOW: PackedStringArray = ["Back already? My three are ready when yours are."]
const QUESTION := "Battle Corin and his three creatures?"
const ANSWERS: PackedStringArray = ["Not yet", "Yes, we are ready"]
const LATER: PackedStringArray = ["Take your time. The spring has waited longer than I have."]
const WON: PackedStringArray = [
	"That settles it. Lantern, Clinker, Datum: well done, all three of you.",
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

var _corin: AnimatedSprite2D
## He has told his story since the game was started.
var _explained := false
## He has won against the player since the game was started.
var _has_won := false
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
	_corin.play("idle_" + _direction_to(player_position))
	if _is_done():
		await dialogue.say(SPEAKER, _later_lines())
	elif _fit_creatures() < FIT_NEEDED:
		await dialogue.say(SPEAKER, NOT_READY)
	else:
		await _challenge()
	_busy = false


func _challenge() -> void:
	var greeting := AGAIN if _has_won else READY_NOW
	await dialogue.say(SPEAKER, greeting if _explained else EXPLANATION)
	_explained = true
	# The first answer changes nothing, because the player may be hurrying through.
	if await dialogue.choose(QUESTION, ANSWERS) == 0:
		await dialogue.say(SPEAKER, LATER)
		return
	var encounter := ContentCatalog.encounter(ENCOUNTER)
	if await world.battle(encounter.create_party(), encounter.kind) != &"won":
		_has_won = true
		return
	session.world_state.set_fact(BEATEN, true)
	session.save()
	await dialogue.say(SPEAKER, WON)
	_corin.play(&"walk_down")
	await create_tween().tween_property(_corin, "position", ASIDE, STEP_SECONDS).finished
	_corin.play(&"idle_left")


## Where the saved facts say he is. During a meeting he walks there by himself.
func _take_place() -> void:
	if _is_done() and not _busy:
		_corin.position = ASIDE


## Nothing is left to battle about: he has lost, or the water has been given away.
func _is_done() -> bool:
	return session.world_state.get_fact(BEATEN) or WaterDecision.made(session.world_state) != WaterDecision.UNDECIDED


func _later_lines() -> PackedStringArray:
	var goes_to := WaterDecision.made(session.world_state)
	if goes_to != WaterDecision.UNDECIDED:
		return WaterDecision.rival_lines(goes_to)
	return CALMED_LINES if session.world_state.get_fact(&"guardian_calmed") else BEATEN_LINES


func _fit_creatures() -> int:
	return session.party.filter(func(creature: CreatureInstance) -> bool: return not creature.is_fainted()).size()


func _direction_to(place: Vector2) -> String:
	var way := place - _corin.position
	if absf(way.x) > absf(way.y):
		return "right" if way.x > 0.0 else "left"
	return "down" if way.y > 0.0 else "up"
