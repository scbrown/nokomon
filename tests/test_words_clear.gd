extends SceneTree
## Words that stand on the world are never under a button, the line with the keys or the
## notice, in any window that the tests know: wide and upright, with keys and by touch.
## They stay in the view and near what they are about, and cover the player only where
## there is no other room.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Player := preload("res://tests/play/player.gd")
const SIZES: Array[Vector2i] = [
	Vector2i(390, 800), Vector2i(360, 640), Vector2i(390, 844), Vector2i(700, 1000), Vector2i(1170, 2532),
	Vector2i(640, 360), Vector2i(800, 360), Vector2i(844, 390), Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1366, 768),
	Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2532, 1170), Vector2i(2560, 1440), Vector2i(2880, 1800),
]
## In the middle of the view, at each edge of the world, and at the farms.
const PLACES: Array[Vector2] = [
	Vector2(1250, 620), Vector2(40, 456), Vector2(1100, 1070), Vector2(2860, 520), Vector2(1400, 30), Vector2(-3000, 700),
]
const LONGEST_NAME := "Mothwickling"
## Every text that stands in the world is one of these or shorter.
const LINES: PackedStringArray = [
	"Keep still.", LONGEST_NAME + " has found something.", "It cannot move the stone. It looks at you.",
	"It slips into the grass. Stand still and it will come back.",
	"Too quick. It hurries back to its trees, but it still looks this way.",
]

var failures := 0
var _main: Main
var _size: Vector2i
var _covered := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.min_size = Vector2i.ZERO
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", LONGEST_NAME)
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	var words := WorldWords.new()
	_main.world.add_child(words)
	for size in SIZES:
		_size = size
		root.size = size
		await _frames(4)
		for by_touch: bool in [true, false]:
			Prompts.use_device(Prompts.Device.TOUCH if by_touch else Prompts.Device.KEYS, self)
			await _test_words(words)
	_expect(_covered > 100, "without going aside many of them would be covered: %d" % _covered)
	words.free()
	await _test_burrow()
	await _test_player_finds_them()
	_main.free()
	print("words clear: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_words(words: WorldWords) -> void:
	for place in PLACES:
		_main.world.place_player(place)
		_main.session.world_state.set_fact(KeyLine.USED, 0)
		_main.notice.text = StoryGuide.LINES[StoryGuide.FIRST_FRIEND]
		await _frames(4)
		var player := _main.world.player.global_position
		for line in LINES:
			for below: float in [24.0, WorldWords.BELOW, 200.0, WorldWords.EDGE * -2.0]:
				words.text = line
				words.stand_at(player + Vector2(0, below))
				words.show()
				await process_frame
				words.stand_at(player + Vector2(0, below))
				var shown := _on_screen(words)
				var plain := root.canvas_transform * words._plain(player + Vector2(0, below), WorldArt.view_of(words))
				var what := "'%s', %d below %s" % [line, below, place]
				if root.get_visible_rect().encloses(plain):
					_covered += int(_covers().any(func(cover: Rect2) -> bool: return cover.intersects(plain)))
				elif not root.get_visible_rect().grow(-60).has_point(Vector2(root.get_visible_rect().get_center().x, plain.position.y)):
					continue  # What it is about is out of sight.
				_expect(root.get_visible_rect().encloses(shown), "%s is in the window: %s" % [what, shown])
				for cover in _covers():
					_expect(not cover.intersects(shown), "%s at %s is clear of %s" % [what, shown, cover])
				_expect(words.get_visible_line_count() == words.get_line_count(), "%s: all its lines: %d of %d in %s" % [what, words.get_visible_line_count(), words.get_line_count(), words.size])
	words.hide()


## The line from the play with fingers: at the stone, on an upright phone.
func _test_burrow() -> void:
	var burrow := _main.world.get_node("Burrow")
	Prompts.use_device(Prompts.Device.TOUCH, self)
	for size in SIZES:
		_size = size
		root.size = size
		_main.world.place_player(burrow.PLACE + Vector2(0, 60))
		burrow._stuck = true
		await _physics(6)
		var words: WorldWords = burrow._told
		_expect(words.visible and words.text.contains("cannot move"), "the burrow says it: %s" % words.text)
		for cover in _covers():
			_expect(not cover.intersects(_on_screen(words)), "the words of the burrow are clear of %s" % cover)
	# From here the words have to go far, and people stand where they went at first.
	_size = Vector2i(390, 800)
	root.size = _size
	_main.world.place_player(Vector2(912, 600))
	await _physics(6)
	for who: Node2D in get_nodes_in_group(MakingRoom.PEOPLE):
		if who.is_visible_in_tree():
			_expect(not SeeThrough._body_of(who).intersects(burrow._told.get_global_rect()), "the words of the burrow do not stand on %s" % who.name)
	burrow._leave_alone()


## The automatic player sees it when words are covered after all, and is content when not.
func _test_player_finds_them() -> void:
	_size = SIZES[0]
	root.size = _size
	await _frames(4)
	_main.world.place_player(PLACES[0])
	var player: Player = Player.new()
	player.order = {"touch": true}
	root.add_child(player)
	player.hands = player._hands()
	player.hands.enter(_main)
	var words := Label.new()
	words.label_settings = WorldArt.SIGN_LETTERS
	words.text = LINES[2]
	_main.world.add_child(words)
	await _frames(2)
	words.global_position = WorldArt.view_of(words).position + Vector2(60, 300)
	_expect(player.covered_words().is_empty(), "free words are not reported: %s" % player.covered_words())
	for cover: Control in [_main.touch_controls._ring, _main.touch_controls._buttons[&"open_inventory"], _main.notice]:
		_main.notice.text = "Somebody has been here."
		await _frames(2)
		words.global_position = root.canvas_transform.affine_inverse() * (cover.global_position - Vector2(30, 20))
		_expect(player.covered_words().contains(LINES[2]), "words under %s are found: %s" % [cover, player.covered_words()])
	words.free()
	# The words that a play with fingers had covered without telling, where they stood then.
	var burrow := _main.world.get_node("Burrow")
	_main.world.place_player(burrow.PLACE + Vector2(0, 60))
	burrow._stuck = true
	_main.notice.text = ""
	await _physics(6)
	_expect(player.covered_words().is_empty(), "the burrow's words are clear now: %s" % player.covered_words())
	burrow.set_physics_process(false)
	var told: WorldWords = burrow._told
	var before := told._plain(burrow.PLACE + burrow.BELOW, WorldArt.view_of(told))
	told.size = before.size
	told.global_position = before.position
	_expect(player.covered_words().contains("cannot move"), "and are found where they were: '%s'" % player.covered_words())
	burrow.set_physics_process(true)
	burrow._leave_alone()
	player.free()


func _covers() -> Array[Rect2]:
	var covers: Array[Rect2] = []
	var controls: Array[Control] = [_main.notice, _main.prompt, _main.touch_controls._ring]
	controls.append_array(_main.touch_controls._buttons.values())
	for control in controls:
		if control.is_visible_in_tree():
			covers.append(control.get_global_rect())
	return covers


func _on_screen(control: Control) -> Rect2:
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


func _physics(count: int) -> void:
	for frame in count:
		await physics_frame


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL at %d x %d: %s" % [_size.x, _size.y, label])
