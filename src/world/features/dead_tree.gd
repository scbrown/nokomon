extends HeavyFeature
## A dead tree in the south of the Hollow, half out of the earth. It leans over the only hole
## in the leaves. Once it lies, there is light in one place of the Hollow for good: moths
## rest there by day, and the seeds that a hoof has pressed into the ground begin to grow.

## Something rolls or gives way.
signal moved

## World fact: the day on which it fell, or 0.
const FELL := &"hollow_tree_fell"

## The middle of the lower edge of each picture. The roots stay where they are.
const PLACE := Vector2(2280, 930)
const LIES_AT := Vector2(2340, 936)
## The roots while it stands, and the trunk once it lies.
const BASE_MIDDLE := Vector2(-42, -18)
const BASE_RADII := Vector2(72, 24)
const TRUNK := Rect2(2208, 894, 252, 39)
## Before it goes over it creaks for so long.
const FALL_SECONDS := 0.7
const REACH := 126.0

const HOLE := Vector2(2358, 846)
## How far the light reaches. At night it is the moon.
const RADII: Dictionary[WorldClock.Part, float] = {
	WorldClock.Part.MORNING: 210.0, WorldClock.Part.EVENING: 168.0, WorldClock.Part.NIGHT: 126.0,
}
const LIGHT_SPEED := 130.0
## The moths on the trunk, by day, counted from the middle of its lower edge.
const MOTHS: Array[Vector2] = [Vector2(-24, -21), Vector2(84, -15)]
const SEEDLINGS: Array[Vector2] = [Vector2(2271, 837), Vector2(2319, 828), Vector2(2367, 837), Vector2(2415, 828), Vector2(2463, 837)]
## Days after which they have come up, and after which they are small trees.
const UP_AFTER := 1
const TALL_AFTER := 3

const LEANS: PackedStringArray = [
	"A dead tree leans over the Hollow. Half its roots are out of the earth, and still it does not fall.",
	"Its bare crown hangs in the only hole in the leaves, and old leaves have caught in it like a lid.",
]
const TOO_HEAVY := "{name} pushes once, looks up along the trunk, and does not push again."
const NOBODY_HOME := "{name} listens at every hole in it. Nobody lives there any more."
const FALLS: PackedStringArray = [
	"The tree goes over slowly, and then all at once. The lid of old leaves comes down with it.",
	"Light falls through the hole, for the first time in years. It stays when {name} walks away from it.",
]
const LIES: PackedStringArray = [
	"The trunk is warm where the light falls. The ground in front of it is full of seeds, pressed in deep, one stride apart.",
	"Whoever put them there had large hooves, and time. They have only been waiting for this.",
]
const GROWS: PackedStringArray = [
	"Five seedlings stand in the light, one stride apart. Nobody here has watered them.",
	"So that is what the seeds in the dark were for. Somebody with antlers has planned farther ahead than you.",
]
const TALL: PackedStringArray = [
	"The five of them reach up to your knee. In a hundred years somebody will walk through here without a lamp.",
]
const MOTHS_REST := "Moths sit on the trunk with folded wings and warm themselves. At night they are gone, and it smells of apples."

var _standing: Sprite2D
var _lying: Sprite2D
var _moths: Array[Sprite2D] = []
var _seedlings: Array[Sprite2D] = []
var _dark: WorldFeature
var _clods: Node2D
## Seconds since it began to fall, or -1.
var _falling := -1.0


func _init() -> void:
	thing = HeavyThing.new(PLACE, BASE_MIDDLE, BASE_RADII, Vector2.RIGHT)
	beside = Vector2(2145, 918)


func setup() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The view ends below, so the words go over the head, and there the mark hangs.
	_words.above = -174.0
	_dark = world.get_node("HollowDark")
	_standing = WorldArt.stand(self, WorldArt.generated("dead_tree_leans"), thing.sorted_place())
	_standing.offset.y += HeavyThing.SORTS_AT
	_lying = WorldArt.stand(self, WorldArt.generated("dead_tree_lies"), LIES_AT)
	for place in MOTHS:
		# On the trunk, and drawn after it.
		var moth := WorldArt.stand(self, WorldArt.generated("gloamoth_idle_1"), LIES_AT + Vector2(place.x, 1))
		moth.offset.y += place.y / ExplorationWorld.PIXEL
		_moths.append(moth)
	for place in SEEDLINGS:
		_seedlings.append(WorldArt.stand(self, WorldArt.generated("seedling_0"), place))
	_clods = Node2D.new()
	_clods.z_index = 2
	_clods.draw.connect(_draw_clods)
	add_child(_clods)
	begin()
	session.clock.turned.connect(_show)
	_show()
	if is_moved():
		_dark.gap_radius = RADII[session.clock.part()]


func is_moved() -> bool:
	return _day_it_fell() > 0


func _day_it_fell() -> int:
	return session.world_state.get_fact(FELL, 0)


## 0 for nothing, 1 for seedlings, 2 for small trees.
func growth() -> int:
	if not is_moved():
		return 0
	var days := session.clock.day - _day_it_fell()
	return 2 if days >= TALL_AFTER else int(days >= UP_AFTER)


func blocks(position_value: Vector2) -> bool:
	return TRUNK.has_point(position_value) if is_moved() else thing.blocks(position_value)


func mark_over(player_position: Vector2) -> Vector2:
	if _busy or _falling >= 0.0:
		return NOBODY
	if not is_moved():
		return thing.place + Vector2(-42, -90) if player_position.distance_to(thing.place + BASE_MIDDLE) <= REACH else NOBODY
	return WorldArt.over_height(LIES_AT, 26) if TRUNK.grow(66.0).has_point(player_position) else NOBODY


func interact(player_position: Vector2) -> bool:
	if mark_over(player_position) == NOBODY:
		return false
	tell("The dead tree", _lines())
	return true


func _lines() -> PackedStringArray:
	if not is_moved():
		var lines := LEANS.duplicate()
		lines.append(NOBODY_HOME if session.familiar.moves_things() else TOO_HEAVY)
		return lines
	var after: PackedStringArray = [LIES, GROWS, TALL][growth()].duplicate()
	if session.clock.part() == WorldClock.Part.MORNING:
		after.append(MOTHS_REST)
	return after


func rock(pixels: int) -> void:
	_standing.offset.x = -_standing.texture.get_width() / 2 + pixels


func give_way() -> void:
	# Before anything is seen, so that closing the game in the middle loses nothing.
	session.world_state.set_fact(FELL, session.clock.day)
	session.save()
	_busy = true
	_falling = 0.0
	moved.emit()


func _physics_process(delta: float) -> void:
	super(delta)
	if _falling >= 0.0:
		_fall(delta)
	elif is_moved():
		_dark.gap_radius = move_toward(_dark.gap_radius, RADII[session.clock.part()], LIGHT_SPEED * delta)


func _fall(delta: float) -> void:
	var before := _falling
	_falling += delta
	if before < FALL_SECONDS:
		rock(1 + int(_falling * 6.0))
		if _falling >= FALL_SECONDS:
			_show()
	_dark.gap_radius = move_toward(_dark.gap_radius, RADII[session.clock.part()] * float(_falling >= FALL_SECONDS), LIGHT_SPEED * delta)
	_clods.queue_redraw()
	if _falling >= FALL_SECONDS + 1.4:
		_falling = -1.0
		_clods.queue_redraw()
		tell("", FALLS)


func _show() -> void:
	var lies := is_moved() and (_falling < 0.0 or _falling >= FALL_SECONDS)
	_standing.visible = not lies
	_lying.visible = lies
	_dark.gap = HOLE
	for moth in _moths:
		moth.visible = lies and _falling < 0.0 and session.clock.part() == WorldClock.Part.MORNING
	for index in _seedlings.size():
		_seedlings[index].visible = growth() > 0
		var picture := WorldArt.generated("seedling_%d" % maxi(0, growth() - 1))
		_seedlings[index].texture = picture
		_seedlings[index].offset = Vector2(-(picture.get_width() / 2), -picture.get_height())


func _draw_clods() -> void:
	if _falling >= 0.0:
		WorldArt.draw_clods(_clods, PLACE + Vector2(-48, -9), -1.0, _falling)
		if _falling >= FALL_SECONDS:
			WorldArt.draw_clods(_clods, LIES_AT + Vector2(90, -12), 1.0, _falling - FALL_SECONDS)
