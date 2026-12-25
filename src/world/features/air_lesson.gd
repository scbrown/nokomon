extends WorldFeature
## An old Galewit teaches its young on the railway bank at the farms, where the wind that
## comes over the fields has nowhere to go but up. The familiar stands beside them. Whoever
## sends it off when the grass bows sees it carried, and after three times it can glide.
##
## A jump at the wrong moment ends in soft grass, and after two of them the familiar waits
## for the gust by itself. So everybody gets there, and nothing is at stake. The birds are
## not in the way of anything: nobody battles or befriends them. Then they fly to the shelf
## over the sand pit, see sand_gap.gd. RisingAir has the rules of the wind.

signal jumped(is_carried: bool)

const SPECIES := &"galewit"
## In source pixels, from the corner of the farms.
const HOMES: Array[Vector2] = [Vector2(344, 424), Vector2(362, 434), Vector2(326, 436)]
const FOOT := Vector2(384, 453)
const PERCH := Vector2(380, 432)
const COIL := Vector2(398, 462)
## Whoever stands here is part of the lesson.
const PLACE := Rect2(314, 450, 88, 46)
## The slope itself, where the grass shows the wind.
const SLOPE := Rect2(300, 402, 116, 42)
const BLADES := 90

const GOOD_JUMPS := 3
## After so many falls the familiar knows what to wait for.
const FALLS := 2
const FLIGHT_SECONDS := 2.1
const FALL_SECONDS := 1.5
const CLIMB_SECONDS := 0.5
## How far and how high it comes, better each time.
const FAR: Array[float] = [26.0, 40.0, 60.0]
const HIGH: Array[float] = [13.0, 20.0, 30.0]
## The birds go up on every gust, in this part of the time between two of them.
const BIRDS_UP := Vector2(2.7, 5.0)
const STEPS_PER_SECOND := 10.0
const STILL := Color("#a9b45f")
const BOWED := Color("#bdd28c")
const BOWED_SHADE := Color("#5c6b34")

const HOW := "The birds sit still until the grass bows. Press %s when it does."
const TOO_EARLY := "The grass stood still, and so did the air. Nobody is hurt."
const BY_ITSELF := "{name} looks at the birds. The next time it will wait for the grass by itself."
const WAITS := "{name} waits for the grass."
const CARRIED: PackedStringArray = ["It carries! Twice more, and {name} has it.", "Higher already. Once more."]
const LEARNED: PackedStringArray = [
	"The gust comes, and {name} is over the rails before you can worry. It turns, and lands beside your boots.",
	"{name} has learned to glide, for good. It is too small to carry you, but a line it can take over a gap.",
	"There is one in the grass, coiled up. The surveyors of the railway forgot it, and their red and white rods as well.",
	"The birds have seen enough. They fly off along the line, to where the sand is.",
]

enum Stage { AWAY, COMING, READY, FLYING, FALLING, CLIMBING, DONE }

var _stage := Stage.AWAY
var _birds: SoaringBirds
var _coil: Sprite2D
var _grass: Node2D
var _familiar: WorldFeature
var _words := WorldWords.new()
var _seconds := 0.0
var _step := -1
var _way := 0.0
var _good := 0
var _falls := 0
## Sent off, and waiting for the gust.
var _waits := false
var _are_leaving := false


func setup() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_familiar = world.get_node("Familiar")
	var homes: Array[Vector2] = []
	for home in HOMES:
		homes.append(FarmsLayout.at(home))
	_birds = SoaringBirds.new(homes)
	_birds.is_raised = true
	add_child(_birds)
	_coil = WorldArt.stand(self, WorldArt.generated("survey_coil"), FarmsLayout.at(COIL))
	_grass = Node2D.new()
	_grass.z_index = 1
	_grass.draw.connect(_draw_grass)
	add_child(_grass)
	add_child(_words)
	_show()


## The birds are here, and there is something to learn.
func is_open() -> bool:
	return not session.familiar.glides() and RisingAir.is_bird_time(session.clock)


func mark_over(player_position: Vector2) -> Vector2:
	if not is_open() or _stage != Stage.READY or _waits or not FarmsLayout.is_in(player_position, PLACE):
		return NOBODY
	return WorldArt.over_person(_familiar.companion.position)


func interact(player_position: Vector2) -> bool:
	if mark_over(player_position) == NOBODY:
		return false
	if _falls >= FALLS:
		_waits = true
		_words.say(_named(WAITS), world.player.position)
	else:
		_jump()
	return true


func _physics_process(delta: float) -> void:
	var player := world.player
	if not ExplorationWorld.is_at_farms(player.position):
		_leave_off()
		return
	if not player.input_enabled:
		return
	_seconds += delta
	_words.pass_time(delta)
	_show()
	_move_birds(delta)
	if int(_seconds * STEPS_PER_SECOND) != _step and WorldArt.is_near_view(self, FarmsLayout.at(SLOPE.get_center()), 300.0):
		_step = int(_seconds * STEPS_PER_SECOND)
		_grass.queue_redraw()
	# A jump that has begun ends on the ground, even when the night has come meanwhile.
	if not (is_open() or _is_in_the_air()) or not FarmsLayout.is_in(player.position, PLACE):
		_leave_off()
		return
	_teach(delta)


## The birds stay beside it until it is on the ground, and sleep only then.
func _show() -> void:
	_birds.visible = is_open() or _is_in_the_air() or _are_leaving
	_coil.visible = not session.familiar.glides()


func _is_in_the_air() -> bool:
	return _stage in [Stage.FLYING, Stage.FALLING]


func _move_birds(delta: float) -> void:
	if _are_leaving:
		_are_leaving = not _birds.leave(delta)
	elif _birds.visible:
		var now := fposmod(_seconds, RisingAir.EVERY)
		if now >= BIRDS_UP.x:
			_birds.soar(inverse_lerp(BIRDS_UP.x, BIRDS_UP.y, now), delta)
		else:
			_birds.sit(delta)


## Whoever walks away takes the familiar along. What it has learned so far it keeps.
func _leave_off() -> void:
	if _stage in [Stage.AWAY, Stage.DONE]:
		return
	_familiar.call_back(self)
	_stage = Stage.AWAY
	_waits = false
	_words.be_quiet()


func _teach(delta: float) -> void:
	match _stage:
		Stage.AWAY:
			if _familiar.send_to(self, FarmsLayout.at(FOOT), "idle_up"):
				_stage = Stage.COMING
		Stage.COMING:
			# Said again in every step, because it comes along first when the player was put here.
			if _familiar.send_to(self, FarmsLayout.at(FOOT), "idle_up") and _familiar.is_there(self):
				_begin(Stage.CLIMBING)
		Stage.CLIMBING:
			_way = minf(1.0, _way + delta / CLIMB_SECONDS)
			_familiar.fly(self, FarmsLayout.at(FOOT.lerp(PERCH, _way)), 0.0, "walk_up")
			if _way == 1.0:
				_begin(Stage.READY)
		Stage.READY:
			_familiar.fly(self, FarmsLayout.at(PERCH), 0.0, "idle_left")
			if _waits and RisingAir.carries(_seconds):
				_jump()
			elif not _words.is_saying():
				_words.say(HOW % Prompts.text(&"interact") if _falls < FALLS else _named(WAITS), world.player.position)
		Stage.FLYING:
			_way = minf(1.0, _way + delta / FLIGHT_SECONDS)
			var out := sin(PI * _way)
			var place := FarmsLayout.at(PERCH) + Vector2(-FAR[_good], -10) * out * ExplorationWorld.PIXEL
			if _good == GOOD_JUMPS - 1:
				# The last time it does not go back to the birds, but on to the player.
				place += (_familiar.beside_player() - FarmsLayout.at(PERCH)) * smoothstep(0.5, 1.0, _way)
			_familiar.fly(self, place, HIGH[_good] * sin(PI * pow(_way, 0.7)), "glide_left" if _way < 0.5 else "glide_right")
			if _way == 1.0:
				_land()
		Stage.FALLING:
			_fall(delta)


func _begin(stage: Stage) -> void:
	_stage = stage
	_way = 0.0


func _jump() -> void:
	_waits = false
	var is_carried := RisingAir.carries(_seconds)
	_begin(Stage.FLYING if is_carried else Stage.FALLING)
	_words.be_quiet()
	jumped.emit(is_carried)


## Head over ears down the slope, and up again on foot.
func _fall(delta: float) -> void:
	_way = minf(1.0, _way + delta / FALL_SECONDS)
	var start := PERCH + Vector2(-10, -4)
	if _way < 0.25:
		var hop := _way / 0.25
		_familiar.fly(self, FarmsLayout.at(PERCH.lerp(start, hop)), 7.0 * sin(PI * hop), "glide_left")
	else:
		var rolls := (_way - 0.25) / 0.75
		var side: String = ["left", "up", "right", "down"][int(rolls * 7.0) % 4]
		_familiar.fly(self, FarmsLayout.at(start.lerp(FOOT, minf(1.0, rolls * 1.3))), 0.0, "rest_" + side)
	if _way < 1.0:
		return
	_falls += 1
	_words.say(_named(TOO_EARLY if _falls < FALLS else BY_ITSELF), world.player.position, 3.5)
	_begin(Stage.CLIMBING)


func _land() -> void:
	_good += 1
	if _good < GOOD_JUMPS:
		_words.say(_named(CARRIED[_good - 1]), world.player.position, 3.0)
		_begin(Stage.READY)
		return
	_stage = Stage.DONE
	_familiar.call_back(self)
	session.world_state.set_fact(Familiar.GLIDE_FACT, true)
	session.journal.note_seen(SPECIES, "farms")
	session.journal.note_met(SPECIES, "taught")
	session.journal.note_watched(SPECIES)
	session.journal.note_hour(SPECIES, "soars")
	session.save()
	_are_leaving = true
	_words.be_quiet()
	dialogue.say(session.familiar.called(), Array(LEARNED).map(_named))


func _named(line: String) -> String:
	return line.replace("{name}", session.familiar.called())


## The gust runs up the slope, from the foot to the rails, and the blades bow before it.
func _draw_grass() -> void:
	for index in BLADES:
		var chance := hash(index * 7919)
		var at := SLOPE.position + Vector2(posmod(chance, int(SLOPE.size.x)), posmod(chance / 211, int(SLOPE.size.y)))
		var up := (SLOPE.end.y - at.y) / SLOPE.size.y
		var wind := RisingAir.gust(_seconds - 0.45 * up)
		var place := FarmsLayout.at(at)
		var pixel := float(ExplorationWorld.PIXEL)
		if wind < 0.35:
			_grass.draw_rect(Rect2(place, Vector2(1, 3) * pixel), STILL)
			continue
		# Bowed flat to the side, with its pale back up.
		var lean := 2 if wind > 0.75 else 1
		_grass.draw_rect(Rect2(place + Vector2(0, 2) * pixel, Vector2(1, 1) * pixel), BOWED_SHADE)
		_grass.draw_rect(Rect2(place + Vector2(1, 3 - lean) * pixel, Vector2(1 + lean, 1) * pixel), BOWED)
