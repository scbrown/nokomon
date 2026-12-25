extends WorldFeature
## Antlermoth stands before the spring in the Hollow. It has seen people take the
## water once. It cannot be befriended; once it is calm it steps aside and stays.

const CALMED := &"guardian_calmed"
const ENCOUNTER := &"hollow_guardian"
const SPECIES := &"antlermoth"
const SPEAKER := "Antlermoth"

const ON_WATCH := Vector2(2451, 513)
## North of the way to the sluice.
const ASIDE := Vector2(2436, 351)
const REACH := 126.0
## Half the ground it stands on.
const BODY := Vector2(66, 24)
const STEP_SECONDS := 1.5
const BREATH_SECONDS := 1.0

const PICTURE := "antlermoth_guardian_%s"
const BREATHS: Array[String] = ["idle_0", "idle_1"]

const MEETING: PackedStringArray = [
	"Four eyes open, one after the other. It was not asleep.",
	"Behind it, roots have closed a channel that people once cut. The channel is dry.",
	"It has seen the water leave this place once before.",
]
## How it behaves from half its health down, told before it matters.
const JOURNAL := "Field journal"
const WARNING: PackedStringArray = [
	"Antlermoth. Once it is hurt, it lowers its antlers and holds quite still.",
	"Do not strike it then. It takes the blow and gives it back three times as hard. Use the moment to recover.",
]
## The familiar has a feeling for it. It holds nobody back.
const STRONGER_FIRST := "%s leans against your leg and looks back to the light of Fernwood. It would like stronger friends beside you first."
const MORE_FIRST := "%s leans against your leg and looks for more friends behind you. With %s like these it would feel safe."
const TIRED := "%s looks from one tired friend to the next, and then back toward the clinic."
const NUMBERS := {3: "three", 4: "four", 5: "five"}
const QUESTION := "It will not let you pass. What do you do?"
const ANSWERS: PackedStringArray = ["Step back", "Stand before it"]
const CALMING: PackedStringArray = [
	"It lifts its antlers and looks at you for a long time. You are still here, and you have cut nothing.",
	"The four eyes sink half shut. It steps aside. Behind it the roots let go of each other, and you hear water.",
]
const AT_PEACE := {
	WaterDecision.UNDECIDED: ["It watches you and the sluice, and lets you pass."],
	WaterDecision.TOWN: ["It listens to the water running away toward the town. It does not stop it. It does not look at you, either."],
	WaterDecision.POOL: ["It listens to the water running down to the pool. One after the other, its eyes fall shut."],
}

## Until the familiar has learned from it, see listening.gd.
const TAKES_TURNS := "Then it lowers its crown, lifts it again, and looks at your boots, as if you were next. Whoever stands still beside it may find out."

var _antlermoth: Sprite2D
var _breath := 0.0
## While it is faced, battled or walking, the key does nothing else here.
var _busy := false


func setup() -> void:
	y_sort_enabled = true
	_antlermoth = WorldArt.stand(self, WorldArt.generated(PICTURE % BREATHS[0]), ON_WATCH)
	session.world_state.changed.connect(func(_key: StringName) -> void: _take_place())
	_take_place()


func mark_over(player_position: Vector2) -> Vector2:
	if not _antlermoth.visible or player_position.distance_to(_antlermoth.position) > REACH:
		return NOBODY
	# The roots behind it have their own answer.
	if not _is_calm() and player_position.x > _antlermoth.position.x + BODY.x:
		return NOBODY
	return WorldArt.over(_antlermoth)


## It is tall, and stands where it is drawn.
func answers_from(_player_position: Vector2, _place: Vector2, _mark: Vector2) -> Vector2:
	return _antlermoth.position


func interact(player_position: Vector2) -> bool:
	if mark_over(player_position) == NOBODY:
		return false
	if not _busy:
		_meet()
	return true


func blocks(position_value: Vector2) -> bool:
	# Another feature may ask while it is set up, before this one is.
	return _antlermoth != null and _antlermoth.visible and Rect2(_antlermoth.position - BODY, BODY * 2).has_point(position_value)


func _process(delta: float) -> void:
	if _busy or _is_calm() or not _antlermoth.visible:
		return
	_breath = fmod(_breath + delta, BREATH_SECONDS * BREATHS.size())
	if WorldArt.is_near_view(self, _antlermoth.position, 200.0):
		_show(BREATHS[int(_breath / BREATH_SECONDS)])


func _meet() -> void:
	_busy = true
	if _is_calm():
		var lines := PackedStringArray(AT_PEACE[WaterDecision.made(session.world_state)])
		if not session.familiar.listens():
			lines.append(TAKES_TURNS)
		await dialogue.say(SPEAKER, lines)
	else:
		await _face()
	_busy = false


## What the familiar would like first.
func _feeling(readiness: StringName, encounter: EncounterDefinition) -> String:
	var familiar := session.familiar.called()
	if readiness == Readiness.TIRED:
		return TIRED % familiar
	var number := Readiness.number_needed(session.party, session.world_state, encounter, StoryGuide.COMPANY)
	return STRONGER_FIRST % familiar if number == 0 else MORE_FIRST % [familiar, NUMBERS[number]]


func _face() -> void:
	Sound.play_stream(ContentCatalog.creature(&"antlermoth").voice)
	session.journal.note_seen(SPECIES, "hollow")
	session.journal.note_met(SPECIES, "guardian")
	await dialogue.say(SPEAKER, MEETING)
	await dialogue.say(JOURNAL, WARNING)
	session.journal.note_watched(SPECIES)
	var encounter := ContentCatalog.encounter(ENCOUNTER)
	var readiness := Readiness.of(session.party, session.world_state, encounter)
	if readiness != Readiness.READY:
		await dialogue.say(session.familiar.called(), [_feeling(readiness, encounter)])
	_show("roused")
	# The first answer changes nothing, because the player may be hurrying through.
	if await dialogue.choose(QUESTION, ANSWERS) == 0:
		return
	if not await wins_against(encounter, encounter.create_party()):
		return
	session.world_state.set_fact(CALMED, true)
	session.save()
	_show("calmed")
	await dialogue.say(SPEAKER, CALMING)
	await create_tween().tween_property(_antlermoth, "position", ASIDE, STEP_SECONDS).finished


## Where the saved facts say it is. During a meeting it walks there by itself. The lanterns
## at the caps drive it out of the Hollow for good, see HollowDecision.
func _take_place() -> void:
	_antlermoth.visible = HollowDecision.is_guardian_there(session.world_state)
	if _is_calm() and not _busy:
		_antlermoth.position = ASIDE
		_show("calmed")


func _is_calm() -> bool:
	return session.world_state.get_fact(CALMED)


func _show(pose: String) -> void:
	_antlermoth.texture = WorldArt.generated(PICTURE % pose)
