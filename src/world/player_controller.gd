class_name PlayerController
extends CharacterBody2D

## Lifts the picture so that the player's position is at the feet, in source pixels.
const FEET := -8.0
const FRAMES: SpriteFrames = preload("res://assets/gen/player/player_frames.tres")

@export var movement_speed := 220.0
var input_enabled := true
## Decides where the player may walk; without one there are no limits.
var world: ExplorationWorld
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
	_sprite.play("idle_down")


func _physics_process(_delta: float) -> void:
	velocity = Vector2.ZERO
	if input_enabled:
		velocity = Input.get_vector("move_left", "move_right", "move_up", "move_down") * movement_speed
	var start := position
	move_and_slide()
	if world != null:
		position = world.limit_step(start, position)
	_update_animation()


func _update_animation() -> void:
	var moving := velocity.length_squared() > 0.0
	if moving:
		if absf(velocity.x) > absf(velocity.y):
			_facing = "right" if velocity.x > 0.0 else "left"
		else:
			_facing = "down" if velocity.y > 0.0 else "up"
	_sprite.play(("walk_" if moving else "idle_") + _facing)
