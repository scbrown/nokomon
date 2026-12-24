extends WorldFeature
## Those who can still be seen where they once lived or walked, once the familiar has
## learned to show them. It goes ahead and sits down beside nobody; whoever stands still
## with it then sees who is there. It takes no key and no battle, and nothing is missed:
## they are back at the same hour of the next day. SpiritSights says who is where and when.
##
## The graves and the fen have a feature of their own, see fen.gd.

## Somebody begins to be seen, and goes away again.
signal came
signal went

## In world units: from here on the familiar goes there, from here the player sees
## them, and farther away than this both are over.
const NOTICE := 270.0
const SIGHT := 205.0
const LEAVE := 330.0
## So long the player stands still. Once they know somebody, a moment is enough.
const STILL_SECONDS := 1.8
const KNOWN_SECONDS := 0.4
## It is looked at for a moment before anything is said.
const LOOK_SECONDS := 1.6
const BOWL := Vector2(867, 312)

const SHEETS: Dictionary[StringName, Array] = {
	SpiritSights.WADER: [preload("res://assets/gen/spirits/wader_sheet.png"), Vector2i(36, 44), Vector2i(10, 3)],
	SpiritSights.PULLER: [preload("res://assets/gen/spirits/puller_sheet.png"), Vector2i(60, 48), Vector2i(24, 5)],
	SpiritSights.WETHER: [preload("res://assets/gen/spirits/wether_sheet.png"), Vector2i(40, 28), Vector2i(17, 4)],
}
const FLOURY: Texture2D = preload("res://assets/gen/spirits/wader_floury_sheet.png")
## Of the wader in the pool so much is under water, in source pixels.
const IN_WATER := 7
## Everybody moves a little, now and then: seconds, and for how many of them.
const MOVES: Dictionary[StringName, Vector2] = {
	SpiritSights.WADER: Vector2(4.0, 0.7), SpiritSights.PULLER: Vector2(5.0, 2.2), SpiritSights.WETHER: Vector2(6.0, 1.0),
}
const SITS := "%s sits down beside nobody."
const KEEP_STILL := "Stand still with it."

var _familiar: WorldFeature
var _boulder: WorldFeature
var _words := WorldWords.new()
## Whom the familiar has gone to, or null, and their picture.
var _sight: SpiritSights.Sight
var _shape: SpiritShape
## Pictures of those who are on their way out.
var _leaving: Array[SpiritShape] = []
var _still := 0.0
var _looked := 0.0
var _seconds := 0.0
## What stands on the world about somebody known is said once in a visit.
var _is_told := false


func setup() -> void:
	y_sort_enabled = true
	_familiar = world.get_node("Familiar")
	_boulder = world.get_node("Boulder")
	WorldArt.lay(self, WorldArt.generated("spirits/mill_bowl"), BOWL).z_index = WorldScenery.FLAT_Z
	add_child(_words)


func _physics_process(delta: float) -> void:
	var player := world.player
	if not player.input_enabled:
		return
	_words.pass_time(delta)
	_let_go(delta)
	if not session.familiar.shows_spirits():
		return
	var sight := _nearest()
	if _sight == null or sight == null or sight.id != _sight.id or sight.feet != _sight.feet:
		_end()
		if sight == null or player.position.distance_to(sight.feet) > NOTICE:
			return
		if not _familiar.send_to(self, sight.beside, sight.pose):
			return
		_begin(sight)
	_go_on(delta)


## Whoever is about now and near enough, or null.
func _nearest() -> SpiritSights.Sight:
	# The boulder is close to the mill, and whoever leans on it needs the familiar there.
	if _boulder.calls(world.player.position):
		return null
	var best: SpiritSights.Sight
	for sight in SpiritSights.now(session.world_state, session.clock):
		var distance := world.player.position.distance_to(sight.feet)
		if distance <= LEAVE and (best == null or distance < world.player.position.distance_to(best.feet)):
			best = sight
	return best


func _begin(sight: SpiritSights.Sight) -> void:
	_sight = sight
	_still = 0.0
	_looked = 0.0
	_is_told = false
	var look: Array = SHEETS[sight.id]
	var is_floury := sight.id == SpiritSights.WADER and sight.feet == SpiritSights.AT_POOL
	_shape = SpiritShape.new(FLOURY if is_floury else look[0], look[1], look[2])
	_shape.name = String(sight.id).to_pascal_case()
	_shape.position = sight.feet
	_shape.came.connect(came.emit)
	_shape.went.connect(went.emit)
	add_child(_shape)
	_show_picture()


func _end() -> void:
	if _sight == null:
		return
	_sight = null
	_familiar.call_back(self)
	_shape.is_wanted = false
	_leaving.append(_shape)
	_shape = null


func _let_go(delta: float) -> void:
	for shape: SpiritShape in _leaving.duplicate():
		shape.pass_time(delta)
		if shape.clearness == 0.0:
			_leaving.erase(shape)
			shape.queue_free()


func _go_on(delta: float) -> void:
	_seconds += delta
	var player := world.player
	var is_known := session.journal.has_seen_spirit(_sight.id)
	if not _shape.is_wanted:
		if not _familiar.is_there(self):
			return
		if not is_known:
			_words.say("%s %s" % [SITS % session.familiar.called(), KEEP_STILL], player.position)
		var is_still := player.velocity == Vector2.ZERO and player.position.distance_to(_sight.feet) <= SIGHT
		_still = _still + delta if is_still else 0.0
		if _still < (KNOWN_SECONDS if is_known else STILL_SECONDS):
			return
		_shape.is_wanted = true
		_words.be_quiet()
	_shape.pass_time(delta)
	_show_picture()
	if _shape.clearness < 1.0:
		return
	_looked += delta
	if _looked < LOOK_SECONDS or _is_told:
		return
	_is_told = true
	if is_known:
		_words.say(SpiritSights.again(_sight.id, session.world_state), player.position, 3.5)
		return
	# Before the words, so that closing the game in the middle loses nothing.
	session.journal.note_spirit(_sight.id)
	session.save()
	dialogue.say("", Array(SpiritSights.words(_sight.id, session.world_state)).map(func(line: String) -> String:
		return line.replace("{name}", session.familiar.called())
	))


func _show_picture() -> void:
	var move := MOVES[_sight.id]
	var is_moving := fmod(_seconds, move.x) > move.x - move.y
	var faces_right := _sight.faces_right
	if _sight.id == SpiritSights.WADER and WaterDecision.made(session.world_state) == WaterDecision.UNDECIDED:
		# Up the race, and back toward the trees.
		faces_right = fmod(_seconds, 7.0) > 3.5
	var is_in_water := _sight.feet == SpiritSights.AT_POOL
	_shape.show_picture(1 if is_moving else 0, 0, not faces_right, IN_WATER if is_in_water else 0)
