class_name BattleCard
extends Control
## What the player may know about one creature on the field: name, level, HP,
## affinities, status and stages. It shows only what it is told, because during a
## turn the creature itself is already further on.

const STAT_NAMES: Dictionary[String, String] = {"attack": "ATK", "defense": "DEF", "speed": "SPD"}
## The marks for how many are left, and the room between them.
const LEFT_MARK := 6
const LEFT_GAP := 3

var hp_bar: BattleHpBar
var status: StringName
var stages: Dictionary[String, int] = {}
## Sent in by choice, and its first technique is still to come.
var is_fresh := false
## How many of its side can still battle, of how many. Shown when there are more than one.
var left := 0
var all := 0

var _is_player: bool
var _name: Label
var _level: Label
var _hp_text: Label
var _affinities: Control
var _tags: Control


## `rect` is the frame. The affinities stick out to its left; status and stages
## stand above the player's card and below the opponent's.
func _init(side: int, rect: Rect2) -> void:
	_is_player = side == BattleState.PLAYER
	position = rect.position
	size = rect.size
	mouse_filter = MOUSE_FILTER_IGNORE
	BattleArt.frame(self, "card_player" if _is_player else "card_opponent", Rect2(Vector2.ZERO, size))
	var color := BattleArt.INK if _is_player else BattleArt.CREAM
	_name = BattleArt.text(self, "", Vector2(22, 4), color)
	_level = BattleArt.text(self, "", Vector2(110, 4), color)
	_level.size.x = 56
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_bar = BattleHpBar.new(Rect2(21, 22, 142 if _is_player else 134, BattleHpBar.HEIGHT))
	add_child(hp_bar)
	if _is_player:
		_hp_text = BattleArt.text(self, "", Vector2(22, 36), BattleArt.CREAM)
	_affinities = _layer()
	_tags = _layer()
	_tags.position = Vector2(0, -20 if _is_player else 42)


func show_creature(creature: CreatureInstance, hp: int, new_status: StringName) -> void:
	_name.text = creature.nickname
	_level.text = "Lv. %d" % creature.level
	hp_bar.max_hp = creature.max_hp()
	set_hp(hp)
	_clear(_affinities)
	var affinities := creature.definition.affinities()
	for index in affinities.size():
		# One in the middle of the card's side, two one above the other.
		var at := Vector2(-12, size.y / 2 - 14 - 12 * (affinities.size() - 1) + 24 * index)
		BattleArt.picture(_affinities, BattleArt.texture("medallion_player" if _is_player else "medallion_opponent"), at)
		BattleArt.picture(_affinities, BattleArt.affinity_texture(affinities[index]), at + Vector2(6, 6))
	stages.clear()
	is_fresh = false
	set_status(new_status)


func set_hp(hp: float) -> void:
	hp_bar.hp = hp
	if _hp_text != null:
		_hp_text.text = "%d / %d HP" % [roundi(hp), hp_bar.max_hp]


func set_status(new_status: StringName) -> void:
	status = new_status
	_show_tags()


func set_stage(stat: String, stage: int) -> void:
	stages[stat] = stage
	_show_tags()


func set_fresh(fresh: bool) -> void:
	is_fresh = fresh
	_show_tags()


## How many of its side can still battle, of `of_all`: a mark for each, bright while it can.
func set_left(still: int, of_all: int) -> void:
	left = still
	all = of_all
	_show_tags()


func _show_tags() -> void:
	_clear(_tags)
	var x := 18.0
	if all > 1:
		x += _add_left(x)
	if is_fresh:
		x += _add_tag(x, "FRESH", BattleArt.CREAM)
	if not status.is_empty():
		var words := ContentCatalog.status(status).display_name.to_upper()
		x += _add_tag(x, words, BattleArt.MINT, BattleArt.texture("status_" + status))
	for stat in STAT_NAMES:
		var stage: int = stages.get(stat, 0)
		if stage != 0:
			x += _add_tag(x, "%s %+d" % [STAT_NAMES[stat], stage], BattleArt.MINT if stage > 0 else BattleArt.BRASS)


## Returns the room it takes.
func _add_tag(x: float, words: String, color: Color, icon: Texture2D = null) -> float:
	var before := 22 if icon != null else 6
	var width := before + BattleArt.text_width(words) + 6
	BattleArt.frame(_tags, "status_tag", Rect2(x, 0, width, 18))
	if icon != null:
		BattleArt.picture(_tags, icon, Vector2(x + 3, 1))
	BattleArt.text(_tags, words, Vector2(x + before, 1), color)
	return width + 2


## Returns the room it takes.
func _add_left(x: float) -> float:
	var width := 6 + all * (LEFT_MARK + LEFT_GAP) - LEFT_GAP + 6
	var tag := BattleArt.frame(_tags, "status_tag", Rect2(x, 0, width, 18))
	tag.name = "Left"
	for index in all:
		var mark := ColorRect.new()
		mark.mouse_filter = MOUSE_FILTER_IGNORE
		mark.color = BattleArt.CREAM if index < left else Color(BattleArt.CREAM, 0.25)
		mark.position = Vector2(x + 6 + index * (LEFT_MARK + LEFT_GAP), (18 - LEFT_MARK) / 2.0)
		mark.size = Vector2.ONE * LEFT_MARK
		_tags.add_child(mark)
	return width + 2


func _layer() -> Control:
	var layer := Control.new()
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(layer)
	return layer


func _clear(layer: Control) -> void:
	for child in layer.get_children():
		layer.remove_child(child)
		child.queue_free()
