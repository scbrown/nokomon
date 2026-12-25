class_name BattleActor
extends Control
## A creature on the field and its simple motions. The node stands where the feet
## are. Each motion is added to a tween whose steps run side by side, so the screen
## decides how fast it goes and can leave it out.

## Pixels of the 1280 x 720 screen for one creature pixel.
const PIXEL := 4
## Interface pixels are drawn at 2x, so this is a creature pixel in the view.
const VIEW_SCALE := 2.0
const SHADOW := Vector2(-14, -5)
const EFFECT_FRAMES := 4
const EFFECT_SIZE := 32
const EFFECT_FRAME_SECONDS := 0.1
## These fly to the right, so against the player's creature they are mirrored.
const FLYING_EFFECTS: Array[String] = ["affinity_air", "affinity_beast", "affinity_dragon"]

## What a creature is tinted with for a moment when it is hit or healed.
const STRUCK := Color(1.45, 1.4, 1.3)
const HEALED := Color(0.9, 1.35, 1.0)
const SHINE_SECONDS := 0.3
## No second shine begins sooner than this after the first, however fast the
## events are played: light that flickers can harm people.
const SHINE_PAUSE := 0.5

## How well a hit works, on a second strip that lies under the first one.
const STRONG := "hit_strong"
const WEAK := "hit_weak"
const LANDING := "landing"
const IMPACT_FRAME_SECONDS := 0.07

## Every motion below, in seconds and in pixels of the view.
const DRAW_BACK_SECONDS := 0.12
const DRAW_BACK := 8.0
const DASH_SECONDS := 0.1
const DASH := 56.0
const RETURN_SECONDS := 0.2
## A strong hit holds everything still for this long.
const STOP_SECONDS := 0.1
const RECOIL_SECONDS := 0.3
const RECOIL: Dictionary[String, float] = {STRONG: 16.0, "": 8.0, WEAK: 3.0}
const HOP_SECONDS := 0.24
const HOP := 10.0
const LEAP_SECONDS := 0.2
const LAND_SECONDS := 0.16
const LEAVE_SECONDS := 0.3
const SINK_SECONDS := 0.45

var portrait := CreaturePortrait.new()
## How far the creature reaches up from its feet and to the sides.
var reach := Vector2.ZERO
## Screen pixels for one pixel of the view, see PixelView.battle_pixel().
var view_pixel := VIEW_SCALE:
	set(value):
		if value != view_pixel:
			view_pixel = value
			_measure()
## Whether it waits for what the other one does: "ready" or "waiting".
var stance := "ready"

var _shadow: TextureRect
var _effect: TextureRect
var _impact: TextureRect
## Both keep their own time. Whoever hurries through the events moves on without
## waiting for them, and they never flicker.
var _effect_tween: Tween
var _impact_tween: Tween
var _shine_tween: Tween
## The picture that decides how large the creature is.
var _drawn: Texture2D
var _definition: CreatureDefinition
var _species: StringName
## By species, see reach_behind(). Reading a picture back is slow, so it is done once.
static var _rightmost: Dictionary[StringName, float] = {}
## The part of it that is not empty. Reading a picture back is slow in a browser.
var _used: Rect2i
## Across the picture, the middle of what touches the ground, see ground_middle().
var _stands_at := 0
## Where the portrait stands, and how far it is from there now.
var _rest := Vector2.ZERO
var _offset := Vector2.ZERO
## Towards the other side.
var _forward: Vector2
## Creatures are drawn looking left, so the player's are mirrored with all they
## wear, to face the opponent.
var _is_mirrored: bool


func _init(side: int, feet: Vector2) -> void:
	position = feet
	mouse_filter = MOUSE_FILTER_IGNORE
	_is_mirrored = side == BattleState.PLAYER
	_forward = Vector2(1, -0.25) if _is_mirrored else Vector2(-1, 0.25)
	var zoom := PIXEL / VIEW_SCALE
	_shadow = BattleArt.picture(self, BattleArt.texture("creature_shadow"), SHADOW * zoom)
	_shadow.scale = Vector2.ONE * zoom
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(portrait)
	_impact = BattleArt.picture(self, AtlasTexture.new(), Vector2.ZERO)
	_impact.scale = Vector2.ONE * zoom
	# Its strips have frames of different sizes.
	_impact.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_impact.hide()
	_effect = BattleArt.picture(self, AtlasTexture.new(), Vector2.ZERO)
	_effect.scale = Vector2.ONE * zoom
	_effect.hide()
	hide()


## `is_ready` is how it stands in a battle, otherwise it rests as in the world.
func stand(creature: CreatureInstance, is_ready := true) -> void:
	_drawn = creature.definition.battle_texture
	_definition = creature.definition
	_species = creature.definition.id
	var image := _drawn.get_image()
	_used = image.get_used_rect()
	_stands_at = ground_middle(image, _used)
	_offset = Vector2.ZERO
	portrait.display(creature.definition, creature.cosmetics)
	portrait.pace = OpponentChoice.temper_of(creature).idle_pace
	if CreaturePortrait.is_hand_drawn(creature.definition):
		portrait.fit_hand_drawn(PIXEL / VIEW_SCALE)
	if is_ready:
		portrait.stand_ready()
	_measure()
	_effect.hide()
	_impact.hide()
	for tween: Tween in [_effect_tween, _impact_tween, _shine_tween]:
		if tween != null:
			tween.kill()
	portrait.modulate = Color.WHITE
	stance = "ready"
	_shadow.show()
	show()


func _measure() -> void:
	if _drawn == null:
		return
	var zoom := pixel_scale(_drawn, _used, view_pixel)
	portrait.size = portrait.texture.get_size() * zoom
	# A moved picture has an empty edge.
	var moved := portrait.cosmetic_layer.moved_picture
	var edge := moved.margin if moved != null else 0
	_rest = -Vector2(edge + _stands_at, edge + _used.end.y) * zoom
	if _is_mirrored:
		portrait.scale.x = -1.0
		_rest.x = -_rest.x
	reach = Vector2(_used.size.x / 2.0, _used.size.y) * zoom
	_shift(_offset)
	# Over the middle of the creature.
	_effect.position = (Vector2(0, -reach.y) - _effect.scale * EFFECT_SIZE).round() / 2.0


## How far it reaches behind its feet, away from the other side, in pixels of the view,
## in any of its frames: one can reach further than its picture, and a stance can make it
## wider and lean.
func reach_behind() -> float:
	if _drawn == null:
		return 0.0
	if not _rightmost.has(_species):
		_rightmost[_species] = _rightmost_of(_definition, _used)
	return (_rightmost[_species] - _stands_at) * pixel_scale(_drawn, _used, view_pixel)


## The right edge of what is drawn in any of its frames, in pixels of its picture.
static func _rightmost_of(definition: CreatureDefinition, used: Rect2i) -> float:
	var right := float(used.end.x)
	var size := definition.battle_texture.get_size()
	for frames: SpriteFrames in [definition.battle_idle, definition.battle_motion]:
		if frames == null:
			continue
		for animation in frames.get_animation_names():
			for frame in frames.get_frame_count(animation):
				var picture := frames.get_frame_texture(animation, frame)
				if picture != null and picture.get_size() == size:
					right = maxf(right, picture.get_image().get_used_rect().end.x)
	var middle := used.position.x + used.size.x / 2.0
	for frame: Array in MovedPicture.STANCES.get(definition.id, []):
		var lean: float = frame[2]
		right = maxf(right, middle + used.size.x * frame[0] / 2.0 + maxf(0.0, -lean) * used.size.y * frame[1])
	return right


## Across the picture, the middle of what it stands on: of its lowest rows, an eighth of
## its height. A tail, wings or feelers that reach far behind it stand on no ring, so it is
## not the middle of the whole picture.
static func ground_middle(image: Image, used: Rect2i) -> int:
	var rows := maxi(2, ceili(used.size.y / 8.0))
	var left := used.end.x
	var right := used.position.x - 1
	for y in range(used.end.y - rows, used.end.y):
		for x in range(used.position.x, used.end.x):
			if image.get_pixel(x, y).a > 0.0:
				left = mini(left, x)
				right = maxi(right, x)
	if right < left:
		return used.position.x + used.size.x / 2
	return (left + right + 1) / 2


## "ready" or "waiting"; only a creature with frames for waiting looks different.
func take_stance(next: String) -> void:
	if stance != next:
		stance = next
		portrait.wait(next == "waiting")


## The player-authored sprites have a finer grain. They take the whole number
## of screen pixels that brings them closest to the height of a common creature.
## Where even one is too many, every second pixel of the sprite is shown.
## The result is in pixels of the view, each `screen_pixels` large.
static func pixel_scale(texture: Texture2D, used: Rect2i, screen_pixels: float) -> float:
	var common := PIXEL / VIEW_SCALE
	if texture.get_height() <= VisibleCreature.LARGEST_PIXEL_ART:
		return common
	var whole := roundf(32.0 * common * screen_pixels / used.size.y)
	return (whole if whole > 0.0 else 0.5) / screen_pixels


## Hold a pose, or stand as before with "". A `still` pose is its key frame alone.
func hold(pose: StringName, still := false) -> void:
	if portrait.pose != pose:
		portrait.hold(pose, still)
		_measure()


## Leaps in from its own side of the field, or falls from above, and lands.
func enter(tween: Tween, delay: float, from: Vector2) -> void:
	var start := from * Vector2(-signf(_forward.x), 1)
	hold(&"strike")
	portrait.modulate.a = 0.0
	_shadow.hide()
	_shift(start)
	tween.tween_property(portrait, "modulate:a", 1.0, 0.05).set_delay(delay)
	tween.tween_method(_leap.bind(start), 0.0, 1.0, LEAP_SECONDS).set_delay(delay)
	tween.tween_callback(_land).set_delay(delay + LEAP_SECONDS)
	tween.tween_callback(hold.bind(&"")).set_delay(delay + LEAP_SECONDS + LAND_SECONDS)


func _leap(progress: float, start: Vector2) -> void:
	_shift(start * (1.0 - progress) - Vector2(0, HOP * 2 * sin(PI * progress)))


## Its feet are on the ground, and it bends under its own weight.
func _land() -> void:
	_shadow.show()
	hold(&"windup")
	play_impact(LANDING)


func leave(tween: Tween) -> void:
	tween.tween_method(_shift, Vector2.ZERO, -_forward * 40, LEAVE_SECONDS)
	tween.tween_property(portrait, "modulate:a", 0.0, LEAVE_SECONDS)
	tween.tween_callback(hide).set_delay(LEAVE_SECONDS)


## Winds up, and reaches the other one at the end of these seconds.
func strike(tween: Tween, seconds: float) -> void:
	hold(&"windup")
	tween.tween_method(_shift, Vector2.ZERO, -_forward * DRAW_BACK, DRAW_BACK_SECONDS)
	tween.tween_callback(hold.bind(&"strike")).set_delay(seconds - DASH_SECONDS)
	tween.tween_method(_shift, -_forward * DRAW_BACK, _forward * DASH, DASH_SECONDS).set_delay(seconds - DASH_SECONDS)


## Back to its place after a strike.
func go_back(tween: Tween, delay: float) -> void:
	tween.tween_method(_shift, _offset, Vector2.ZERO, RETURN_SECONDS).set_delay(delay)
	if portrait.has_motion(&"back"):
		tween.tween_callback(hold.bind(&"back")).set_delay(delay)
	tween.tween_callback(hold.bind(&"")).set_delay(delay + RETURN_SECONDS)


func hop(tween: Tween) -> void:
	tween.tween_method(_rise, 0.0, 1.0, HOP_SECONDS)


func _rise(progress: float) -> void:
	_shift(Vector2(0, -HOP * sin(PI * progress)))


## Pushed back by a hit, further by one that works well. `impact` is STRONG, WEAK or "".
func recoil(tween: Tween, impact: String, delay: float) -> void:
	var push := -_forward * RECOIL[impact]
	_shift(push / 2)
	tween.tween_method(_shift, push, Vector2.ZERO, RECOIL_SECONDS).set_delay(delay)


## Brightens once and fades, never twice within SHINE_PAUSE.
func shine(color: Color) -> void:
	if not Settings.shaking_and_flashes or (_shine_tween != null and _shine_tween.is_running()):
		return
	_shine_tween = create_tween()
	_shine_tween.tween_method(_tint, color, Color.WHITE, SHINE_SECONDS)
	_shine_tween.tween_interval(SHINE_PAUSE - SHINE_SECONDS)


## An effect over the creature. It takes the place of the one before.
func play_effect(id: String) -> void:
	if _effect_tween != null:
		_effect_tween.kill()
	(_effect.texture as AtlasTexture).atlas = load(BattleArt.EFFECT_FOLDER + id + ".png")
	_effect.flip_h = _is_mirrored and FLYING_EFFECTS.has(id)
	_show_effect(0.0)
	_effect_tween = create_tween()
	_effect_tween.tween_method(_show_effect, 0.0, float(EFFECT_FRAMES), EFFECT_FRAMES * EFFECT_FRAME_SECONDS)


func _show_effect(progress: float) -> void:
	_show_frame(_effect, progress)


## How well a hit works, or the dust of a landing. The bright middle of a strong hit is
## left out for a player who wants no flashes; its rays stay.
func play_impact(id: String) -> void:
	if _impact_tween != null:
		_impact_tween.kill()
	var strip: Texture2D = load(BattleArt.EFFECT_FOLDER + id + ".png")
	(_impact.texture as AtlasTexture).atlas = strip
	_impact.flip_h = _is_mirrored and id == WEAK
	var frame := Vector2(strip.get_width() / EFFECT_FRAMES, strip.get_height()) * _impact.scale
	var middle := Vector2(0, -reach.y / 2)
	if id == WEAK:
		# It glances off the side that was hit, outside of the effect.
		middle.x = signf(_forward.x) * (reach.x + 10)
	elif id == LANDING:
		middle.y = -frame.y / 2 + 4
	_impact.position = (middle - frame / 2).round()
	var first := 1.0 if id == STRONG and not Settings.shaking_and_flashes else 0.0
	_show_impact(first)
	_impact_tween = create_tween()
	_impact_tween.tween_method(_show_impact, first, float(EFFECT_FRAMES), (EFFECT_FRAMES - first) * IMPACT_FRAME_SECONDS)


func _show_impact(progress: float) -> void:
	_show_frame(_impact, progress)


## The strip has four frames of the same width.
func _show_frame(picture: TextureRect, progress: float) -> void:
	var strip := picture.texture as AtlasTexture
	var frame := int(progress)
	var size_of_one := Vector2(strip.atlas.get_width() / EFFECT_FRAMES, strip.atlas.get_height())
	picture.visible = frame < EFFECT_FRAMES
	strip.region = Rect2(Vector2(size_of_one.x * frame, 0), size_of_one)
	picture.size = size_of_one


## Lies still, then sinks out of sight at the end of these seconds.
func faint(tween: Tween, seconds: float) -> void:
	hold(&"spent")
	var delay := seconds - SINK_SECONDS
	tween.tween_method(_shift, Vector2.ZERO, Vector2(0, 16), SINK_SECONDS).set_delay(delay)
	tween.tween_property(portrait, "modulate:a", 0.0, SINK_SECONDS).set_delay(delay)
	tween.tween_callback(hide).set_delay(seconds)


## How far it has faded in or out is up to another tween.
func _tint(color: Color) -> void:
	portrait.modulate = Color(color, portrait.modulate.a)


## Whole pixels only, so that the art stays on its grid. The shadow comes along over
## the ground, but not up into the air.
func _shift(offset: Vector2) -> void:
	_offset = offset
	portrait.position = (_rest + offset).round()
	var over_ground := Vector2(offset.x, offset.x * _forward.y / _forward.x)
	_shadow.position = (SHADOW * _shadow.scale + over_ground).round()
