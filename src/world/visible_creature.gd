class_name VisibleCreature
extends Area2D

## Where the feet are, below the creature's position.
const GROUND := 24.0
## Source pixels; taller sprites are not drawn on the game's pixel grid.
const LARGEST_PIXEL_ART := 64
## Seconds between two hops of a walking creature.
const HOP_SECONDS := 0.3
const SHIVER_SECONDS := 0.1
## Whoever sits in the rain shivers for a moment, and again after so long.
const SHIVER_AGAIN := 1.8
const SHIVERING := 0.3
## Asleep it is drawn like this, if there is such a picture of its kind.
const ASLEEP := "%s_asleep"
## Opacity that comes or goes in a second.
const FADE_SPEED := 4.0
const SHADOW := Color(0.02, 0.05, 0.04, 0.48)
## Between the sign and the top of the creature, in source pixels.
const SIGN_GAP := 3
## Over what it stands on, and under the light of the evening and the night.
const UP_Z := 1
## The room that a sign takes, in source pixels.
const SIGN_HEIGHT := 9
## Whoever is fainter than this cannot be met.
const CLEAR := 0.4
## The wild ones, wherever they come from, are in this group.
const WILD := &"wild_creatures"

signal approached(creature_name: String, behavior: String)

@export var creature_name := "Mossling"
@export_enum("curious", "wary", "aggressive") var behavior := "curious"
@export var affinity_color := Color("#71a45b")
@export var creature_texture: Texture2D
## Worn cosmetics: attachment point -> accessory item id. Only the player's own
## friends wear any, see ClinicGuest. A wild creature wears nothing.
var cosmetics: Dictionary = {}
var spawn: SpawnDefinition
## For the next encounter with it.
var level := 1
## It has climbed something solid, and is seen in front of it.
var is_up := false:
	set(value):
		is_up = value
		z_index = UP_Z if value else 0
## Nobody can win it over. When it comes to the player it wants to know who is stronger, and
## shows that instead of a heart.
var wants_battle := false
## Null for a creature that a world feature moves.
var behavior_rules: CreatureBehavior
## Hidden, until WildCreatures brings it back.
var is_away := false
var away_seconds := 0.0
## How long it is tired once it is back.
var _tired_seconds := 0.0
## Whoever is out of sight goes on as ever, but is not moved on the canvas: that
## would draw the whole window anew.
var is_in_sight := true:
	set(value):
		if value == is_in_sight:
			return
		_feet = feet()
		is_in_sight = value
		if value:
			position = _feet - Vector2(0, GROUND)
			queue_redraw()
## Where it really is while it is out of sight.
var _feet: Vector2
var _sign: CreatureSign
## All creatures are drawn facing left.
var _faces_right := false
var _walked_seconds := 0.0
## How the picture is moved now, in source pixels: all of it, and its upper half.
var _shift := Vector2i.ZERO
var _lean := 0
var _player_nearby := false
var _awake_texture: Texture2D
## What follows from the texture alone, and the texture for which it was worked out.
var _measured: Texture2D
var _used: Rect2i
var _resting: Rect2
var _highest := -GROUND


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_sign = CreatureSign.new()
	# Over the light of the evening and the night.
	_sign.z_index = 2
	add_child(_sign)
	add_to_group(SeeThrough.SEEN)


## `from` is where the player stands, or a place a little ahead of them.
func interact(from := Vector2.INF) -> bool:
	if not is_in_reach(from):
		return false
	start_encounter()
	return true


## Whether somebody who stands here can meet it by hand now.
func is_in_reach(from := Vector2.INF) -> bool:
	var is_near := _player_nearby or (monitoring and feet().distance_to(from) <= WildCreatures.TOUCH_RADIUS)
	if not is_near or is_away or self_modulate.a < CLEAR or not is_visible_in_tree():
		return false
	return behavior_rules == null or behavior_rules.can_be_met()


## It has come over by itself and waits, with a heart over its head if it could be a friend.
func waits_for_player() -> bool:
	return behavior_rules != null and behavior_rules.state == CreatureBehavior.State.WAIT


## It has battled a moment ago. It can be seen, but not battled.
func is_tired() -> bool:
	return behavior_rules != null and behavior_rules.tired_seconds > 0.0


## It is tired, or will be when it is seen again. One that only ran away is not.
func is_resting() -> bool:
	return is_tired() or (is_away and _tired_seconds > 0.0)


## Whether the player could find it and battle it now.
func can_battle() -> bool:
	return not is_away and not is_tired()


## The place for a mark: over its head, and over the sign that hangs there.
func mark_place() -> Vector2:
	var gap := SIGN_GAP + (SIGN_HEIGHT if _sign.is_shown() else 0)
	return global_position + Vector2(0, _top() * scale.y - gap * ExplorationWorld.PIXEL)


## Where its picture is in the world.
func body() -> Rect2:
	if creature_texture == null:
		return Rect2(global_position - Vector2.ONE * GROUND, Vector2.ONE * GROUND * 2)
	var used := Rect2(_used_rect())
	return global_transform * Rect2(texture_rect().position + used.position * _pixel_scale(), used.size * _pixel_scale())


## From places around its position to the pixels of its texture, as it is turned now. The
## one pixel by which it hops, leans or shivers is left out.
func to_picture() -> Transform2D:
	var size := Vector2.ONE * _pixel_scale()
	var drawn := Transform2D(0.0, size, 0.0, texture_rect().position)
	if _faces_right:
		drawn = Transform2D(0.0, Vector2(-1, 1), 0.0, Vector2.ZERO) * drawn
	return drawn.affine_inverse()


func _top() -> float:
	if creature_texture == null:
		return -GROUND
	_measure()
	return _highest


func start_encounter() -> void:
	approached.emit(creature_name, behavior)


func feet() -> Vector2:
	return position + Vector2(0, GROUND) if is_in_sight else _feet


## Go to `to` and show what the creature is doing.
func move_feet(to: Vector2, player_place: Vector2, delta: float) -> void:
	var step := to - feet()
	if not is_in_sight:
		_feet = to
	elif step != Vector2.ZERO:
		position = to - Vector2(0, GROUND)
	var is_walking := step.length() > 1.0 * delta
	var state := behavior_rules.state
	# It looks where it goes, or at the player who has its attention.
	var look := step.x if is_walking else player_place.x - to.x
	var has_attention := state not in [
		CreatureBehavior.State.WANDER, CreatureBehavior.State.REST, CreatureBehavior.State.SLEEP,
		CreatureBehavior.State.ON_ITS_WAY,
	]
	var faces_right := _faces_right
	if (is_walking or has_attention) and absf(look) > 1.0 * delta:
		faces_right = look > 0.0
	_walked_seconds = _walked_seconds + delta if is_walking else 0.0
	var shift := Vector2i.ZERO
	if fmod(_walked_seconds, HOP_SECONDS) > HOP_SECONDS / 2:
		shift.y = -1
	if _shivers(state) and fmod(behavior_rules.seconds, SHIVER_SECONDS) > SHIVER_SECONDS / 2:
		shift.x = 1
	_show_asleep(state == CreatureBehavior.State.SLEEP)
	_pose(faces_right, shift, 1 if is_walking else 0)
	self_modulate.a = move_toward(self_modulate.a, behavior_rules.opacity(), FADE_SPEED * delta)
	var over_it := _top() - SIGN_GAP * ExplorationWorld.PIXEL
	if _sign.position.y != over_it:
		_sign.position.y = over_it
	_sign.show_state(state, behavior_rules.seconds, wants_battle)


## Lean over to something, and back again. For a creature that stands still.
func nod(down: bool) -> void:
	_pose(_faces_right, Vector2i(0, 1) if down else Vector2i.ZERO, 1 if down else 0)


## Turn to one side. For a creature that stands still.
func look_to(right: bool) -> void:
	_pose(right, _shift, _lean)


func _shivers(state: CreatureBehavior.State) -> bool:
	if not Settings.shaking_and_flashes:
		return false
	var is_cold := state == CreatureBehavior.State.SHELTER and fmod(behavior_rules.seconds, SHIVER_AGAIN) < SHIVERING
	return state == CreatureBehavior.State.WARN or is_cold


func _show_asleep(is_asleep: bool) -> void:
	if is_asleep == (_awake_texture != null):
		return
	if is_asleep:
		var picture := WorldArt.GENERATED % (ASLEEP % creature_id())
		_awake_texture = creature_texture
		if ResourceLoader.exists(picture):
			creature_texture = load(picture)
	else:
		creature_texture = _awake_texture
		_awake_texture = null
	queue_redraw()


## One step of going away for the night, or with the rain. True once it is gone.
func fade_out(delta: float) -> bool:
	self_modulate.a = move_toward(self_modulate.a, 0.0, delta)
	return self_modulate.a == 0.0


## Disappear, at the earliest for so long, and be tired for a while after that.
func leave(for_seconds: float, then_tired := 0.0) -> void:
	is_away = true
	away_seconds = for_seconds
	_tired_seconds = then_tired
	hide()


## Fade in at the place where it belongs.
func come_back() -> void:
	is_away = false
	is_in_sight = true
	is_up = false
	position = spawn.position
	self_modulate.a = 0.0
	if behavior_rules != null:
		behavior_rules.reset()
		behavior_rules.tired_seconds = _tired_seconds
	show()


func _pose(faces_right: bool, shift: Vector2i, lean: int) -> void:
	if faces_right != _faces_right or shift != _shift or lean != _lean:
		_faces_right = faces_right
		_shift = shift
		_lean = lean
		if is_in_sight:
			queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if body is PlayerController:
		_player_nearby = true


func _on_body_exited(body: Node2D) -> void:
	if body is PlayerController:
		_player_nearby = false


func _draw() -> void:
	var half_width := 24.0
	if creature_texture != null:
		half_width = _used_rect().size.x * _pixel_scale() * 0.4
	for row in shadow_rows(Vector2(0, GROUND - 3), Vector2i(roundi(half_width / ExplorationWorld.PIXEL), 4)):
		draw_rect(row, SHADOW)
	if creature_texture != null:
		_draw_picture()
		return
	draw_circle(Vector2.ZERO, 22.0, Color("#172422"))
	draw_circle(Vector2(0, 2), 18.0, affinity_color)
	draw_circle(Vector2(-14, -12), 9.0, affinity_color.lightened(0.12))
	draw_circle(Vector2(14, -12), 9.0, affinity_color.lightened(0.12))
	draw_circle(Vector2(-6, -1), 3.0, Color("#f3e6bd"))
	draw_circle(Vector2(6, -1), 3.0, Color("#f3e6bd"))
	draw_circle(Vector2(-6, -1), 1.5, Color("#172422"))
	draw_circle(Vector2(6, -1), 1.5, Color("#172422"))


## A walking creature leans: its upper half is ahead of its feet.
func _draw_picture() -> void:
	if _faces_right:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	var rect := texture_rect()
	rect.position += Vector2(_shift * ExplorationWorld.PIXEL)
	var ahead := Vector2(-_lean * ExplorationWorld.PIXEL, 0)
	var size := creature_texture.get_size()
	var waist := floorf(_used_rect().get_center().y)
	var height := waist * _pixel_scale()
	draw_texture_rect_region(
		creature_texture, Rect2(rect.position + ahead, Vector2(rect.size.x, height)), Rect2(0, 0, size.x, waist)
	)
	draw_texture_rect_region(
		creature_texture,
		Rect2(rect.position + Vector2(0, height), Vector2(rect.size.x, rect.size.y - height)),
		Rect2(0, waist, size.x, size.y - waist)
	)
	AttachmentPoints.draw_cosmetics(self, rect, size, creature_id(), &"idle", 0, cosmetics, ahead, waist, cosmetic_pixel())


## The rows of an ellipse in whole source pixels, like all the art. `pixel` is the
## size of one of them.
static func shadow_rows(center: Vector2, radii: Vector2i, pixel := ExplorationWorld.PIXEL) -> Array[Rect2]:
	var rows: Array[Rect2] = []
	for row in range(-radii.y, radii.y):
		var half := roundi(radii.x * sqrt(1.0 - pow((row + 0.5) / radii.y, 2)))
		rows.append(Rect2(center + Vector2(-half, row) * pixel, Vector2(2 * half, 1) * pixel))
	return rows


func creature_id() -> StringName:
	return StringName(creature_name.to_lower())


## Where the resting texture is drawn: its lowest pixels stand on the shadow.
func texture_rect() -> Rect2:
	if creature_texture == null:
		return Rect2()
	_measure()
	return _resting


## Where its picture is in the world.
func picture_rect() -> Rect2:
	var rect := texture_rect()
	return Rect2(feet() - Vector2(0, GROUND) + rect.position, rect.size)


## The player-authored sprites have a finer grain and are already large.
func _pixel_scale() -> int:
	return ExplorationWorld.PIXEL if creature_texture.get_height() <= LARGEST_PIXEL_ART else 1


## Cosmetics have the pixels of the world, on the finer sprites too. 0 is the creature's own.
func cosmetic_pixel() -> float:
	return 0.0 if _pixel_scale() == ExplorationWorld.PIXEL else ExplorationWorld.PIXEL / scale.x


func _used_rect() -> Rect2i:
	_measure()
	return _used


func _measure() -> void:
	if _measured == creature_texture:
		return
	_measured = creature_texture
	_used = creature_texture.get_image().get_used_rect()
	var size := creature_texture.get_size() * _pixel_scale()
	_resting = Rect2(Vector2(-size.x * 0.5, GROUND - _used.end.y * _pixel_scale()).round(), size)
	_highest = _resting.position.y + _used.position.y * _pixel_scale()


func set_cosmetics(worn: Dictionary) -> void:
	cosmetics = worn.duplicate()
	queue_redraw()
