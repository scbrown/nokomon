extends WorldFeature
## The tinder caps in the Hollow, and the gatherer of Brassleaf who lives from them: where the
## player hears and sees both sides, decides, and later finds what came of it. HollowDecision
## holds the rules; the doctor speaks of it in clinic.gd, the townspeople in town_water.gd, and
## guardian.gd lets Antlermoth go when the lanterns come.

const Guardian := preload("res://src/world/features/guardian.gd")

## The rings of caps on the way to the spring, south of where Antlermoth rests, by their upper
## left corner.
const PATCH := Vector2(2490, 405)
const PATCH_SIZE := Vector2(96, 36)
const REACH := 84.0
const PATCH_PICTURE := "hollow_caps_%s"
const LANTERNS: Array[Vector2] = [Vector2(2475, 447), Vector2(2601, 432), Vector2(2547, 402)]
## Flat on the ground at the right of the caps, where a root comes up.
const SIGN := Vector2(2589, 450)
## The gatherer and the basket stand in Brassleaf, west of the clinic door.
const GATHERER := Vector2(546, 834)
const BASKET := Vector2(507, 846)
const PERSON_REACH := 66.0

const PATCH_NAME := "The caps"
const PATCH_LINES: PackedStringArray = [
	"Pale caps grow between the roots, in rings, each no larger than a thimble.",
	"Some of them have been cut with a small knife, and not long ago.",
]
## What is still missing before anybody can decide.
const NEEDS_GATHERER := "Whoever cut them carried them away toward Brassleaf. The cuts are a week old."
const NEEDS_DOCTOR := "On a root there is a scrap of bandage, and a dark spot. Somebody in Brassleaf will have seen to it."
const NEEDS_LISTENING := "Antlermoth watches you from beside its roots. {name} looks at it, then at you. It does not know yet what it wants."
## Antlermoth shows what it guards, and the familiar understands it.
const CROWN: PackedStringArray = [
	"{name} lays back its ears. Antlermoth comes over the roots and lowers its crown above the caps.",
	"In its light the caps are not empty. Under each one a young moth sleeps, grey and no larger than a thumb, rolled into the gills.",
	"Antlermoth lifts its crown again and looks at your hands. Then it goes back to its roots.",
]
const EXPLANATION: PackedStringArray = [
	"Caps for the lamps of a town and the nests of a clinic, and a cradle under each of them.",
	"To drive it away with light: lanterns on the roots, burning day and night. It will not stay where it is never dark. The caps are safe to pick, and the young under them will not wake.",
	"To leave the Hollow to it: nobody picks here again. The gatherer has nothing to gather, and the doctor's lamp burns tallow.",
	"To gather only while it sleeps: {name} knows when its crown is down. A sign on the root, and half a basket. Somebody must come back to make the sign every few days, or the gatherer goes in alone.",
	"Whatever is done here, a moth does not forget it. This is for good.",
]
## After what the light costs, while Antlermoth's question is open.
const UNANSWERED := "It has asked you something. It will not be here to hear the answer."
const QUESTION := "What becomes of the caps in the Hollow?"
const OPTIONS := {
	HollowDecision.LIGHT: "Drive it away with light",
	HollowDecision.LEFT: "Leave the Hollow to it",
	HollowDecision.SLEEP: "Gather only while it sleeps",
}
const LEAVE := "Leave it for now"
const CONFIRM := {
	HollowDecision.LIGHT: ["Hang the lanterns? Antlermoth will leave the Hollow.", "Yes, hang them"],
	HollowDecision.LEFT: ["Leave the caps to it? The gatherer will have to go.", "Yes, leave them"],
	HollowDecision.SLEEP: ["Gather by its sleep? You will have to come back and keep the sign.", "Yes, by its sleep"],
}
const WORK := {
	HollowDecision.LIGHT: "It takes three nights to carry the lanterns in. On the fourth Antlermoth stands in their light for a long time. Then it goes into the dark past the spring, and does not come back.",
	HollowDecision.LEFT: "You carry the gatherer's knife back to Brassleaf. The gatherer turns it over twice, and puts it away.",
	HollowDecision.SLEEP: "{name} sits with you by the roots until the crown goes down. You scratch the sign into the root, and the gatherer fills half a basket, quickly and without a word.",
}
## How many evenings that takes, as it says.
const DAYS := {HollowDecision.LIGHT: 4, HollowDecision.LEFT: 1, HollowDecision.SLEEP: 1}
const DECIDED := {
	HollowDecision.LIGHT: "Lanterns hang on the roots. The caps are cut down to the stems, and nothing sleeps under them.",
	HollowDecision.LEFT: "The caps have grown over the old cuts. Under every one of them something small is asleep.",
	HollowDecision.SLEEP: "Half of each ring is cut, and half is left. The sign on the root is fresh.",
}
## The sign has faded, and is made again whenever the player comes.
const SIGN_FADED := "The sign on the root has faded. Somebody has cut caps here by day, in a hurry, and dropped the knife."
const SIGN_AGAIN := "{name} waits with you until the crown goes down. You scratch the sign again."
const SPEAKER := "The gatherer"
## Before anything is decided, and once more when the sign was not kept.
const GATHERER_NEED: PackedStringArray = [
	"Tinder caps. Pale ones, from under the roots in the Hollow. Dried, they burn all night and give no smoke.",
	"Every lamp in Brassleaf has had them, and the doctor's lamp over the nests. I have picked them since I could walk.",
	"Since the spring is open, that great moth stands over them. Last week it threw me into the ferns.",
	"The arm will mend. The basket will not fill itself.",
]
const GATHERER_AFTER := {
	HollowDecision.LIGHT: [
		"A full basket every day, and nobody throws me anywhere. The lamps have caps again, and the doctor too.",
		"It is very quiet in there now. The lanterns smell of oil. I did not know that wood could be so quiet.",
	],
	HollowDecision.SLEEP: [
		"Half a basket, in the hour that your sign says. Half is enough, as long as nobody gets greedy.",
		"Sometimes I see it asleep. It is beautiful, when it is not throwing you into ferns.",
	],
}
const GATHERER_LAPSED: PackedStringArray = [
	"There was no sign this morning, so I went in the old way. You can see how that went.",
	"Go and make it again, please. Without it the moth does not know me from anybody.",
]
const BASKET_NAME := "The basket"
const BASKET_LINES := {
	HollowDecision.FULL: ["A basket of dried caps by the clinic door, for the lamps of the town. Nobody counts them."],
	HollowDecision.HALF: ["Half a basket of caps. A slip of paper says: \"Clinic first.\""],
	HollowDecision.EMPTY: ["An empty basket, with a small knife in it."],
}
const BASKET_GONE: PackedStringArray = ["An empty basket. On a slip of paper: \"Gone to the farms for the harvest. The basket is for whoever needs it.\""]
const DOCTOR_NEED: PackedStringArray = [
	"The gatherer's arm was a clean break. I set it. That was the second one this year.",
	"I need those caps. They burn over the nests without smoke, and the small ones breathe easier for it. But I would rather nobody went in there alone again.",
]
const DOCTOR_AFTER := {
	HollowDecision.LIGHT: "Caps every week, and plenty for the nests. The gatherer brought me a young moth, too, from under a cap. It had never woken.",
	HollowDecision.LEFT: "Tallow over the nests now. It smokes, so I open the shutters, and the small ones cough a little less. The gatherer has gone to the farms.",
	HollowDecision.SLEEP: "Half a basket of caps. I keep them for the worst nights, and burn tallow on the others.",
}
const DOCTOR_LAPSED := "The gatherer was here again, with a sprain this time. Whoever made that sign should go and make it again."

var _patch: Sprite2D
var _sign: Sprite2D
var _lanterns: Array[Sprite2D] = []
var _gatherer: AnimatedSprite2D
var _basket: Sprite2D
var _shade: ColorRect
var _is_busy := false


func setup() -> void:
	y_sort_enabled = true
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_shade = ColorRect.new()
	_shade.color = Color(ExplorationWorld.HOLLOW_GROUND, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_shade)
	_patch = WorldArt.lay(self, WorldArt.generated(PATCH_PICTURE % "full"), PATCH)
	_patch.name = "Patch"
	_sign = WorldArt.lay(self, WorldArt.generated("hollow_sign"), SIGN)
	_sign.name = "Sign"
	for place in LANTERNS:
		var lantern := WorldArt.stand(self, WorldArt.generated("hollow_lantern"), place)
		lantern.name = "Lantern"
		_lanterns.append(lantern)
	_basket = WorldArt.stand(self, WorldArt.generated("cap_basket_empty"), BASKET)
	_basket.name = "Basket"
	_gatherer = WorldArt.person(self, "gatherer", GATHERER, &"hurt_down")
	_gatherer.name = "Gatherer"
	session.world_state.changed.connect(func(_key: StringName) -> void: _show())
	session.clock.turned.connect(_show)
	_show()


## Everything here as the saved facts and the day say.
func _show() -> void:
	var facts := session.world_state
	var goes := HollowDecision.made(facts)
	var day := session.clock.day
	var has_begun := HollowDecision.has_begun(facts)
	var patch: String = {
		HollowDecision.LIGHT: "cut", HollowDecision.LEFT: "kept", HollowDecision.SLEEP: "half",
	}.get(goes, "full")
	_patch.texture = WorldArt.generated(PATCH_PICTURE % patch)
	_sign.visible = goes == HollowDecision.SLEEP and HollowDecision.is_sign_kept(facts, day)
	for lantern in _lanterns:
		lantern.visible = goes == HollowDecision.LIGHT
	var state := HollowDecision.gatherer(facts, day)
	_gatherer.visible = has_begun and state != HollowDecision.GONE
	WorldArt.play(_gatherer, &"hurt_down" if state == HollowDecision.HURT else &"idle_down")
	_basket.visible = has_begun
	_basket.texture = WorldArt.generated("cap_basket_" + HollowDecision.basket(facts, day))


func mark_over(player_position: Vector2) -> Vector2:
	if _is_busy:
		return NOBODY
	if _gatherer.visible and player_position.distance_to(GATHERER) <= PERSON_REACH:
		return WorldArt.over_height(GATHERER, 30)
	if _basket.visible and player_position.distance_to(BASKET) <= PERSON_REACH:
		return WorldArt.over(_basket)
	if HollowDecision.has_begun(session.world_state) and _is_at_patch(player_position):
		return WorldArt.over_height(_patch_middle(), 12)
	return NOBODY


## In the order of mark_over(): the gatherer, the basket or the middle of the patch.
func answers_from(player_position: Vector2, place: Vector2, mark: Vector2) -> Vector2:
	if _gatherer.visible and place.distance_to(GATHERER) <= PERSON_REACH:
		return GATHERER
	if _basket.visible and place.distance_to(BASKET) <= PERSON_REACH:
		return BASKET
	if HollowDecision.has_begun(session.world_state) and _is_at_patch(place):
		return _patch_middle()
	return super(player_position, place, mark)


func is_busy() -> bool:
	return _is_busy


func interact(player_position: Vector2) -> bool:
	if _is_busy:
		return true
	if mark_over(player_position) == NOBODY:
		return false
	if _gatherer.visible and player_position.distance_to(GATHERER) <= PERSON_REACH:
		_talk_to_gatherer()
	elif _basket.visible and player_position.distance_to(BASKET) <= PERSON_REACH:
		_look_into_basket()
	else:
		_at_patch()
	return true


func blocks(position_value: Vector2) -> bool:
	if _gatherer != null and _gatherer.visible and Rect2(GATHERER - Vector2(18, 12), Vector2(36, 15)).has_point(position_value):
		return true
	return _basket != null and _basket.visible and Rect2(BASKET - Vector2(21, 12), Vector2(42, 12)).has_point(position_value)


func _is_at_patch(place: Vector2) -> bool:
	return place.distance_to(_patch_middle()) <= REACH


func _patch_middle() -> Vector2:
	return PATCH + PATCH_SIZE / 2.0


# --- The gatherer, the basket and the doctor -----------------------------------


func _talk_to_gatherer() -> void:
	var facts := session.world_state
	var goes := HollowDecision.made(facts)
	var lines: PackedStringArray
	if HollowDecision.gatherer(facts, session.clock.day) == HollowDecision.HURT:
		lines = GATHERER_NEED if goes == HollowDecision.UNDECIDED else GATHERER_LAPSED
	else:
		lines = PackedStringArray(GATHERER_AFTER[goes])
	if goes == HollowDecision.UNDECIDED and not facts.get_fact(HollowDecision.GATHERER_HEARD):
		facts.set_fact(HollowDecision.GATHERER_HEARD, true)
		session.save()
	dialogue.say(SPEAKER, lines)


func _look_into_basket() -> void:
	var facts := session.world_state
	if HollowDecision.made(facts) == HollowDecision.LEFT:
		dialogue.say(BASKET_NAME, BASKET_GONE)
	else:
		dialogue.say(BASKET_NAME, PackedStringArray(BASKET_LINES[HollowDecision.basket(facts, session.clock.day)]))


## What the doctor says of it, after the rest of the talk. Hearing it counts.
func doctor_words() -> PackedStringArray:
	var facts := session.world_state
	if not HollowDecision.has_begun(facts):
		return []
	var goes := HollowDecision.made(facts)
	if goes == HollowDecision.UNDECIDED:
		if not facts.get_fact(HollowDecision.DOCTOR_HEARD):
			facts.set_fact(HollowDecision.DOCTOR_HEARD, true)
			session.save()
		return DOCTOR_NEED.duplicate()
	if HollowDecision.gatherer(facts, session.clock.day) == HollowDecision.HURT:
		return [DOCTOR_LAPSED]
	return [DOCTOR_AFTER[goes]]


# --- At the caps ---------------------------------------------------------------


func _at_patch() -> void:
	var facts := session.world_state
	var goes := HollowDecision.made(facts)
	if goes == HollowDecision.SLEEP:
		_keep_sign()
	elif goes != HollowDecision.UNDECIDED:
		dialogue.say(PATCH_NAME, [DECIDED[goes]])
	elif HollowDecision.is_open(facts):
		_decide()
	elif HollowDecision.is_heard(facts) and session.familiar.listens():
		_see_crown()
	else:
		dialogue.say(PATCH_NAME, PATCH_LINES + PackedStringArray([_named(what_is_missing(facts))]))


## Every price before the question. While Antlermoth's question is open, the light ends it too.
static func explanation(facts: WorldState) -> PackedStringArray:
	var lines := EXPLANATION.duplicate()
	if OldTalk.is_asked(facts):
		lines.insert(2, UNANSWERED)
	return lines


## One line about whoever has not been heard yet, or about what the familiar cannot do yet.
static func what_is_missing(facts: WorldState) -> String:
	if not facts.get_fact(HollowDecision.GATHERER_HEARD):
		return NEEDS_GATHERER
	if not facts.get_fact(HollowDecision.DOCTOR_HEARD):
		return NEEDS_DOCTOR
	return NEEDS_LISTENING


func _see_crown() -> void:
	_is_busy = true
	Sound.play_stream(ContentCatalog.creature(Guardian.SPECIES).voice)
	session.world_state.set_fact(HollowDecision.CROWN_SEEN, true)
	session.save()
	await dialogue.say("", _all_named(CROWN))
	_is_busy = false


func _decide() -> void:
	_is_busy = true
	await dialogue.say(PATCH_NAME, _all_named(explanation(session.world_state)))
	var answers: Array[String] = HollowDecision.ANSWERS
	# What was proposed for an answer that is not among these, and which comes nearest.
	var remembered := Proposals.at_deciding(Proposals.HOLLOW, answers, session.world_state)
	if not remembered.is_empty():
		await dialogue.say("", remembered)
	var options := PackedStringArray(answers.map(func(answer: String) -> String: return OPTIONS[answer]))
	options.append(LEAVE)
	var picked := await dialogue.choose(QUESTION, options)
	# The careful answer comes first, so that pressing on by habit decides nothing.
	if picked < answers.size():
		var goes := answers[picked]
		if await dialogue.choose(CONFIRM[goes][0], ["Not yet", CONFIRM[goes][1]]) == 1:
			await _carry_out(goes)
	_is_busy = false


## Days go by in the dark, and the familiar has its say.
func _carry_out(goes: String) -> void:
	world.set_player_input_enabled(false)
	await _fade_to(1.0).finished
	session.clock.sleep_until(WorldClock.Part.MORNING)
	session.clock.day += DAYS[goes] - 1
	HollowDecision.make(session.world_state, goes, session.clock.day)
	session.save()
	await dialogue.say("", [_named(WORK[goes])])
	world.set_player_input_enabled(false)
	await _fade_to(0.0).finished
	var familiar := session.familiar.called()
	await dialogue.say(familiar, [HollowDecision.familiar_line(goes, familiar)])


func _keep_sign() -> void:
	var facts := session.world_state
	var day := session.clock.day
	var lines: PackedStringArray = [DECIDED[HollowDecision.SLEEP]]
	if not HollowDecision.is_sign_kept(facts, day):
		lines = [SIGN_FADED, _named(SIGN_AGAIN)]
	HollowDecision.keep_sign(facts, day)
	session.save()
	dialogue.say(PATCH_NAME, lines)


func _named(text: String) -> String:
	return text.replace("{name}", session.familiar.called())


func _all_named(lines: PackedStringArray) -> PackedStringArray:
	return PackedStringArray(Array(lines).map(_named))


func _fade_to(alpha: float) -> Tween:
	var fade := create_tween()
	fade.tween_property(_shade, "color:a", alpha, 0.6)
	return fade
