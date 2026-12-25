extends WorldFeature
## The clinic in Brassleaf: the way in, out and through to the sanctuary, and the
## doctor, who heals the whole party for free. In the sanctuary the party can rest by
## itself, on the straw among the friends who live there. ClinicInside knows the rooms.

const DOOR := ExplorationWorld.CLINIC_DOOR
const REACH := 62.0
const DOOR_MARK := Vector2(0, -90)
## Whoever walks up here goes in.
const DOORWAY := Rect2(DOOR - Vector2(24, 30), Vector2(48, 32))
const FADE_SECONDS := 0.18
## The view moves down so far while creatures are healed, or the lines would
## cover the nests.
const NESTS_VIEW := Vector2(0, 150)
## How dark the sanctuary gets while the party sleeps.
const DUSK := 0.55
## A rest on the straw is a nap. For a whole night there is the bed.
const NAP_SECONDS := 45.0
const REST_QUESTION := "The straw is dry and warm. Rest here for a while?"
## Without a treat nobody else could be won over, so the doctor always has one left.
const TREAT := &"honeyed_seed"
## The Doctor's Letter in the satchel, and what the doctor says about it once.
const LETTER: PackedStringArray = [
	"\"Come to Brassleaf, if you can. The well is dry, and in Fernwood the creatures have left their old paths.\"",
	"\"I cannot leave my patients. Go east into Fernwood for me, slowly, and see how they live now.\"",
	"\"My door is in the south of the town. Whoever travels with you is cared for here, and it costs nothing. The doctor.\"",
]
const LETTER_CAME := &"doctor_met"
const LETTER_LINES: PackedStringArray = [
	"So my letter found you, and you came. Thank you.",
	"Fernwood begins where the path leaves the town to the east. See how its creatures live, and bring me anybody who is hurt.",
]
const TREAT_LINE := "Not one treat left in that satchel? Take this honeyed seed. My patients never finish theirs."
## A wild one lies in one of the nests, after a day with too many battles in one place.
const WILD_PATIENT := "The other nest is taken. Somebody found that %s %s, worn out and nothing worse. It wants one quiet night."
const WILD_PLACES: Dictionary[StringName, String] = {
	Habitats.FERNWOOD: "in Fernwood", Habitats.POOL: "at the pool", Habitats.FARMS: "at the farms",
	Habitats.POND: "at the ice pond", Habitats.ICEHOUSE: "by the icehouse",
}
const OUT_VISITING := "%s has gone out for the evening, to see where it used to live. It comes back by itself."
const BED_QUESTION := "The blanket is turned back. Sleep here, and wake up when?"
## The first answer changes nothing, because the player may be hurrying through.
const BED_ANSWERS: PackedStringArray = ["Not now", "In the morning", "In the evening"]
const WAKING := {
	WorldClock.Part.MORNING: "You wake in the morning. The doctor has opened the shutters, and everyone is rested.",
	WorldClock.Part.EVENING: "You wake in the evening. The lamps are lit, and everyone is rested.",
}
const GREETINGS := {
	"curious": [
		"%s bumps its head against your hand, then looks towards the shelter. That is where you choose who comes along.",
		"%s has found something under the straw and wants you to see it. Then it looks from you to the shelter, and back.",
	],
	"wary": [
		"%s watches you for a moment, then the shelter, then you again. It would like to come along, and that is settled there.",
		"%s comes one step closer. Then it remembers that it is shy, and looks towards the shelter instead of at you.",
	],
	"aggressive": [
		"%s makes itself as large as it can, knows you, and leans against your leg. Its eyes are on the shelter. It is ready to go.",
		"%s guards the best place here, and you may stand in it. But it keeps looking towards the shelter, where friends set out with you.",
	],
}

var inside: ClinicInside
var _area := ClinicInside.Area.OUTSIDE
var _is_fading := false
var _shade: ColorRect
var _fade: Tween
var _camera: Camera2D
var _outside_view: Rect2i
var _player_view := CreatureBehavior.PlayerView.new()


func setup() -> void:
	y_sort_enabled = true
	inside = ClinicInside.new()
	inside.name = "Inside"
	add_child(inside)
	session.clock.turned.connect(_show_sun)
	_show_sun()
	session.friends_changed.connect(_show_guests)
	session.clock.turned.connect(_show_guests_unseen)
	_show_guests()
	session.world_state.changed.connect(func(key: StringName) -> void:
		if String(key).begins_with("habitat_"):
			_show_wild_patient()
	)
	session.clock.turned.connect(_show_wild_patient)
	_show_wild_patient()
	# It covers the world, but not the interface, which has the next layer.
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_shade = ColorRect.new()
	_shade.color = Color(ClinicInside.NIGHT, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_shade)
	_camera = world._camera
	_outside_view = Rect2i(
		_camera.limit_left, _camera.limit_top,
		_camera.limit_right - _camera.limit_left, _camera.limit_bottom - _camera.limit_top
	)
	# A saved game always continues in front of the door. So no save depends on
	# where the furniture stands.
	session.saving.connect(func() -> void:
		if ClinicInside.area_at(world.player.position) != ClinicInside.Area.OUTSIDE:
			session.player_position = DOOR
	)


func _show_sun() -> void:
	inside.has_sun = not session.clock.is_lamp_time() and not session.clock.is_raining()


## Without those who are out on a visit, see Habitats.
func _show_guests() -> void:
	inside.show_guests(Habitats.at_the_sanctuary(session))


## Nobody goes or comes back before the player's eyes.
func _show_guests_unseen() -> void:
	if _area != ClinicInside.Area.SANCTUARY:
		_show_guests()


func _show_wild_patient() -> void:
	inside.keep_wild(Habitats.patient(session))


## Main calls this after a lost battle.
func wake_up() -> void:
	_put_player(ClinicInside.at(ClinicInside.BEDSIDE), "down")
	_shade.color.a = 1.0
	_fade_to(0.0, 4 * FADE_SECONDS)


func mark_over(player_position: Vector2) -> Vector2:
	if _is_fading or _is_through_wall(player_position):
		return NOBODY
	match ClinicInside.area_at(player_position):
		ClinicInside.Area.ROOM:
			if ClinicInside.is_in(player_position, ClinicInside.DOCTOR_REACH):
				return WorldArt.over_person(ClinicInside.at(ClinicInside.DOCTOR))
			if ClinicInside.is_in(player_position, ClinicInside.BED_REACH):
				return ClinicInside.at(ClinicInside.BED_MARK)
		ClinicInside.Area.SANCTUARY:
			var guest := inside.guest_near(player_position)
			if guest != null:
				return guest.mark_place()
			for index in ClinicInside.STRAW_REACH.size():
				if ClinicInside.is_in(player_position, ClinicInside.STRAW_REACH[index]):
					return ClinicInside.at(ClinicInside.STRAW_MARKS[index])
			if ClinicInside.is_in(player_position, ClinicInside.SHELTER_REACH):
				return ClinicInside.at(ClinicInside.SHELTER_MARK)
		_:
			if player_position.distance_to(DOOR) <= REACH:
				return DOOR + DOOR_MARK
	# The doors from the inside, as interact() goes through them.
	var way := _way_at(player_position)
	return NOBODY if way.is_empty() else way.mark


## The place ahead of the player may be in the next room.
func _is_through_wall(place: Vector2) -> bool:
	return ClinicInside.area_at(place) != ClinicInside.area_at(world.player.position)


## The doctor, the bed, each guest, each heap of straw, the shelter and the doors each answer
## for themselves.
func answerer(player_position: Vector2) -> StringName:
	match ClinicInside.area_at(player_position):
		ClinicInside.Area.ROOM:
			if ClinicInside.is_in(player_position, ClinicInside.DOCTOR_REACH):
				return &"doctor"
			if ClinicInside.is_in(player_position, ClinicInside.BED_REACH):
				return &"bed"
		ClinicInside.Area.SANCTUARY:
			var guest := inside.guest_near(player_position)
			if guest != null:
				return StringName("guest %d" % guest.get_instance_id())
			for index in ClinicInside.STRAW_REACH.size():
				if ClinicInside.is_in(player_position, ClinicInside.STRAW_REACH[index]):
					return StringName("straw %d" % index)
			if ClinicInside.is_in(player_position, ClinicInside.SHELTER_REACH):
				return &"shelter"
	return &"door"


func is_busy() -> bool:
	return _is_fading


func interact(player_position: Vector2) -> bool:
	if _is_fading:
		return true
	if _is_through_wall(player_position):
		return false
	var way := _way_at(player_position)
	match ClinicInside.area_at(player_position):
		ClinicInside.Area.ROOM:
			if ClinicInside.is_in(player_position, ClinicInside.DOCTOR_REACH):
				_see_doctor()
				return true
			if ClinicInside.is_in(player_position, ClinicInside.BED_REACH):
				_go_to_bed()
				return true
		ClinicInside.Area.SANCTUARY:
			var guest := inside.guest_near(player_position)
			if guest != null:
				_greet(guest)
				return true
			if ClinicInside.STRAW_REACH.any(func(straw: Rect2) -> bool: return ClinicInside.is_in(player_position, straw)):
				_rest_on_straw()
				return true
			if ClinicInside.is_in(player_position, ClinicInside.SHELTER_REACH):
				world.sanctuary_requested.emit()
				return true
		_:
			if player_position.distance_to(DOOR) <= REACH:
				way = _way_at(DOOR)
	if way.is_empty():
		return false
	_go(way)
	return true


func _physics_process(delta: float) -> void:
	var player := world.player
	_fit_to_area()
	if _is_fading or not player.input_enabled:
		return
	if _area != ClinicInside.Area.OUTSIDE:
		_player_view.place = player.position
		inside.move_guests(delta, _player_view)
	var way := _way_at(player.position)
	if not way.is_empty() and player.velocity.normalized().dot(way.walk) > 0.8:
		_go(way)


## The door the player stands at: which way to walk through it, where it leads, which
## way they look then and where its mark hangs. Empty when there is none.
func _way_at(place: Vector2) -> Dictionary:
	if DOORWAY.has_point(place):
		return {"walk": Vector2.UP, "to": ClinicInside.at(ClinicInside.BY_FRONT_DOOR), "facing": "up", "mark": DOOR + DOOR_MARK}
	if ClinicInside.is_in(place, ClinicInside.FRONT_MAT):
		return {"walk": Vector2.DOWN, "to": DOOR, "facing": "down", "mark": ClinicInside.at(ClinicInside.FRONT_DOOR_MARK)}
	if ClinicInside.is_in(place, ClinicInside.BACK_DOORWAY):
		return {"walk": Vector2.UP, "to": ClinicInside.at(ClinicInside.BY_BACK_STEP), "facing": "up", "mark": ClinicInside.at(ClinicInside.BACK_DOOR_MARK)}
	if ClinicInside.is_in(place, ClinicInside.BACK_STEP):
		return {"walk": Vector2.DOWN, "to": ClinicInside.at(ClinicInside.BY_BACK_DOOR), "facing": "down", "mark": ClinicInside.at(ClinicInside.BACK_STEP_MARK)}
	return {}


func _go(way: Dictionary) -> void:
	_is_fading = true
	Sound.play(&"world/door")
	world.player.indoor_limits = _stand_still
	await _fade_to(1.0, FADE_SECONDS).finished
	_is_fading = false
	_put_player(way.to, way.facing)
	_fade_to(0.0, FADE_SECONDS)


func _stand_still(from: Vector2, _to: Vector2) -> Vector2:
	return from


func _put_player(place: Vector2, facing: String) -> void:
	world.player.position = place
	world.player.face(facing)
	_area = ClinicInside.area_at(place)
	_show_guests()
	_arrange()


## Another feature may move the player away at any time.
func _fit_to_area() -> void:
	var area := ClinicInside.area_at(world.player.position)
	if area != _area:
		_area = area
		_show_guests()
		_arrange()


## Everything that is different in here: the camera, where the player can walk,
## and the creatures outside, which rest.
func _arrange() -> void:
	var is_outside := _area == ClinicInside.Area.OUTSIDE
	world.player.indoor_limits = Callable() if is_outside else inside.limit_step
	world._wild.set_physics_process(is_outside)
	var view := _outside_view
	if not is_outside:
		var shown := ClinicInside.VIEWS[_area]
		view = Rect2i(ClinicInside.at(shown.position), shown.size * ClinicInside.PIXEL)
	_camera.limit_left = view.position.x
	_camera.limit_top = view.position.y
	_camera.limit_right = view.end.x
	_camera.limit_bottom = view.end.y
	_camera.reset_smoothing()


func _fade_to(alpha: float, seconds: float) -> Tween:
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_shade, "color:a", alpha, seconds)
	return _fade


func _see_doctor() -> void:
	inside.turn_doctor(world.player.position)
	var patients := session.patients()
	if patients.is_empty():
		var lines := _remembers() + _speak_of_letter()
		lines.append("Bright eyes, all of them. If it is you who is tired, the open bed is free.")
		if not session.sanctuary.is_empty():
			lines.append("Your other friends are out at the back. Go to the shelter there to settle who travels with you.")
			lines.append("And if yours would rather sleep under the sky, there is clean straw beside them.")
		lines.append_array(_speak_of_the_others())
		lines.append_array(world.get_node("HollowCaps").doctor_words())
		lines.append_array(_give_treat())
		dialogue.say("Doctor", lines)
		return
	create_tween().tween_property(_camera, "offset", NESTS_VIEW, FADE_SECONDS)
	var nests := inside.free_nests()
	for first in range(0, patients.size(), nests):
		var lying := patients.slice(first, first + nests)
		inside.lay_in_nests(lying)
		var names := " and ".join(lying.map(func(creature: CreatureInstance) -> String: return creature.nickname))
		await dialogue.say("Doctor", ["Into the nests with you, %s. Warm water, clean moss and a little quiet." % names])
	inside.lay_in_nests([])
	session.heal_party()
	var words: PackedStringArray = ["There now. Everyone is rested and well again."]
	words.append_array(_remembers())
	words.append_array(_speak_of_letter())
	words.append_array(_speak_of_the_others())
	words.append_array(world.get_node("HollowCaps").doctor_words())
	words.append_array(_give_treat())
	session.save()
	await dialogue.say("Doctor", words)
	create_tween().tween_property(_camera, "offset", Vector2.ZERO, FADE_SECONDS)


## Of what the player did, see Remembrance. Whoever is hurt is healed first.
func _remembers() -> PackedStringArray:
	return world.get_node("Remembrance").words_for(&"doctor")


## Of the wild one in the nest, and of a friend who is not in the sanctuary now.
func _speak_of_the_others() -> PackedStringArray:
	var lines: PackedStringArray = []
	var species := Habitats.patient(session)
	if not species.is_empty():
		lines.append(WILD_PATIENT % [ContentCatalog.creature(species).species_name, WILD_PLACES[Habitats.uneasy(session)]])
	var out := Habitats.away(session)
	if not out.is_empty():
		lines.append(OUT_VISITING % out[0].nickname)
	return lines


## Main calls this when the letter is used in the satchel.
func read_letter() -> void:
	await dialogue.say(ContentCatalog.item(ItemUse.LETTER).display_name, LETTER)


## Once in a game, at the first talk.
func _speak_of_letter() -> PackedStringArray:
	if session.world_state.get_fact(LETTER_CAME):
		return []
	session.world_state.set_fact(LETTER_CAME, true)
	session.save()
	return LETTER_LINES.duplicate()


## Sleep as long as the player likes. So nobody has to wait for the evening or the day.
func _go_to_bed() -> void:
	var answer := await dialogue.choose(BED_QUESTION, BED_ANSWERS)
	if answer == 0:
		return
	var part := WorldClock.Part.MORNING if answer == 1 else WorldClock.Part.EVENING
	_is_fading = true
	world.set_player_input_enabled(false)
	await _fade_to(1.0, 2 * FADE_SECONDS).finished
	session.sleep_until(part)
	_put_player(ClinicInside.at(ClinicInside.BEDSIDE), "down")
	session.save()
	await _fade_to(0.0, 4 * FADE_SECONDS).finished
	_is_fading = false
	dialogue.say("", [WAKING[part]])


## As good as the doctor, and free, too.
func _rest_on_straw() -> void:
	if session.patients().is_empty():
		dialogue.say("", ["The straw is dry and warm. Nobody in your party is tired or hurt."])
		return
	# The first option changes nothing.
	if await dialogue.choose(REST_QUESTION, ["Not now", "Rest among the others" if not inside.guests.is_empty() else "Rest"]) == 0:
		return
	var lines: PackedStringArray = ["%s turns around three times and lies down." % session.party[0].nickname]
	if not inside.guests.is_empty():
		var names := inside.guests.slice(0, 2).map(func(guest: ClinicGuest) -> String: return guest.friend.nickname)
		lines[0] += " %s %s closer." % [" and ".join(names), "come" if names.size() > 1 else "comes"]
		for guest in inside.guests:
			guest.greet(world.player.position)
	lines.append("%s curls up between your boots. For a while there is only breathing." % session.familiar.called())
	_change_in_the_dark(inside.lay_on_straw.bind(session.party, world.player.position), DUSK)
	await dialogue.say("", lines)
	session.clock.advance(NAP_SECONDS)
	session.heal_party()
	session.save()
	_change_in_the_dark(inside.lay_on_straw.bind([] as Array[CreatureInstance], Vector2.ZERO), 0.0)
	dialogue.say("", ["The light has moved across the grass. Everyone is rested and well again."])


## Something that nobody should see happen. Afterwards the shade is `alpha` dark.
func _change_in_the_dark(change: Callable, alpha: float) -> void:
	_fade_to(1.0, FADE_SECONDS)
	_fade.tween_callback(change)
	_fade.tween_property(_shade, "color:a", alpha, 2 * FADE_SECONDS)


## One treat for a player who has none, and the words that go with it.
func _give_treat() -> PackedStringArray:
	if not session.inventory.entries_for_category(InventoryItemDefinition.Category.TREATS).is_empty():
		return []
	session.inventory.add_item(ContentCatalog.item(TREAT))
	session.save()
	return [TREAT_LINE]


func _greet(guest: ClinicGuest) -> void:
	guest.greet(world.player.position)
	Sound.play_stream(guest.friend.definition.voice)
	var lines: Array = GREETINGS[guest.friend.definition.behavior]
	dialogue.say(guest.friend.nickname, [lines[inside.guests.find(guest) % lines.size()] % guest.friend.nickname])
