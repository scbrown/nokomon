class_name KeyLine
extends PromptLabel
## The line at the bottom of the world that names the keys. Each one is named until the
## player has used it once in this game, so in the end the line is gone. It never shows
## while something covers the world. All keys together stand in the pause menu.

## World fact: one bit for each entry of KEYS.
const USED := &"keys_used"
const KEYS: Array[Array] = [
	[Prompts.MOVE, "MOVE"], [&"interact", "INTERACT"], [&"open_inventory", "SATCHEL"],
	[&"open_party", "PARTY"], [&"pause", "PAUSE"],
]
const SPACE := "    "
## So many keys stand side by side, or fewer where there is less room.
const IN_A_ROW: Array[int] = [5, 3, 2]
## Between the line and the edges, or the controls on the screen.
const MARGIN := 16.0

var session: GameSession
var world: ExplorationWorld
var controls: TouchControls
var _shown := -1
## What the place and the rows depend on, as they were when it was last fitted.
var _cause := []


func setup(game_session: GameSession, exploration_world: ExplorationWorld, touch_controls: TouchControls) -> void:
	session = game_session
	world = exploration_world
	controls = touch_controls


## Every key that `used` does not have yet. The two bars on the screen need no words.
static func template(used := 0, for_touch := false, in_a_row := KEYS.size()) -> String:
	var parts: PackedStringArray = []
	for index in KEYS.size():
		if not used & (1 << index) and not (for_touch and KEYS[index][0] == &"pause"):
			parts.append("{%s}  %s" % KEYS[index])
	var rows: PackedStringArray = []
	for first in range(0, parts.size(), in_a_row):
		rows.append(SPACE.join(parts.slice(first, first + in_a_row)))
	return "\n".join(rows)


func note_used(action: StringName) -> void:
	for index in KEYS.size():
		if KEYS[index][0] == action:
			session.world_state.set_fact(USED, _used() | (1 << index))


func refresh_prompts() -> void:
	if session != null:
		_shown = _used()
		_cause = []
		_fit()


func _ready() -> void:
	super()
	theme_type_variation = &"NoticeLabel"
	add_to_group(WorldWords.COVERS)
	hide()


func _process(delta: float) -> void:
	if session == null:
		return
	if world.player.input_enabled and not world.player.velocity.is_zero_approx():
		note_used(Prompts.MOVE)
	if _used() != _shown:
		refresh_prompts()
	visible = world.player.input_enabled and not text.is_empty()
	if visible:
		_fit()
		_let_show_through(delta)


## The view goes on over the lower edge of town and forest, but not everywhere. Where it
## cannot, the player shows through, as through the controls on the screen.
func _let_show_through(delta: float) -> void:
	var player := world.player
	var body := player.get_canvas_transform() * Rect2(player.global_position + TouchControls.BODY.position, TouchControls.BODY.size)
	var wanted := TouchControls.FADED if get_global_rect().intersects(body) else 1.0
	modulate.a = move_toward(modulate.a, wanted, TouchControls.FADES_PER_SECOND * delta)


func _used() -> int:
	return int(session.world_state.get_fact(USED, 0))


## In the middle of the lower edge, in as few rows as fit. Where the controls on the
## screen leave no room between them, it stands above them.
func _fit() -> void:
	var room := get_viewport_rect().size
	var cause := [room, controls.visible, controls.top_between(0, room.x)]
	if cause == _cause:
		return
	_cause = cause
	for in_a_row in IN_A_ROW:
		text = Prompts.fill(template(_shown, false, in_a_row), "", template(_shown, true, in_a_row))
		if get_minimum_size().x <= room.x - 2 * MARGIN:
			break
	size = get_minimum_size()
	var left := roundf((room.x - size.x) / 2)
	var bottom := room.y - MARGIN
	if controls.visible:
		bottom = minf(bottom, controls.top_between(left, left + size.x) - MARGIN)
	position = Vector2(left, bottom - size.y)
