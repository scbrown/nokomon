extends WorldFeature
## Brackenewt's pool in Fernwood, choked by three snags. Nobody battles here:
## whoever stands still can watch the newt and work the snags loose, one after
## the other. When the water runs free again, the newt joins the player.

## World facts. The first is the one Brackenewt's RecruitmentCondition names.
const SNAGS_CLEARED := &"pool_snags_cleared"
const JOINED := &"brackenewt_joined"

const SPECIES := &"brackenewt"
const NAME_IDEAS: PackedStringArray = ["Brackenewt", "Reed", "Puddle", "Another name"]

## The upper left corner of the pool. Every place below is counted from here, in
## world units.
const ORIGIN := Vector2(1518, 537)
const SHEET := 96
const SIZE := SHEET * ExplorationWorld.PIXEL
## The player walks around this.
const BASIN := Rect2(12, 30, 264, 246)

## In the order they come loose: each one lies on the next. `place` is the upper
## left corner of the picture.
const SNAGS: Array[Dictionary] = [
	{"name": "brush", "texture": preload("res://assets/gen/snag_brush.png"), "place": Vector2(135, 195)},
	{"name": "log", "texture": preload("res://assets/gen/snag_log.png"), "place": Vector2(36, 174)},
	{"name": "stump", "texture": preload("res://assets/gen/snag_stump.png"), "place": Vector2(177, 111)},
]
const SCUM := preload("res://assets/gen/pool_scum.png")
## One patch goes with each of the first two snags.
const SCUM_PLACES: Array[Vector2] = [Vector2(150, 66), Vector2(60, 108)]
const CHOKED := preload("res://assets/gen/pool_low.png")
const FREE := preload("res://assets/gen/pool_full.png")
const REEDS_CHOKED := preload("res://assets/gen/reeds_choked.png")
const REEDS_GREEN := preload("res://assets/gen/reeds_green.png")
const REED_PLACES: Array[Vector2] = [Vector2(12, 3), Vector2(177, 6), Vector2(174, 150)]
const RIPPLE := Color("#5f9fb0")
const EYE := Color("#f3e6bd")
const PUPIL := Color("#172422")

## Where the newt's feet are after so many snags: in the far reeds, in the open
## water, by the near shore, and out on the bank.
const NEWT_PLACES: Array[Vector2] = [Vector2(90, 108), Vector2(126, 156), Vector2(186, 222), Vector2(321, 96)]

const SNAG_REACH := 93.0
const REED_REACH := 111.0
const NEWT_REACH := 96.0
## All that can be reached at the pool, with room to spare.
const AROUND := Rect2(ORIGIN - Vector2(150, 150), Vector2(700, 650))
## Moving faster than this, this near to the newt, sends it under water.
const QUICK := 120.0
const SHY_DISTANCE := 180.0
## Seconds of quiet before it comes up again.
const CALM_SECONDS := 1.5
## Seconds of standing still that a snag takes.
const WORK_SECONDS := 2.0
## How far a snag rises while it comes loose, in source pixels.
const LIFT := 4
## Source pixels around a cleared snag where the water runs free.
const FREED_RADIUS := 27.0

const OBSERVATIONS: Array[PackedStringArray] = [
	["Two gold eyes watch from the reeds. They follow your boots, not your hands.",
		"It looks at the brush by the near shore, then at the still water behind it."],
	["The newt drifts in the open now. When you stand still, so does it.",
		"It pushes at the log with its flat head. The log does not move."],
	["It floats close by and lets the new water run over its back.",
		"Only the stump is left. It looks at the stump, then at you."],
]
const HIDING: PackedStringArray = [
	"Rings spread on the water. Whatever sat here dived when you came so quickly.",
	"Perhaps it comes back if you stand still.",
]
const CLEARED: Array[PackedStringArray] = [
	["The brush comes away in your arms. Clear water wells up where it lay.",
		"The newt leaves the reeds to taste it."],
	["The log rolls free, and the clear water follows it along the shore.",
		"The newt swims a slow circle, nearer than before."],
	["The stump lets go. The spring underneath breathes out, and the whole pool turns blue."],
]
const COMES_OUT: PackedStringArray = [
	"The newt climbs out on the bank and sits down beside your boots.",
	"It looks at the pool, and at the path, and then it stays with you.",
]

var _snags: Array[Sprite2D] = []
var _reeds: Array[Sprite2D] = []
var _surface: ImageTexture
var _newt: VisibleCreature
var _hint := WorldWords.new()
## Seconds since the player last hurried near the newt.
var _calm := CALM_SECONDS
## The player has begun on the next snag, and has stood still for `_work` seconds.
var _working := false
var _work := 0.0
## While something is being told, the key does nothing else.
var _busy := false


func setup() -> void:
	# The water lies flat below everyone; snags and reeds are sorted by depth.
	position = ORIGIN
	marks_in = AROUND
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for snag in SNAGS:
		_snags.append(_stand(snag.texture, snag.place))
	for place in REED_PLACES:
		_reeds.append(_stand(REEDS_CHOKED, place))
	add_child(_hint)
	_newt = world.creature_named(ContentCatalog.creature(SPECIES).species_name)
	# It no longer notices the player by itself, so it never starts a battle.
	_newt.monitoring = false
	_newt.position = _newt_place()
	session.world_state.changed.connect(_on_fact_changed)
	_show_stage()


func mark_over(player_position: Vector2) -> Vector2:
	if _is_over() or _busy:
		return NOBODY
	var place := player_position - position
	var stage := _snags_cleared()
	if stage == SNAGS.size():
		return _newt.mark_place() if place.distance_to(NEWT_PLACES[stage]) <= NEWT_REACH else NOBODY
	var snag := _snag_near(place)
	if snag >= 0:
		return WorldArt.over(_snags[snag]) + Vector2(_snags[snag].texture.get_width() * ExplorationWorld.PIXEL / 2.0, 0)
	for reed in REED_PLACES:
		if place.distance_to(reed + Vector2(48, 48)) < REED_REACH:
			return position + reed + Vector2(48, -WorldArt.MARK_GAP)
	return NOBODY


## The snag in turn is what the pool asks for: it is at hand, before whatever stands on the
## bank, from wherever it can be reached.
func answers_from(player_position: Vector2, place: Vector2, mark: Vector2) -> Vector2:
	var stage := _snags_cleared()
	if stage < SNAGS.size() and not _busy and _snag_near(place - position) == stage:
		return player_position
	return super(player_position, place, mark)


func interact(player_position: Vector2) -> bool:
	if _is_over():
		return false
	if _busy:
		return true
	var place := player_position - position
	var stage := _snags_cleared()
	if stage == SNAGS.size():
		# The game was closed before the newt had joined.
		if place.distance_to(NEWT_PLACES[stage]) > NEWT_REACH:
			return false
		_tell_joining([])
		return true
	var snag := _snag_near(place)
	if snag == stage:
		_working = true
		_work = 0.0
		return true
	if snag > stage:
		_tell("The %s" % SNAGS[snag].name, ["It will not move. The %s lies across it." % SNAGS[snag - 1].name])
		return true
	if REED_PLACES.any(func(reed: Vector2) -> bool: return place.distance_to(reed + Vector2(48, 48)) < REED_REACH):
		_tell("The reeds", OBSERVATIONS[stage] if _newt.visible else HIDING)
		return true
	return false


func blocks(position_value: Vector2) -> bool:
	return BASIN.has_point(position_value - position)


func _physics_process(delta: float) -> void:
	_hint.pass_time(delta)
	if _newt == null or _is_over():
		return
	_watch_player(delta)
	_work_on_snag(delta)


## The newt dives from hurried steps and comes back when it is quiet.
func _watch_player(delta: float) -> void:
	var speed := world.player.velocity.length()
	var place := world.player.position - position
	var stage := _snags_cleared()
	# On the bank it has made up its mind and does not hide any more.
	if stage < SNAGS.size() and speed > QUICK and place.distance_to(NEWT_PLACES[stage]) < SHY_DISTANCE:
		_calm = 0.0
	else:
		_calm += delta
	var is_up := stage == SNAGS.size() or _calm >= CALM_SECONDS
	if _newt.visible != is_up:
		_newt.visible = is_up
		queue_redraw()


## A snag comes loose only while the player stands still.
func _work_on_snag(delta: float) -> void:
	if not _working:
		return
	var stage := _snags_cleared()
	var player := world.player
	if not player.velocity.is_zero_approx() or not player.input_enabled:
		# Steps before the work has begun do not count against the player.
		if _work > 0.0 or _snag_near(player.position - position) != stage:
			_stop_work()
			_show_hint("Too quick. It sinks back into the mud.", 2.0)
		return
	if _work == 0.0:
		_show_hint("Stand still. The mud lets go slowly...", WORK_SECONDS)
	_work += delta
	_lift_snag(stage, _work / WORK_SECONDS)
	if _work >= WORK_SECONDS:
		_stop_work()
		_clear_snag(stage)


func _stop_work() -> void:
	_working = false
	_work = 0.0
	_lift_snag(_snags_cleared(), 0.0)


func _clear_snag(index: int) -> void:
	session.world_state.set_fact(SNAGS_CLEARED, index + 1)
	session.save()
	_hint.be_quiet()
	_show_stage()
	_calm = CALM_SECONDS
	create_tween().tween_property(_newt, "position", _newt_place(), 0.8)
	if index + 1 == SNAGS.size():
		_tell_joining(CLEARED[index])
	else:
		_tell("The pool", CLEARED[index])


func _tell(speaker: String, lines: PackedStringArray) -> void:
	_busy = true
	await dialogue.say(speaker, lines)
	_busy = false


func _tell_joining(first_lines: PackedStringArray) -> void:
	_busy = true
	await dialogue.say("The pool", first_lines + COMES_OUT)
	var definition := ContentCatalog.creature(SPECIES)
	var picked := await dialogue.choose("Brackenewt wants to come along. What will you call it?", NAME_IDEAS)
	var given_name := NAME_IDEAS[picked]
	if picked == NAME_IDEAS.size() - 1:
		given_name = await dialogue.ask("What will you call it?", definition.species_name)
	var friend := CreatureInstance.new(definition, ContentCatalog.spawn(SPECIES).lowest_level, given_name)
	var in_party := session.add_friend(friend)
	session.world_state.set_fact(JOINED, true)
	_newt.hide()
	# This saves the EXP and the new friend together.
	await world.reward_friendship(friend)
	if in_party:
		await dialogue.say(friend.nickname, ["%s joins your party." % friend.nickname])
	else:
		await dialogue.say(friend.nickname, [
			"Your party is full, so %s goes ahead to the sanctuary behind the clinic." % friend.nickname
		])
	_busy = false


func _snags_cleared() -> int:
	return clampi(session.world_state.get_fact(SNAGS_CLEARED, 0), 0, SNAGS.size())


func _joined() -> bool:
	return session.world_state.get_fact(JOINED)


## Nothing is left to do here: the newt has joined, or the pool has dried out.
func _is_over() -> bool:
	return _joined() or _is_dry()


func _is_dry() -> bool:
	return WaterDecision.made(session.world_state) == WaterDecision.TOWN


## The pool is full once it is cleared, or once the spring runs into it.
func _is_full(stage: int) -> bool:
	return stage == SNAGS.size() or WaterDecision.made(session.world_state) == WaterDecision.POOL


func _on_fact_changed(key: StringName) -> void:
	if key == WaterDecision.FACT:
		_show_stage()


## The nearest snag that is still there and within reach, or -1.
## The snag in turn is reached from as far as the reeds, and before them; the others only
## from nearer.
func _snag_near(place: Vector2) -> int:
	var stage := _snags_cleared()
	if stage < SNAGS.size() and place.distance_to(_snag_middle(stage)) < REED_REACH:
		return stage
	var nearest := -1
	var distance := SNAG_REACH
	for index in range(stage, SNAGS.size()):
		var to_snag := place.distance_to(_snag_middle(index))
		if to_snag < distance:
			nearest = index
			distance = to_snag
	return nearest


func _snag_middle(index: int) -> Vector2:
	var snag_size: Vector2 = SNAGS[index].texture.get_size() * ExplorationWorld.PIXEL
	return SNAGS[index].place + snag_size / 2


func _newt_place() -> Vector2:
	return position + NEWT_PLACES[_snags_cleared()] - Vector2(0, VisibleCreature.GROUND)


func _show_stage() -> void:
	var stage := _snags_cleared()
	for index in _snags.size():
		_snags[index].visible = index >= stage
	for reeds in _reeds:
		reeds.texture = REEDS_GREEN if _is_full(stage) else REEDS_CHOKED
	_newt.visible = not _is_over()
	# The dry pool is drawn by the water decision.
	visible = not _is_dry()
	_surface = ImageTexture.create_from_image(_paint_surface(stage))
	queue_redraw()


## Free water around every cleared snag, and everywhere when the pool is full.
func _paint_surface(stage: int) -> Image:
	# Copies, because without a renderer a texture hands out its own image.
	var free: Image = FREE.get_image().duplicate()
	if _is_full(stage):
		return free
	var image: Image = CHOKED.get_image().duplicate()
	image.convert(Image.FORMAT_RGBA8)
	free.convert(Image.FORMAT_RGBA8)
	for y in SHEET:
		for x in SHEET:
			for index in stage:
				var middle: Vector2 = SNAGS[index].place / ExplorationWorld.PIXEL + SNAGS[index].texture.get_size() / 2
				if middle.distance_to(Vector2(x, y)) < FREED_RADIUS:
					image.set_pixel(x, y, free.get_pixel(x, y))
	return image


func _draw() -> void:
	draw_texture_rect(_surface, Rect2(0, 0, SIZE, SIZE), false)
	var stage := _snags_cleared()
	for index in range(SCUM_PLACES.size() if _is_full(stage) else stage, SCUM_PLACES.size()):
		draw_texture_rect(SCUM, Rect2(SCUM_PLACES[index], SCUM.get_size() * ExplorationWorld.PIXEL), false)
	if _newt != null and not _newt.visible and not _is_over():
		_draw_rings(NEWT_PLACES[stage])


## What is left of a newt that has dived: two eyes and a ring, in source pixels.
func _draw_rings(place: Vector2) -> void:
	for part: Array in [
		[Rect2(-6, -4, 12, 1), RIPPLE], [Rect2(-9, -3, 3, 1), RIPPLE], [Rect2(6, -3, 3, 1), RIPPLE],
		[Rect2(-9, 1, 3, 1), RIPPLE], [Rect2(6, 1, 3, 1), RIPPLE], [Rect2(-6, 2, 12, 1), RIPPLE],
		[Rect2(-4, -2, 2, 2), EYE], [Rect2(2, -2, 2, 2), EYE],
		[Rect2(-3, -1, 1, 1), PUPIL], [Rect2(2, -1, 1, 1), PUPIL],
	]:
		var area: Rect2 = part[0]
		draw_rect(Rect2(place + area.position * ExplorationWorld.PIXEL, area.size * ExplorationWorld.PIXEL), part[1])


## A picture that stands on its lower edge, so that it is sorted by it.
func _stand(texture: Texture2D, place: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.offset = Vector2(0, -texture.get_height())
	sprite.position = place + Vector2(0, texture.get_height() * ExplorationWorld.PIXEL)
	sprite.scale = Vector2.ONE * ExplorationWorld.PIXEL
	add_child(sprite)
	return sprite


func _lift_snag(index: int, part: float) -> void:
	if index < _snags.size():
		_snags[index].offset.y = -_snags[index].texture.get_height() - roundi(LIFT * part)


## Below the pool, as far as the view shows that.
func _show_hint(text: String, seconds: float) -> void:
	_hint.keep(text, global_position + Vector2(SIZE / 2.0, SIZE + 12), seconds)
