class_name BattleActor
extends Control
## A creature on the field and its simple motions. The node stands where the feet
## are. Each motion is added to a tween, so the screen decides how fast it goes.

## Pixels of the 1280 x 720 screen for one creature pixel.
const PIXEL := 4
## Interface pixels are drawn at 2x, so this is a creature pixel in the view.
const VIEW_SCALE := 2.0
const BRIGHT := Color(3.5, 3.5, 3.5)
## Pictures of 32 x 32 in a row, as large as a common creature.
const EFFECTS := "res://assets/gen/effects/%s.png"
const EFFECT_FRAMES := 4
const EFFECT_SIZE := 32
const EFFECT_FRAME_SECONDS := 0.1
const HEALED := Color(0.8, 1.9, 1.1)

var portrait := CreaturePortrait.new()
## How far the creature reaches up from its feet and to the sides.
var reach := Vector2.ZERO

var _shadow: TextureRect
var _effect: TextureRect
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
	var texture := creature.definition.battle_texture
	var used := texture.get_image().get_used_rect()
	var zoom := pixel_scale(texture, used) / VIEW_SCALE
	portrait.display(creature.definition, creature.cosmetics)
	portrait.size = texture.get_size() * zoom
	_rest = -Vector2(used.position.x + floorf(used.size.x / 2.0), used.end.y) * zoom
	if _is_mirrored:
		portrait.scale.x = -1.0
		_rest.x = -_rest.x
	reach = Vector2(used.size.x / 2.0, used.size.y) * zoom
	_shift(Vector2.ZERO)
	# Over the middle of the creature.
	_effect.position = (Vector2(0, -reach.y) - _effect.scale * EFFECT_SIZE).round() / 2.0
	_effect.hide()
	portrait.modulate = Color.WHITE
	_shadow.show()
	show()


## The player-authored sprites have a finer grain. They take the whole number
## that brings them closest to the height of a common creature.
static func pixel_scale(texture: Texture2D, used: Rect2i) -> int:
	if texture.get_height() <= VisibleCreature.LARGEST_PIXEL_ART:
		return PIXEL
	return maxi(1, roundi(32.0 * PIXEL / used.size.y))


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


func flash(tween: Tween) -> void:
	tween.tween_method(_show_flash, 0.0, 6.0, 0.36)


func glow(tween: Tween) -> void:
	tween.tween_property(portrait, "modulate", HEALED, 0.15)
	tween.tween_property(portrait, "modulate", Color.WHITE, 0.25)


## An effect over the creature, at the same time as the motion added before it.
func play_effect(tween: Tween, id: String) -> void:
	(_effect.texture as AtlasTexture).atlas = load(EFFECTS % id)
	tween.parallel().tween_method(_show_effect, 0.0, float(EFFECT_FRAMES), EFFECT_FRAMES * EFFECT_FRAME_SECONDS)


func _show_effect(progress: float) -> void:
	var frame := int(progress)
	_effect.visible = frame < EFFECT_FRAMES
	(_effect.texture as AtlasTexture).region = Rect2(EFFECT_SIZE * frame, 0, EFFECT_SIZE, EFFECT_SIZE)


func faint(tween: Tween) -> void:
	tween.tween_method(_shift, Vector2.ZERO, Vector2(0, 16), 0.45)
	tween.parallel().tween_property(portrait, "modulate:a", 0.0, 0.45)
	tween.tween_callback(hide)


## Bright and pushed back in every other step.
func _show_flash(progress: float) -> void:
	var struck := int(progress) % 2 == 0 and progress < 6.0
	portrait.modulate = BRIGHT if struck else Color.WHITE
	_shift(-_forward * 4 if struck else Vector2.ZERO)


## Whole pixels only, so that the art stays on its grid.
func _shift(offset: Vector2) -> void:
	portrait.position = (_rest + offset).round()
