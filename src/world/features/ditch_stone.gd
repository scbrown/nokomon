extends HeavyFeature
## A stone that has slid into the ditch at the farms, below the slag heap. Above it the water stands, and below it
## there is only cracked mud. Once it is out, the water runs down past the barley, and the
## frogs come back. The farmer has something to say about it, see farm_folk.gd.

## Something rolls or gives way.
signal moved

## World fact.
const OPEN := &"farms_ditch_open"

## From the corner of the farms, in source pixels: the middle of its lower edge in the ditch
## and on the bank afterwards.
const IN_DITCH := Vector2(720, 726)
const ON_BANK := Vector2(750, 728)
const BASE_MIDDLE := Vector2(0, -27)
const BASE_RADII := Vector2(60, 30)
## The bed below it, over the water that is drawn there: its corner, and how long it is.
const DRY_CORNER := Vector2(713, 720)
const DRY_LENGTH := 103
const ROLL_SECONDS := 0.9
const RUN_SECONDS := 2.4
const REACH := 90.0
const FROGS: Array[Vector2] = [Vector2(703, 752), Vector2(738, 772), Vector2(702, 794), Vector2(739, 814)]
## They jump in when somebody walks up to them, and come out again when it is quiet.
const FROG_FLEES := 84.0
const FROG_AWAY := 4.0
const CROAK_SECONDS := 0.9

const LIES_IN_IT: PackedStringArray = [
	"A stone as big as a calf has slid off the bank into the ditch, and sits there like a cork.",
	"Above it the water stands up to the brim. Below it there is mud with cracks in it, all the way down past the barley.",
]
const TOO_HEAVY := "{name} pushes, slips, and sits in the ditch. The stone has not noticed."
const RUNS: PackedStringArray = [
	"The stone rolls up onto the bank. For a moment nothing happens. Then the water remembers the way.",
	"{name} runs along beside its first wave to the end of the ditch, and is there a little sooner.",
]
const ON_THE_BANK: PackedStringArray = [
	"The stone lies on the bank, and one side of it is still dark. The ditch runs behind it as if there had never been anything.",
]

var _stone: Sprite2D
var _dry: Array[Sprite2D] = []
var _frogs: Array[Sprite2D] = []
var _away: Array[float] = []
var _seconds := 0.0
## Seconds since it began to roll, or -1.
var _rolling := -1.0


func _init() -> void:
	thing = HeavyThing.new(FarmsLayout.at(IN_DITCH), BASE_MIDDLE, BASE_RADII, Vector2.RIGHT)
	beside = FarmsLayout.at(Vector2(690, 717))


func setup() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var bed := WorldArt.generated("ditch_dry")
	for down in range(0, DRY_LENGTH, bed.get_height()):
		var piece := WorldArt.lay(self, bed, FarmsLayout.at(DRY_CORNER + Vector2(0, down)))
		piece.region_enabled = true
		_dry.append(piece)
	_stone = WorldArt.stand(self, WorldArt.generated("ditch_stone"), thing.sorted_place())
	_stone.offset.y += HeavyThing.SORTS_AT
	for place in FROGS:
		_frogs.append(WorldArt.stand(self, WorldArt.generated("frog_0"), FarmsLayout.at(place)))
		_away.append(0.0)
	begin()
	_show()


func is_moved() -> bool:
	return session.world_state.get_fact(OPEN)


## The ditch itself is as solid as before.
func blocks(position_value: Vector2) -> bool:
	return thing.blocks(position_value)


func mark_over(player_position: Vector2) -> Vector2:
	if _busy or _rolling >= 0.0 or player_position.distance_to(thing.place + BASE_MIDDLE) > REACH:
		return NOBODY
	return WorldArt.over_height(thing.place, 26)


func interact(player_position: Vector2) -> bool:
	if mark_over(player_position) == NOBODY:
		return false
	var lines := ON_THE_BANK
	if not is_moved():
		lines = LIES_IN_IT.duplicate()
		if not session.familiar.moves_things():
			lines.append(TOO_HEAVY)
	tell("The ditch", lines)
	return true


func rock(pixels: int) -> void:
	_stone.offset.x = -_stone.texture.get_width() / 2 + pixels


func give_way() -> void:
	# Before anything is seen, so that closing the game in the middle loses nothing.
	session.world_state.set_fact(OPEN, true)
	session.save()
	_busy = true
	_rolling = 0.0
	moved.emit()


func _physics_process(delta: float) -> void:
	super(delta)
	if _rolling >= 0.0:
		_roll(delta)
	elif is_moved() and ExplorationWorld.is_at_farms(world.player.position):
		_seconds += delta
		_move_frogs(delta)


func _roll(delta: float) -> void:
	_rolling += delta
	var way := minf(_rolling / ROLL_SECONDS, 1.0)
	thing.place = FarmsLayout.at(IN_DITCH.lerp(ON_BANK, way).round())
	_stone.position = thing.sorted_place()
	_show_water(DRY_LENGTH * clampf((_rolling - ROLL_SECONDS) / RUN_SECONDS, 0.0, 1.0))
	if _rolling >= ROLL_SECONDS + RUN_SECONDS:
		_rolling = -1.0
		_show()
		tell("", RUNS)


## The water has run down so far, in source pixels.
func _show_water(run: float) -> void:
	for index in _dry.size():
		var height := _dry[index].texture.get_height()
		var top := index * height
		var from := clampi(int(run) - top, 0, height)
		var to := mini(height, DRY_LENGTH - top)
		_dry[index].visible = from < to
		_dry[index].region_rect = Rect2(0, from, _dry[index].texture.get_width(), maxi(0, to - from))
		_dry[index].position = FarmsLayout.at(DRY_CORNER + Vector2(0, top + from))


func _show() -> void:
	thing.place = FarmsLayout.at(ON_BANK if is_moved() else IN_DITCH)
	_stone.position = thing.sorted_place()
	_show_water(DRY_LENGTH if is_moved() else 0)
	for frog in _frogs:
		frog.visible = is_moved()


func _move_frogs(delta: float) -> void:
	var player := world.player
	for index in _frogs.size():
		var frog := _frogs[index]
		var is_near := player.position.distance_to(frog.position) < FROG_FLEES
		if is_near and player.velocity != Vector2.ZERO:
			_away[index] = FROG_AWAY
		elif not is_near or player.velocity == Vector2.ZERO:
			_away[index] = maxf(0.0, _away[index] - delta)
		frog.visible = _away[index] == 0.0
		# From the evening on they have a lot to say, one after the other.
		var croaks := session.clock.is_lamp_time() and int(_seconds / CROAK_SECONDS + index * 1.7) % 4 == 0
		var picture := WorldArt.generated("frog_%d" % int(croaks))
		if frog.texture != picture:
			frog.texture = picture
