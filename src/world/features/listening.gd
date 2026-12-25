extends WorldFeature
## The familiar and the very old ones: how it learns to listen from Antlermoth, the talks
## with Antlermoth, Hodmadross and Drovewyrm, and what stays of them in the world, which is
## a stone by the spring and an old line in the ground at the farms. The rules are in
## ListeningLesson and OldTalk. The row that Drovewyrm speaks of is in old_row.gd.
##
## Whoever answers the key here has its own feature. This one is asked first, and offers to
## listen beside whatever else there is to do.

## In the lesson it is the turn of Antlermoth now, or the player's.
signal turned(is_its: bool)
## Somebody very old waits for a picture from the player.
signal asked

const Guardian := preload("res://src/world/features/guardian.gd")
const Drove := preload("res://src/world/features/drove.gd")

const LESSON_REACH := 210.0
## It sits here while they take turns, from Antlermoth.
const PUPIL := Vector2(-96, 42)
## Between somebody very old and the familiar that listens to them, and how far it sits to
## the side, so that the player does not stand in front of it.
const EARS := 78.0
const BESIDE := 54.0
## Farther down in the window than this share of it, the player stands behind the box.
const LOW := 0.63
const LOWERED := "poses/antlermoth_spent"
const LIFTED := "antlermoth_guardian_calmed"
const LINE_SECONDS := 0.3

const ITS_TURN := "It lowers its crown. Now it is its turn: stand still."
const YOUR_TURN := "It lifts its crown. Now it is yours: take a step, and stand still again."
const BROKEN := "You have moved in its turn. It begins again, without any hurry."
const LEARNED: PackedStringArray = [
	"Its turn, and yours, and its turn. That was all of it. {name} has sat through it with both ears back, and something has come over its face, like frost.",
	"{name} has learned to listen, for good. The very old ones do not speak, but they show it pictures, and it can show you.",
	"Nobody has said a word. The wood is as quiet as before, only not as empty.",
]

const QUESTION := "{name} lays back its ears and looks at {old}."
const ANSWERS: PackedStringArray = ["Do as always.", "Listen with it."]
const KEPT: PackedStringArray = [
	"Its eyes fall shut, one after the other. Between the roots a flat stone has come up.",
	"{name} scratches your picture into it.",
]
const NOT_THAT := "It draws in its horns. That was another time."
const FOUND: PackedStringArray = [
	"Its horns stay where they are, both of them. {name} looks west, to where the old path comes to the gate.",
]

## West of where Antlermoth rests, beside the roots.
const STONE := Vector2(2304, 387)
const STONE_BASE := Rect2(2268, 372, 72, 18)
const STONE_REACH := 66.0
const STONE_LINES: PackedStringArray = ["Your picture, scratched into the stone by a small paw. The roots have grown around it, and not over it."]

## The upper left corner of the old line in the ground, in source pixels of the farms.
const GROUND: Dictionary[String, Vector2] = {
	PathDecision.AROUND: Vector2(452, 326), PathDecision.THROUGH: Vector2(452, 326), PathDecision.LANE: Vector2(452, 326),
}
const GROUND_REACH := 78.0
const GROUND_LINES := {
	PathDecision.AROUND: ["Snail shells, small and white, in a long bow. This was the edge of a lake, and the path goes straight over it.", "So once before somebody had to go around here. It did not stay that way."],
	PathDecision.THROUGH: ["Under the grass the ground is pressed into a trough, far wider than the path. The prints in it are old, and all of them go south.", "So it was theirs before. And after that it was not."],
	PathDecision.LANE: ["The feet of two walls, side by side, just as far apart as your stakes. The stones are worn on the inside, by shoulders and by hands.", "So somebody had that thought before. Nobody here remembers it."],
}

var _lesson := ListeningLesson.new()
var _words := WorldWords.new()
var _box: ListeningBox
var _familiar: WorldFeature
var _guardian: WorldFeature
var _drove: WorldFeature
var _slag: WorldFeature
var _clinic: WorldFeature
var _stone: Sprite2D
var _ground: Sprite2D
## The key goes to whoever else answers here.
var _passes := false
var _busy := false
## Its crown is down. Its own feature lifts it with every new fact.
var _is_lowered := false


func setup() -> void:
	y_sort_enabled = true
	_familiar = world.get_node("Familiar")
	_guardian = world.get_node("Guardian")
	_drove = world.get_node("Drove")
	_slag = world.get_node("Slag")
	_clinic = world.get_node("Clinic")
	_box = ListeningBox.new()
	_box.name = "ListeningBox"
	dialogue.get_parent().add_child.call_deferred(_box)
	_stone = WorldArt.stand(self, WorldArt.generated("old_stone_people"), STONE)
	_stone.name = "Stone"
	_ground = WorldArt.lay(self, WorldArt.generated("old_ground_lane"), Vector2.ZERO)
	_ground.name = "Ground"
	_ground.z_index = WorldScenery.FLAT_Z
	add_child(_words)
	session.world_state.changed.connect(func(key: StringName) -> void:
		if key in [OldTalk.ANSWER, OldTalk.LINE_FOUND]:
			_show_what_stays()
	)
	_show_what_stays()


func _show_what_stays() -> void:
	var facts := session.world_state
	var answer := OldTalk.answer(facts)
	_stone.visible = not answer.is_empty()
	if _stone.visible:
		_stone.texture = WorldArt.generated("old_stone_" + answer)
	_ground.visible = OldTalk.is_line_found(facts)
	if _ground.visible:
		var goes := PathDecision.made(facts)
		_ground.texture = WorldArt.generated("old_ground_" + goes)
		_ground.position = FarmsLayout.at(GROUND[goes])


func answers_first() -> bool:
	return true


## Where an old one is listened to, it is measured as whoever otherwise answers for it.
func answers_from(player_position: Vector2, place: Vector2, mark: Vector2) -> Vector2:
	if _stone.visible and place.distance_to(STONE) <= STONE_REACH or _is_at_ground(place):
		return super(player_position, place, mark)
	match _who_is_at(place):
		&"":
			return super(player_position, place, mark)
		OldTalk.ANTLERMOTH:
			return _guardian.answers_from(player_position, place, mark)
		OldTalk.HODMADROSS when not _is_in_sanctuary(place):
			return _slag.answers_from(player_position, place, mark)
		OldTalk.DROVEWYRM when not _is_in_sanctuary(place):
			return _drove.answers_from(player_position, place, mark)
	return _clinic.answers_from(player_position, place, mark)


func blocks(position_value: Vector2) -> bool:
	return _stone != null and _stone.visible and STONE_BASE.has_point(position_value)


## The stone comes up where somebody could have stood before.
func wakes_at(place: Vector2) -> Vector2:
	return Vector2(place.x, STONE_BASE.end.y + 6.0) if blocks(place) else place


func mark_over(place: Vector2) -> Vector2:
	if _busy:
		return NOBODY
	if _stone.visible and place.distance_to(STONE) <= STONE_REACH:
		return WorldArt.over(_stone)
	if _is_at_ground(place):
		return _ground_middle() - Vector2(0, 30)
	match _who_is_at(place):
		&"":
			return NOBODY
		OldTalk.ANTLERMOTH:
			return _guardian.mark_over(place)
		OldTalk.HODMADROSS when not _is_in_sanctuary(place):
			return _slag.mark_over(place)
		OldTalk.DROVEWYRM when not _is_in_sanctuary(place):
			return _drove.mark_over(place)
	return _clinic.mark_over(place)


func interact(place: Vector2) -> bool:
	if _passes or _busy:
		return false
	if _stone.visible and place.distance_to(STONE) <= STONE_REACH:
		dialogue.say("The stone", STONE_LINES)
		return true
	if _is_at_ground(place):
		dialogue.say("The ground", PackedStringArray(GROUND_LINES[PathDecision.made(session.world_state)]))
		return true
	var who := _who_is_at(place)
	if who.is_empty():
		return false
	_turn_to(who, place)
	return true


func _ground_middle() -> Vector2:
	return _ground.position + _ground.texture.get_size() * ExplorationWorld.PIXEL / 2.0


func _is_at_ground(place: Vector2) -> bool:
	return _ground.visible and place.distance_to(_ground_middle()) <= GROUND_REACH


func _is_in_sanctuary(place: Vector2) -> bool:
	return ClinicInside.area_at(place) == ClinicInside.Area.SANCTUARY


## Who of the very old is within reach here and would show something now, or nobody.
func _who_is_at(place: Vector2) -> StringName:
	if not session.familiar.listens():
		return &""
	if _is_in_sanctuary(place):
		var guest: ClinicGuest = _clinic.inside.guest_near(place)
		return guest.creature_id() if guest != null and guest.creature_id() in OldTalk.ALL else &""
	if _is_calm() and _guardian.mark_over(place) != NOBODY:
		return OldTalk.ANTLERMOTH
	var facts := session.world_state
	if place.distance_to(_drove._place) <= Drove.REACH and not _drove._is_with_herd:
		var is_here: bool = _is_in_party(OldTalk.DROVEWYRM) if OldTalk.is_friend(OldTalk.DROVEWYRM, facts) else facts.get_fact(Drove.SEEN)
		return OldTalk.DROVEWYRM if is_here else &""
	match _slag._answers(place):
		"snail":
			return OldTalk.HODMADROSS if _slag._rules.state != CreatureBehavior.State.SLEEP else &""
		"puddle", "pond":
			return OldTalk.HODMADROSS if _is_in_party(OldTalk.HODMADROSS) else &""
	return &""


func _is_calm() -> bool:
	return session.world_state.get_fact(Guardian.CALMED) and not _guardian._busy


func _is_in_party(species: StringName) -> bool:
	return session.party.any(func(friend: CreatureInstance) -> bool: return friend.definition.id == species)


# --- The talks ----------------------------------------------------------------


## The first answer leaves everything as it was before the familiar could listen.
func _turn_to(who: StringName, place: Vector2) -> void:
	_busy = true
	var old := ContentCatalog.creature(who).species_name
	var picked := await dialogue.choose(_named(QUESTION).replace("{old}", old), ANSWERS)
	if picked == 0:
		_busy = false
		_passes = true
		world.try_interact()
		_passes = false
		return
	world.set_player_input_enabled(false)
	var old_place := _place_of(who, place)
	var to_player := world.player.position - old_place
	var aside := Vector2(-BESIDE, 0) if absf(to_player.y) >= absf(to_player.x) else Vector2(0, BESIDE)
	_familiar.send_to(self, old_place + to_player.limit_length(EARS) + aside, "idle_" + _facing_to(old_place))
	_box.is_at_top = world.player.get_global_transform_with_canvas().origin.y > LOW * world.get_viewport_rect().size.y
	Sound.play_stream(ContentCatalog.creature(who).voice)
	_is_lowered = who == OldTalk.ANTLERMOTH
	await _listen(who)
	_lift()
	_familiar.call_back(self)
	_busy = false
	if not dialogue.visible:
		world.set_player_input_enabled(true)


func _place_of(who: StringName, place: Vector2) -> Vector2:
	if _is_in_sanctuary(place):
		return (_clinic.inside.guest_near(place) as ClinicGuest).feet()
	match who:
		OldTalk.ANTLERMOTH:
			return Guardian.ASIDE
		OldTalk.DROVEWYRM:
			return _drove._place
	return place if OldTalk.is_friend(who, session.world_state) else _slag._snail.feet()


func _facing_to(place: Vector2) -> String:
	return HerdWalk.facing_along(place - world.player.position)


func _listen(who: StringName) -> void:
	var facts := session.world_state
	var portrait := session.familiar.portrait()
	var pictures := OldTalk.pictures(who, session)
	var word := OldTalk.word(who, session)
	await _box.show_pictures(portrait, pictures, word)
	# Before any answer, so that closing the game in the middle loses nothing.
	OldTalk.note_heard(who, facts, pictures)
	session.save()
	var replies := OldTalk.replies(who, facts)
	while not replies.is_empty():
		asked.emit()
		var picked := await _box.choose(portrait, replies, word)
		if picked == 0:
			return
		var reply := replies[picked]
		if who == OldTalk.ANTLERMOTH:
			OldTalk.keep_answer(facts, reply)
			world.player.position = wakes_at(world.player.position)
			session.save()
			await dialogue.say(ContentCatalog.creature(who).species_name, _all_named(KEPT))
			return
		if OldTalk.find_line(facts, reply):
			session.save()
			await _box.show_pictures(portrait, OldTalk.years_after(reply), word)
			await dialogue.say(ContentCatalog.creature(who).species_name, _all_named(FOUND))
			return
		await dialogue.say(ContentCatalog.creature(who).species_name, [NOT_THAT])
		world.set_player_input_enabled(false)


func _named(text: String) -> String:
	return text.replace("{name}", session.familiar.called())


func _all_named(lines: PackedStringArray) -> PackedStringArray:
	return PackedStringArray(Array(lines).map(_named))


# --- The lesson ---------------------------------------------------------------


func _lift() -> void:
	if _is_lowered:
		_is_lowered = false
		_guardian._antlermoth.texture = WorldArt.generated(LIFTED)


func _physics_process(delta: float) -> void:
	if _is_lowered:
		_guardian._antlermoth.texture = WorldArt.generated(LOWERED)
	if session.familiar.listens() or _busy or not world.player.input_enabled:
		return
	_words.pass_time(delta)
	if not _is_calm():
		return
	var player := world.player
	var is_near := player.position.distance_to(Guardian.ASIDE) <= LESSON_REACH
	if not is_near and _lesson.turn == ListeningLesson.Turn.NOBODYS:
		return
	var turn_before := _lesson.turn
	var has_learned := _lesson.advance(delta, is_near, player.velocity != Vector2.ZERO)
	if has_learned:
		_learn()
		return
	if _lesson.turn != turn_before and _lesson.turn != ListeningLesson.Turn.NOBODYS:
		turned.emit(_lesson.turn == ListeningLesson.Turn.ITS)
	if _lesson.turn == ListeningLesson.Turn.ITS:
		_is_lowered = true
	else:
		_lift()
	match _lesson.turn:
		ListeningLesson.Turn.NOBODYS:
			_words.be_quiet()
			_familiar.call_back(self)
		ListeningLesson.Turn.ITS:
			_words.say(BROKEN if _lesson.was_broken else ITS_TURN, player.position, LINE_SECONDS)
			_familiar.send_to(self, Guardian.ASIDE + PUPIL, _pose_in_its_turn())
		ListeningLesson.Turn.YOURS:
			_words.say(YOUR_TURN, player.position, LINE_SECONDS)
			_familiar.send_to(self, Guardian.ASIDE + PUPIL, "idle_right")


## It looks on first, lies down halfway through the second round, and in the third with it.
func _pose_in_its_turn() -> String:
	var joins_after: float = [INF, ListeningLesson.ITS_SECONDS / 2.0, 0.0][mini(_lesson.rounds, 2)]
	return "rest_right" if _lesson.seconds >= joins_after else "idle_right"


func _learn() -> void:
	_words.be_quiet()
	_lift()
	_familiar.call_back(self)
	session.world_state.set_fact(Familiar.LISTEN_FACT, true)
	session.save()
	dialogue.say(session.familiar.called(), _all_named(LEARNED))
