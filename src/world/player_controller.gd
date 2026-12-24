class_name PlayerController
extends CharacterBody2D

## Lifts the picture so that the player's position is at the feet, in source pixels.
const FEET := -8.0
## The lower edge of the feet, counted from that position.
const GROUND := 3
## The part of the picture that has to be seen, in source pixels from that position.
const BODY := Rect2(-6, -18, 12, 20)
const WAYS: Dictionary[String, Vector2] = {
	"left": Vector2.LEFT, "right": Vector2.RIGHT, "up": Vector2.UP, "down": Vector2.DOWN,
}
const FRAMES: SpriteFrames = preload("res://assets/gen/player/player_frames.tres")

@export var movement_speed := 220.0
var input_enabled := true
## The way in which a feature moves the player while the keys do nothing, or none.
var led := Vector2.ZERO
## How far the feet are off the ground, in source pixels. The shadow stays below.
var lift := 0.0:
	set(value):
		lift = value
		_sprite.offset.y = FEET - lift
## Decides where the player may walk; without one there are no limits.
var world: ExplorationWorld
## Takes the world's place while the player is indoors: from, to -> where the
## step ends.
var indoor_limits: Callable
var _facing := "down"
var _sprite: AnimatedSprite2D


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "Sprite"
	_sprite.sprite_frames = FRAMES
	_sprite.scale = Vector2.ONE * ExplorationWorld.PIXEL
	_sprite.offset = Vector2(0, FEET)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	WorldArt.cast_shadow(_sprite, GROUND)
	WorldArt.play(_sprite, &"idle_down")
	add_to_group(SeeThrough.SEEN)


## The direction in which the player looks.
func ahead() -> Vector2:
	return WAYS[_facing]


func _physics_process(_delta: float) -> void:
	velocity = Vector2.ZERO
	if input_enabled:
		velocity = Input.get_vector("move_left", "move_right", "move_up", "move_down") * movement_speed
	if velocity != Vector2.ZERO:
		var start := position
		move_and_slide()
		position = limit_step(start, position)
	_update_animation()


## Where a step from here would really end.
func limit_step(from: Vector2, to: Vector2) -> Vector2:
	if indoor_limits.is_valid():
		return indoor_limits.call(from, to)
	return world.limit_step(from, to) if world != null else to


## Look that way: left, right, up or down.
func face(direction: String) -> void:
	_facing = direction
	WorldArt.play(_sprite, "idle_" + _facing)


func _update_animation() -> void:
	var way := velocity if input_enabled else led
	var moving := way.length_squared() > 0.0
	if moving:
		if absf(way.x) > absf(way.y):
			_facing = "right" if way.x > 0.0 else "left"
		else:
			_facing = "down" if way.y > 0.0 else "up"
	WorldArt.play(_sprite, ("walk_" if moving else "idle_") + _facing)
