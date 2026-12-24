class_name BattleActor
extends Control
## A creature on the field and its simple motions. The node stands where the feet
## are. Each motion is added to a tween, so the screen decides how fast it goes.

## Pixels of the 1280 x 720 screen for one creature pixel.
const PIXEL := 4
## Interface pixels are drawn at 2x, so this is a creature pixel in the view.
const VIEW_SCALE := 2.0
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

## Creatures that show what they are about to do. "ready" is how they stand
## otherwise. Each is a list of pictures and how many seconds they last.
const STANCES: Dictionary[StringName, Dictionary] = {
	&"antlermoth": {
		"ready": {"antlermoth_guardian_roused": 1.2, "antlermoth_guardian_idle_0": 0.6},
		"waiting": {"antlermoth_guardian_calmed": 1.0},
	},
}

var portrait := CreaturePortrait.new()
## How far the creature reaches up from its feet and to the sides.
var reach := Vector2.ZERO
## Screen pixels for one pixel of the view, see PixelView.battle_pixel().
var view_pixel := VIEW_SCALE:
	set(value):
		if value != view_pixel:
			view_pixel = value
			_measure()
## The stance of a creature in STANCES, otherwise empty.
var stance := ""

var _shadow: TextureRect
var _effect: TextureRect
## Both keep their own time. Whoever hurries through the events moves on without
## waiting for them, and they never flicker.
var _effect_tween: Tween
var _shine_tween: Tween
var _species: StringName
## The picture that decides how large the creature is.
var _drawn: Texture2D
var _rest := Vector2.ZERO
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
	_shadow = BattleArt.picture(self, BattleArt.texture("creature_shadow"), Vector2(-14, -5) * zoom)
	_shadow.scale = Vector2.ONE * zoom
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(portrait)
	_effect = BattleArt.picture(self, AtlasTexture.new(), Vector2.ZERO)
	_effect.scale = Vector2.ONE * zoom
	_effect.hide()
	hide()


func stand(creature: CreatureInstance) -> void:
	_drawn = creature.definition.battle_texture
	portrait.display(creature.definition, creature.cosmetics)
	if CreaturePortrait.is_hand_drawn(creature.definition):
		portrait.fit_hand_drawn(PIXEL / VIEW_SCALE)
	_measure()
	_effect.hide()
	for tween: Tween in [_effect_tween, _shine_tween]:
		if tween != null:
			tween.kill()
	portrait.modulate = Color.WHITE
	_species = creature.definition.id
	stance = ""
	take_stance("ready")
	_shadow.show()
	show()


func _measure() -> void:
	if _drawn == null:
		return
	var used := _drawn.get_image().get_used_rect()
	var zoom := pixel_scale(_drawn, used, view_pixel)
	portrait.size = _drawn.get_size() * zoom
	_rest = -Vector2(used.position.x + floorf(used.size.x / 2.0), used.end.y) * zoom
	if _is_mirrored:
		portrait.scale.x = -1.0
		_rest.x = -_rest.x
	reach = Vector2(used.size.x / 2.0, used.size.y) * zoom
	_shift(Vector2.ZERO)
	# Over the middle of the creature.
	_effect.position = (Vector2(0, -reach.y) - _effect.scale * EFFECT_SIZE).round() / 2.0


## "ready" or "waiting"; only creatures in STANCES look different.
func take_stance(next: String) -> void:
	if not STANCES.has(_species) or stance == next:
		return
	stance = next
	var frames := SpriteFrames.new()
	frames.add_animation(&"idle")
	frames.set_animation_speed(&"idle", 1.0)
	var pictures: Dictionary = STANCES[_species][next]
	for id: String in pictures:
		frames.add_frame(&"idle", load("res://assets/gen/%s.png" % id), pictures[id])
	portrait.take_stance(frames)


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


func enter(tween: Tween) -> void:
	portrait.modulate.a = 0.0
	_shift(-_forward * 40)
	tween.tween_method(_shift, -_forward * 40, Vector2.ZERO, 0.3)
	tween.parallel().tween_property(portrait, "modulate:a", 1.0, 0.2)


func leave(tween: Tween) -> void:
	tween.tween_method(_shift, Vector2.ZERO, -_forward * 40, 0.3)
	tween.parallel().tween_property(portrait, "modulate:a", 0.0, 0.3)
	tween.tween_callback(hide)


func lunge(tween: Tween) -> void:
	tween.tween_method(_shift, Vector2.ZERO, _forward * 24, 0.12)
	tween.tween_method(_shift, _forward * 24, Vector2.ZERO, 0.2)


func hop(tween: Tween) -> void:
	tween.tween_method(_shift, Vector2.ZERO, Vector2(0, -10), 0.12)
	tween.tween_method(_shift, Vector2(0, -10), Vector2.ZERO, 0.12)


## Pushed back by a hit.
func recoil(tween: Tween) -> void:
	tween.tween_method(_shift, -_forward * 6, Vector2.ZERO, 0.3)


## Brightens once and fades, never twice within SHINE_PAUSE.
func shine(color: Color) -> void:
	if _shine_tween != null and _shine_tween.is_running():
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
	var frame := int(progress)
	_effect.visible = frame < EFFECT_FRAMES
	(_effect.texture as AtlasTexture).region = Rect2(EFFECT_SIZE * frame, 0, EFFECT_SIZE, EFFECT_SIZE)


func faint(tween: Tween) -> void:
	tween.tween_method(_shift, Vector2.ZERO, Vector2(0, 16), 0.45)
	tween.parallel().tween_property(portrait, "modulate:a", 0.0, 0.45)
	tween.tween_callback(hide)


## How far it has faded in or out is up to another tween.
func _tint(color: Color) -> void:
	portrait.modulate = Color(color, portrait.modulate.a)


## Whole pixels only, so that the art stays on its grid.
func _shift(offset: Vector2) -> void:
	portrait.position = (_rest + offset).round()
