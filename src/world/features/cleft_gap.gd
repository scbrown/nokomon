extends GapFeature
## A cleft in the north of the Hollow, and behind it a ledge twice as high as a person. A
## line can only get up there when the air rises. By day the cleft draws the cold air in, and
## the leaves with it. From the evening until the morning it breathes out what the ground has
## kept of the warmth, and glowing spores rise from it, which one can see from the path.
##
## On the ledge lies a stone with the old ways as the birds see them. Back it is one jump
## down in the south, or the same way over the line: down there the air is not needed.

const OVER := &"glided_cleft"
## World fact.
const STONE_READ := &"birds_map_read"
const CORNER := Vector2(2178, 0)
## The cleft and the foot of the ledge, with room for the shoulders.
const CLEFT: Array[Rect2] = [Rect2(2175, 0, 147, 141), Rect2(2190, 141, 126, 45), Rect2(2202, 186, 60, 36)]
const FACE := Rect2(2298, 126, 246, 75)
const STONE := Vector2(2463, 78)
const STONE_REACH := 63.0
const MOTES := 26
## So many more come out at the narrow end and drift south, where they are seen from the path.
const DRIFTING := 16
const NARROW_END := Vector2(2229, 198)
const LEAVES := 7
const STEPS_PER_SECOND := 12.0
## The mouth of the cleft, where the air goes in or out.
const MOUTH := Rect2(2205, 24, 84, 126)
const GLOW: Array[Color] = [Color("#ffd16a"), Color("#edbd60"), Color("#f3e6bd")]
const LEAF: Array[Color] = [Color("#b77942"), Color("#7f4b2d")]
## Over the shade of the Hollow: they are a light of their own.
const GLOW_Z := 4

const NO_AIR := "The air goes down here, not up. {name} feels it, turns round and stands where it stood."
const STONE_LINES: PackedStringArray = [
	"Pale grooves run over the stone and into each other. Only when you stand up straight do you see what they are.",
	"It is the valley from above: the farms, the den, the pond, this wood. One groove runs through all of them.",
	"So the old way was never in pieces. One only had to be high enough. In the corner somebody has cut a small wing.",
]
const STONE_AGAIN: PackedStringArray = ["The farms, the den, the pond, this wood, and one groove through all of them."]

var _air: Node2D
var _seconds := 0.0
var _step := 0


func _init() -> void:
	fact = OVER
	rods = [Vector2(2160, 150), Vector2(2343, 90)]
	stands = [Vector2(2133, 156), Vector2(2370, 99)]
	edges = [Vector2(2175, 147), Vector2(2328, 90)]
	waits = [Vector2(2106, 141), Vector2(2394, 84)]
	# The ledge is close to the end of the view.
	height = 12.0
	ledge = Rect2(2322, 0, 222, 126)
	drop_to = 210.0
	rod_lines = [
		"The last of the red and white rods. Its other half stands on a ledge across the cleft, twice as high as you are.",
		"The rock is wet and as smooth as glass. {name} looks up at the ledge, and spreads its ears a little.",
	]
	arrival_lines = [
		"The warm air from below still pulls at your coat. Nobody has been up here for a long time.",
		"Back it is one jump down over the edge in the south. Up again it is not.",
	]


func setup() -> void:
	# The ground of the Hollow has no height of its own, so this lies just over its upper edge.
	WorldArt.lay(self, WorldArt.generated("hollow_cleft"), CORNER + Vector2(0, 1)).offset.y = 0.0
	WorldArt.stand(self, WorldArt.generated("birds_map_stone"), STONE)
	_air = Node2D.new()
	_air.z_index = GLOW_Z
	_air.draw.connect(_draw_air)
	add_child(_air)
	begin()


func carries(side: int) -> bool:
	return side == 1 or RisingAir.rises_from_the_cleft(session.clock)


func why_not() -> String:
	return NO_AIR


func blocks(position_value: Vector2) -> bool:
	return FACE.has_point(position_value) or CLEFT.any(func(part: Rect2) -> bool: return part.has_point(position_value))


## A game from before the cleft may have been closed where the rock is now. Whoever stands in
## it could leave it on any side, also behind the roots, so they go on below the ledge.
func wakes_at(place: Vector2) -> Vector2:
	if not blocks(place):
		return place
	return Vector2(clampf(place.x, ledge.position.x + 9.0, ledge.end.x - 9.0), drop_to)


func mark_over(player_position: Vector2) -> Vector2:
	if _is_at_stone(player_position):
		return WorldArt.over_height(STONE, 16)
	return super(player_position)


func interact(player_position: Vector2) -> bool:
	if not _is_at_stone(player_position):
		return super(player_position)
	var is_first: bool = not session.world_state.get_fact(STONE_READ)
	if is_first:
		session.world_state.set_fact(STONE_READ, true)
		session.save()
	tell(STONE_LINES if is_first else STONE_AGAIN)
	return true


func _is_at_stone(place: Vector2) -> bool:
	return is_ready() and ledge.has_point(place) and place.distance_to(STONE) <= STONE_REACH


func _process(delta: float) -> void:
	if not WorldArt.is_near_view(self, MOUTH.get_center(), 200.0):
		return
	_seconds += delta
	if int(_seconds * STEPS_PER_SECOND) != _step:
		_step = int(_seconds * STEPS_PER_SECOND)
		_air.queue_redraw()


func _draw_air() -> void:
	var pixel := float(PIXEL)
	var seconds := _step / STEPS_PER_SECOND
	if RisingAir.rises_from_the_cleft(session.clock):
		for index in MOTES:
			var life := fposmod(seconds * (0.16 + 0.05 * (index % 4)) + index * 0.618, 1.0)
			var place := MOUTH.position + Vector2(fposmod(index * 0.382, 1.0), fposmod(index * 0.237, 1.0)) * MOUTH.size
			place += Vector2(sin(life * 6.0 + index) * 12.0, -150.0 * life)
			var size := 2 if index % 5 == 0 and life < 0.6 else 1
			_air.draw_rect(Rect2(place.snappedf(pixel), Vector2.ONE * pixel * size), Color(GLOW[index % GLOW.size()], minf(1.0, 3.0 * (1.0 - life))))
		for index in DRIFTING:
			var life := fposmod(seconds * (0.07 + 0.02 * (index % 3)) + index * 0.618, 1.0)
			var goal := NARROW_END + Vector2(fposmod(index * 0.382, 1.0) * 260.0 - 170.0, 70.0 + fposmod(index * 0.471, 1.0) * 130.0)
			var place := NARROW_END.lerp(goal, life) + Vector2(sin(life * 7.0 + index) * 15.0, -24.0 * sin(PI * life))
			var size := 2 if index % 3 == 0 and life < 0.7 else 1
			_air.draw_rect(Rect2(place.snappedf(pixel), Vector2.ONE * pixel * size), Color(GLOW[index % GLOW.size()], minf(1.0, 3.0 * (1.0 - life))))
		return
	# A leaf comes from the side, circles once and is gone.
	for index in LEAVES:
		var life := fposmod(seconds * 0.17 + index * 0.618, 1.0)
		var goal := MOUTH.position + Vector2(fposmod(index * 0.382, 1.0), fposmod(index * 0.471, 1.0)) * MOUTH.size
		var from := goal + Vector2(-150.0 if index % 3 != 0 else 120.0, -42.0 + 13.0 * index)
		var place := from.lerp(goal, sqrt(life)) + Vector2(0, sin(life * 9.0) * 9.0)
		var size := Vector2(2, 1) if int(seconds * 4.0 + index) % 2 == 0 else Vector2(1, 2)
		_air.draw_rect(Rect2(place.snappedf(pixel), size * pixel), Color(LEAF[index % LEAF.size()], minf(1.0, 4.0 * (1.0 - life))))
