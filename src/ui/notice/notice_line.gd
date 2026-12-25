class_name NoticeLine
extends Label
## The line at the top of the world: what just happened, and the guide's hint
## whenever that changes. Whatever is put into `text` shows for a few seconds of
## play and then goes away. The hint comes back after a line that pushed it out before its
## time, and once after a minute of walking in which no line was shown. A line that is
## spoken stays until the voice has ended, and the voice ends when something covers the
## line, unless that is told beside the main story.

const SECONDS := 6.0
## After so many seconds of walking without a new line the goal comes back once.
const REMIND_SECONDS := 60.0
const FADE_SECONDS := 0.5
## What has been seen for so long is old news after a talk, and does not come back.
const SEEN_SECONDS := 2.0
const MAX_WIDTH := 800.0
## The room at its right for the pause button on the screen.
const BUTTON_ROOM := 186.0

var session: GameSession
var world: ExplorationWorld

var _shown := ""
var _left := 0.0
var _hint := ""
## The name of what is shown, if it is a line of Narration.
var _line := &""
## Lines that wait until the present one is gone.
var _waiting: PackedStringArray = []
var _was_covered := false
var _was_at_farms := false
## Seconds of walking since a line began to show.
var _quiet := 0.0
## The hint was pushed out by another line before it could be read.
var _owed := false


func setup(game_session: GameSession, exploration_world: ExplorationWorld) -> void:
	session = game_session
	world = exploration_world


func _ready() -> void:
	theme_type_variation = &"NoticeLabel"
	add_to_group(WorldWords.COVERS)
	get_viewport().size_changed.connect(_fit)
	hide()


## Show this too, once there is room for it.
func add(line: String) -> void:
	_waiting.append(line)


func _process(delta: float) -> void:
	# Whatever pushes the hint out before its time, it comes back after that. Whoever empties
	# the line means it to be gone.
	if text != _shown and _shown == _hint and not _hint.is_empty() and _left > 0.0:
		_owed = not text.is_empty() and text != _hint
	# Time stands still for the line while something covers the world.
	var walking := world.player.input_enabled
	if walking and _was_covered and text == _shown and text != _hint and _left < SECONDS - SEEN_SECONDS:
		text = ""
	_was_covered = not walking
	var is_at_farms := ExplorationWorld.is_at_farms(world.player.position)
	if walking and is_at_farms != _was_at_farms:
		_was_at_farms = is_at_farms
		# From here the way to the same goal is another one, or it is not meant here.
		if text == _hint and _hint != _goal():
			text = ""
	if text.is_empty() and walking:
		# Asked anew each time: the party does not tell when someone faints. A new hint
		# goes before the lines that wait, or many of them keep it back for a minute.
		var hint := _goal()
		if hint != _hint or (_owed and not hint.is_empty()):
			_hint = hint
			text = hint
		elif not _waiting.is_empty() and not _gives_way(_waiting[0]):
			text = _waiting[0]
			_waiting.remove_at(0)
		elif not hint.is_empty() and _quiet >= REMIND_SECONDS:
			text = hint
		_owed = false
	if walking:
		_quiet += delta
	var is_spoken := not _line.is_empty() and Sound.spoken_line() == _line
	if not walking and not _is_told_beside():
		if is_spoken:
			Sound.stop_speaking()
		get_tree().call_group(WorldWords.SAYING, &"hush")
	if text != _shown:
		if not text.is_empty():
			_quiet = 0.0
		_shown = text
		_left = SECONDS
		_fit()
		_line = Narration.name_of(text)
		# What covers the world may be speaking already.
		if walking:
			Sound.speak(_line)
	elif walking and not text.is_empty() and (is_spoken or not _gives_way(text)):
		_left = maxf(_left - delta, FADE_SECONDS if is_spoken else 0.0)
		if _left == 0.0:
			text = ""
			_shown = ""
	# It would look out from behind a box that stands at the top.
	visible = not text.is_empty() and get_tree().get_first_node_in_group(DialogueBox.ABOVE) == null and not _gives_way(text)
	modulate.a = clampf(_left / FADE_SECONDS, 0.0, 1.0)


## What is told beside the main story has time, and does not cover the other side of a gap. A
## line that is there already comes back afterwards; its voice goes on.
func _gives_way(line: String) -> bool:
	return Narration.is_beside(Narration.name_of(line)) and get_tree().get_nodes_in_group(GapFeature.GROUP).any(
		func(gap: GapFeature) -> bool: return gap.needs_view()
	)


## What is told beside the main story does not cut the hint off.
func _is_told_beside() -> bool:
	var box := get_tree().get_first_node_in_group(DialogueBox.TALKING) as DialogueBox
	return box != null and box.tells_beside


func _goal() -> String:
	return StoryGuide.line_at(world.player.position, session.party, session.world_state)


## As wide as the words, up to a limit, and then a second line.
func _fit() -> void:
	var words := get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size("font_size"))
	var most := minf(MAX_WIDTH, get_viewport_rect().size.x - position.x - BUTTON_ROOM)
	var is_long := words.x + get_theme_stylebox("normal").get_minimum_size().x > most
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if is_long else TextServer.AUTOWRAP_OFF
	custom_minimum_size.x = most if is_long else 0.0
	reset_size()
	# The height follows only once the new width is in place.
	reset_size.call_deferred()
