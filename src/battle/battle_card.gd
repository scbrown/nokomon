class_name BattleCard
extends Control
## What the player may know about one creature on the field: name, level, HP,
## affinities, status and stages. It shows only what it is told, because during a
## turn the creature itself is already further on.

const STAT_NAMES: Dictionary[String, String] = {"attack": "ATK", "defense": "DEF", "speed": "SPD"}
const TAG_HEIGHT := 18.0
## Between two tags, and between two rows of them.
const TAG_GAP := 2.0
## The marks for how many are left, and the room between them. They stand on the card's rim:
## the player's on the top one at the right, above the level, and the opponent's on the
## bottom one under the bar. Old and larger cards both keep these places free, so no tag,
## status or stage can push them away.
const LEFT_MARK := 5
const LEFT_GAP := 2
## The leaf at the right of the card, where no mark goes.
const LEAF := 30.0
## With larger words: where the first row of words starts, and from one row to the next.
## A label is higher than its letters, so it starts above the frame's inner edge.
const LARGE_LEFT := 22.0
const LARGE_TOP := -2.0
const LARGE_ROW := 24.0

var hp_bar: BattleHpBar
var status: StringName
var stages: Dictionary[String, int] = {}
## Sent in by choice, and its first technique is still to come.
var is_fresh := false
## Where status and stages are shown, in pixels of the battle's view, see
## BattleLayout.tag_rooms. A row that is wider goes on in the next one, away from the card.
var tag_room := Rect2()
var tags_up := false
## How many of its side can still battle, of how many. Shown when there are more than one.
var left := 0
var all := 0

var _is_player: bool
var _frame: NinePatchRect
var _name: Label
var _level: Label
var _hp_text: Label
var _affinities: Control
var _shown: Array[StringName] = []
var _tags: Control
var _marks: Control


## `rect` is the frame. The affinities stick out to its left; status and stages
## stand where the layout has room for them, see place_tags().
func _init(side: int, rect: Rect2) -> void:
	_is_player = side == BattleState.PLAYER
	mouse_filter = MOUSE_FILTER_IGNORE
	_frame = BattleArt.frame(self, "card_player" if _is_player else "card_opponent", Rect2(Vector2.ZERO, rect.size))
	var color := BattleArt.INK if _is_player else BattleArt.CREAM
	_name = BattleArt.text(self, "", Vector2.ZERO, color)
	_level = BattleArt.text(self, "", Vector2.ZERO, color)
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_bar = BattleHpBar.new(Rect2(Vector2.ZERO, Vector2(1, BattleHpBar.HEIGHT)))
	add_child(hp_bar)
	if _is_player:
		_hp_text = BattleArt.text(self, "", Vector2.ZERO, BattleArt.CREAM)
	_affinities = _layer()
	_tags = _layer()
	_marks = _layer()
	_marks.name = "Left"
	arrange(rect, 1)
	place_tags(Rect2(position + Vector2(18, -20 if _is_player else 42), Vector2(INF, TAG_HEIGHT)), _is_player)


## Where the card stands and how large its words are. With larger words the name has a
## row of its own; the opponent's level stands beside it and the bar below. The player's
## level and HP share the second row, and its bar lies in the dark strip at the bottom.
func arrange(rect: Rect2, words: int) -> void:
	position = rect.position
	size = rect.size
	_frame.size = size
	for label: Label in [_name, _level, _hp_text]:
		if label != null:
			label.add_theme_font_size_override("font_size", BattleArt.TEXT_SIZE * words)
			label.size = Vector2.ZERO
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if words == 1:
		_name.position = Vector2(22, 4)
		_level.position = Vector2(110, 4)
		_level.size.x = 56
		hp_bar.place(Rect2(21, 22, 142 if _is_player else 134, BattleHpBar.HEIGHT))
		if _hp_text != null:
			_hp_text.position = Vector2(22, 36)
			_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_hp_text.add_theme_color_override("font_color", BattleArt.CREAM)
	elif _is_player:
		_name.position = Vector2(LARGE_LEFT, LARGE_TOP)
		_level.position = Vector2(LARGE_LEFT, LARGE_TOP + LARGE_ROW)
		_level.size.x = 0.0
		_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_hp_text.position = Vector2(LARGE_LEFT, LARGE_TOP + LARGE_ROW)
		_hp_text.size.x = size.x - LARGE_LEFT - LEAF
		_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_hp_text.add_theme_color_override("font_color", BattleArt.INK)
		# In the middle of the dark strip, which is 14 high above the lower edge.
		hp_bar.place(Rect2(21, size.y - 14, size.x - 21 - LEAF - 4, BattleHpBar.HEIGHT))
	else:
		_name.position = Vector2(LARGE_LEFT, LARGE_TOP)
		_level.position = Vector2(LARGE_LEFT, LARGE_TOP)
		_level.size.x = size.x - LARGE_LEFT - 12
		hp_bar.place(Rect2(21, LARGE_TOP + LARGE_ROW + 6, size.x - 52, BattleHpBar.HEIGHT))
	_show_affinities()
	_show_marks()


## `room` is in pixels of the view, as the card's position. `up`: the rows go on upwards.
func place_tags(room: Rect2, up: bool) -> void:
	tag_room = room
	tags_up = up
	_show_tags()


func show_creature(creature: CreatureInstance, hp: int, new_status: StringName) -> void:
	_name.text = creature.nickname
	_level.text = "Lv. %d" % creature.level
	hp_bar.max_hp = creature.max_hp()
	set_hp(hp)
	_shown = creature.definition.affinities()
	_show_affinities()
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
	_show_marks()


## A mark for each of its side, bright for those who can still battle. None for one alone.
func _show_marks() -> void:
	_clear(_marks)
	if all <= 1:
		return
	var width := all * (LEFT_MARK + LEFT_GAP) - LEFT_GAP
	var at := Vector2(size.x - LEAF - width, 0) if _is_player else Vector2(22, size.y - LEFT_MARK)
	for index in all:
		var mark := ColorRect.new()
		mark.mouse_filter = MOUSE_FILTER_IGNORE
		mark.color = BattleArt.INK
		mark.position = at + Vector2(index * (LEFT_MARK + LEFT_GAP), 0)
		mark.size = Vector2.ONE * LEFT_MARK
		var inside := ColorRect.new()
		inside.mouse_filter = MOUSE_FILTER_IGNORE
		inside.color = BattleArt.BRASS if _is_player else BattleArt.CREAM
		inside.position = Vector2.ONE
		inside.size = Vector2.ONE * (LEFT_MARK - 2)
		mark.add_child(inside)
		# Those who cannot battle any more are only a shadow of a mark.
		mark.modulate.a = 1.0 if index < left else 0.35
		_marks.add_child(mark)


## Left to right in rows as wide as the room. Where they would need more rows than the room
## has, the status shows only its picture.
func _show_tags() -> void:
	if _tags == null:
		return
	_clear(_tags)
	_tags.position = tag_room.position - position
	var tags := _tags_to_show(false)
	var rows := maxi(1, floori((tag_room.size.y + TAG_GAP) / (TAG_HEIGHT + TAG_GAP)))
	if not tags.is_empty() and _rows_of(tags).back() >= rows:
		tags = _tags_to_show(true)
	var row_of := _rows_of(tags)
	var x := 0.0
	var row := 0
	for index in tags.size():
		if row_of[index] != row:
			row = row_of[index]
			x = 0.0
		var y := row * (TAG_HEIGHT + TAG_GAP)
		if tags_up:
			y = tag_room.size.y - TAG_HEIGHT - y
		x += _add_tag(Vector2(x, y), tags[index])


## Each with its words, its color and maybe a picture. `short`: the status without words.
func _tags_to_show(short: bool) -> Array[Dictionary]:
	var tags: Array[Dictionary] = []
	if is_fresh:
		tags.append({"words": "FRESH", "color": BattleArt.CREAM})
	if not status.is_empty():
		var words := "" if short else ContentCatalog.status(status).display_name.to_upper()
		tags.append({"words": words, "color": BattleArt.MINT, "icon": BattleArt.texture("status_" + status)})
	for stat in STAT_NAMES:
		var stage: int = stages.get(stat, 0)
		if stage != 0:
			tags.append({"words": "%s %+d" % [STAT_NAMES[stat], stage], "color": BattleArt.MINT if stage > 0 else BattleArt.BRASS})
	return tags


## The row of every tag: a tag that does not fit beside the one before starts the next.
func _rows_of(tags: Array[Dictionary]) -> Array[int]:
	var rows: Array[int] = []
	var x := 0.0
	var row := 0
	for tag in tags:
		var width := _width_of(tag)
		if x > 0.0 and x + width > tag_room.size.x:
			row += 1
			x = 0.0
		rows.append(row)
		x += width + TAG_GAP
	return rows


func _width_of(tag: Dictionary) -> float:
	var before := 22.0 if tag.has("icon") else 6.0
	var words: String = tag.words
	if words.is_empty():
		return before
	return before + BattleArt.text_width(words) + 6


## Returns the room it takes.
func _add_tag(at: Vector2, tag: Dictionary) -> float:
	var width := _width_of(tag)
	BattleArt.frame(_tags, "status_tag", Rect2(at, Vector2(width, TAG_HEIGHT)))
	if tag.has("icon"):
		BattleArt.picture(_tags, tag.icon, at + Vector2(3, 1))
	if not (tag.words as String).is_empty():
		BattleArt.text(_tags, tag.words, at + Vector2(22.0 if tag.has("icon") else 6.0, 1), tag.color)
	return width + TAG_GAP


func _show_affinities() -> void:
	if _affinities == null:
		return
	_clear(_affinities)
	for index in _shown.size():
		# One in the middle of the card's side, two one above the other.
		var at := Vector2(-12, roundf(size.y / 2) - 14 - 12 * (_shown.size() - 1) + 24 * index)
		BattleArt.picture(_affinities, BattleArt.texture("medallion_player" if _is_player else "medallion_opponent"), at)
		BattleArt.picture(_affinities, BattleArt.affinity_texture(_shown[index]), at + Vector2(6, 6))


func _layer() -> Control:
	var layer := Control.new()
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(layer)
	return layer


func _clear(layer: Control) -> void:
	for child in layer.get_children():
		layer.remove_child(child)
		child.queue_free()
