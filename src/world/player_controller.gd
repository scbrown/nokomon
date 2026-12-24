class_name PlayerController
extends CharacterBody2D

const FRAMES: SpriteFrames = preload("res://assets/gen/player/player_frames.tres")

## The player stays within these world positions.
const MIN_POSITION := Vector2(12, 12)
const MAX_POSITION := Vector2(1908, 1076)

@export var movement_speed := 220.0
var input_enabled := true
var _facing := "down"
var _sprite: AnimatedSprite2D


func _ready() -> void:
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "Sprite"
	_sprite.sprite_frames = FRAMES
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	_sprite.play("idle_down")


func _physics_process(_delta: float) -> void:
	velocity = Vector2.ZERO
	if input_enabled:
		velocity = Input.get_vector("move_left", "move_right", "move_up", "move_down") * movement_speed
	move_and_slide()
	global_position = global_position.clamp(MIN_POSITION, MAX_POSITION)
	_update_animation()


func _update_animation() -> void:
	var moving := velocity.length_squared() > 0.0
	if moving:
		if absf(velocity.x) > absf(velocity.y):
			_facing = "right" if velocity.x > 0.0 else "left"
		else:
			_facing = "down" if velocity.y > 0.0 else "up"
	_sprite.play(("walk_" if moving else "idle_") + _facing)
