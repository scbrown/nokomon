class_name NoticeLine
extends Label
## The line at the top of the world: what just happened, and the guide's hint
## whenever that changes. Whatever is put into `text` shows for a few seconds of
## play and then goes away.

const SECONDS := 6.0
const FADE_SECONDS := 0.5
const MAX_WIDTH := 800.0
const PADDING := Vector2(18, 9)

var session: GameSession
var world: ExplorationWorld

var _shown := ""
var _left := 0.0
var _hint := ""
## Lines that wait until the present one is gone.
var _waiting: PackedStringArray = []


func setup(game_session: GameSession, exploration_world: ExplorationWorld) -> void:
	session = game_session
	world = exploration_world


func _ready() -> void:
	add_theme_font_size_override("font_size", 24)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("#172422", 0.85)
	plate.content_margin_left = PADDING.x
	plate.content_margin_right = PADDING.x
	plate.content_margin_top = PADDING.y
	plate.content_margin_bottom = PADDING.y
	add_theme_stylebox_override("normal", plate)
	hide()


## Show this too, once there is room for it.
func add(line: String) -> void:
	_waiting.append(line)


func _process(delta: float) -> void:
	# Time stands still for the line while something covers the world.
	var walking := world.player.input_enabled
	if text.is_empty() and walking and not _waiting.is_empty():
		text = _waiting[0]
		_waiting.remove_at(0)
	elif text.is_empty() and walking:
		# Asked anew each time: the party does not tell when someone faints.
		var hint := StoryGuide.line(session.party, session.world_state)
		if hint != _hint:
			_hint = hint
			text = hint
	if text != _shown:
		_shown = text
		_left = SECONDS
		_fit()
	elif walking and not text.is_empty():
		_left -= delta
		if _left <= 0.0:
			text = ""
			_shown = ""
	visible = not text.is_empty()
	modulate.a = clampf(_left / FADE_SECONDS, 0.0, 1.0)


## As wide as the words, up to a limit, and then a second line.
func _fit() -> void:
	var words := get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size("font_size"))
	var is_long := words.x + PADDING.x * 2 > MAX_WIDTH
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if is_long else TextServer.AUTOWRAP_OFF
	custom_minimum_size.x = MAX_WIDTH if is_long else 0.0
	reset_size()
	# The height follows only once the new width is in place.
	reset_size.call_deferred()
