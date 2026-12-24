class_name VisibleCreature
extends Area2D

## Where the feet are, below the creature's position.
const GROUND := 24.0
## Source pixels; taller sprites are not drawn on the game's pixel grid.
const LARGEST_PIXEL_ART := 64

signal approached(creature_name: String, behavior: String)

@export var creature_name := "Mossling"
@export_enum("curious", "wary", "aggressive") var behavior := "curious"
@export var affinity_color := Color("#71a45b")
@export var creature_texture: Texture2D
## Worn cosmetics: attachment point -> accessory item id.
var cosmetics: Dictionary = {}
var _player_nearby := false
var _measured: Texture2D
var _used: Rect2i


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func interact() -> bool:
	if not _player_nearby:
		return false
	approached.emit(creature_name, behavior)
	return true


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
	_draw_ellipse(Vector2(0, GROUND - 3), Vector2(half_width, 12), Color(0.02, 0.05, 0.04, 0.48))
	if creature_texture != null:
		draw_texture_rect(creature_texture, texture_rect(), false)
		AttachmentPoints.draw_cosmetics(
			self, texture_rect(), creature_texture.get_size(), creature_id(), &"idle", 0, cosmetics
		)
		return
	draw_circle(Vector2.ZERO, 22.0, Color("#172422"))
	draw_circle(Vector2(0, 2), 18.0, affinity_color)
	draw_circle(Vector2(-14, -12), 9.0, affinity_color.lightened(0.12))
	draw_circle(Vector2(14, -12), 9.0, affinity_color.lightened(0.12))
	draw_circle(Vector2(-6, -1), 3.0, Color("#f3e6bd"))
	draw_circle(Vector2(6, -1), 3.0, Color("#f3e6bd"))
	draw_circle(Vector2(-6, -1), 1.5, Color("#172422"))
	draw_circle(Vector2(6, -1), 1.5, Color("#172422"))


func _draw_ellipse(center: Vector2, radii: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for index in 20:
		var angle := TAU * float(index) / 20.0
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	draw_colored_polygon(points, color)


func creature_id() -> StringName:
	return StringName(creature_name.to_lower())


## Where the resting texture is drawn: its lowest pixels stand on the shadow.
func texture_rect() -> Rect2:
	if creature_texture == null:
		return Rect2()
	var used := _used_rect()
	var size := creature_texture.get_size() * _pixel_scale()
	return Rect2(Vector2(-size.x * 0.5, GROUND - used.end.y * _pixel_scale()).round(), size)


## The player-authored sprites have a finer grain and are already large.
func _pixel_scale() -> int:
	return ExplorationWorld.PIXEL if creature_texture.get_height() <= LARGEST_PIXEL_ART else 1


func _used_rect() -> Rect2i:
	if _measured != creature_texture:
		_measured = creature_texture
		_used = creature_texture.get_image().get_used_rect()
	return _used


func set_cosmetics(worn: Dictionary) -> void:
	cosmetics = worn.duplicate()
	queue_redraw()
