extends SceneTree
## On a phone the goal at the top can be read while somebody is under it, by day and by night:
## its letters keep their full strength and get a dark edge. Whoever is under it can still be
## found, because the plate behind the letters lets the world show through.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
## Two phones held sideways and one held upright; then a window where the line is small.
const PHONES: Array[Vector2i] = [Vector2i(844, 390), Vector2i(667, 375), Vector2i(390, 844)]
const WIDE := Vector2i(1280, 720)
## Seconds of the clock.
const HOURS := {"by day": 60.0, "by night": 640.0}
const GOAL := "Clear the choked pool in east Fernwood. Two gold eyes wait."
const CLEARING := Vector2(1400, 560)
## How much the letters stand out from what is right behind them, at the least: what is asked
## of text on the web.
const CONTRAST := 4.5
## So much of the world shows through the plate, at the least.
const SHOWS := 0.6

var failures := 0
var main: Main
## Somebody who can be put under the line, or away from it.
var somebody: Node2D
var _where := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.min_size = Vector2i.ZERO
	Prompts.use_device(Prompts.Device.TOUCH, self)
	for window in PHONES:
		for hour: String in HOURS:
			_where = "%d x %d, %s" % [window.x, window.y, hour]
			await _start(window, HOURS[hour])
			await _test_under_the_line()
			await _test_going_away()
			main.free()
	_where = "%d x %d" % [WIDE.x, WIDE.y]
	await _start(WIDE, HOURS["by night"])
	await _test_small_line()
	main.free()
	Prompts.use_device(Prompts.Device.KEYS, self)
	print("goal over somebody: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_under_the_line() -> void:
	var before := main.notice.get_global_rect()
	_expect(_letters() == 1.0 and _plate() == 1.0, "nobody is under it: letters %.2f, plate %.2f" % [_letters(), _plate()])
	for who: Node2D in [somebody, main.world.player]:
		await _put_under(who)
		_expect(main.notice.visible and main.notice._covers_somebody(), "%s is under it" % who.name)
		_expect(_letters() == 1.0, "over %s the letters keep their strength: %.2f" % [who.name, _letters()])
		_expect(_contrast() >= CONTRAST, "over %s they stand out from their edge: %.1f" % [who.name, _contrast()])
		_expect(1.0 - _plate() >= SHOWS, "%s shows through the plate: %.2f" % [who.name, 1.0 - _plate()])
		_expect(main.notice.get_global_rect().is_equal_approx(before), "the words stay where they are: %s, %s" % [before, main.notice.get_global_rect()])
		await _put_away(who)


## With nobody under it the line is as before, and at its end all of it fades.
func _test_going_away() -> void:
	_expect(_letters() == 1.0 and _plate() == 1.0, "nobody is under it any more: letters %.2f, plate %.2f" % [_letters(), _plate()])
	_expect(main.notice.label_settings == null, "the letters have no edge then")
	await _put_under(somebody)
	main.notice._left = NoticeLine.FADE_SECONDS / 2
	await process_frame
	_expect(_letters() > 0.0 and _letters() < 0.6, "its time is over, and the letters fade: %.2f" % _letters())
	main.notice.text = ""
	await _frames(40)
	_expect(main.notice.text != GOAL or _letters() == 1.0, "the next line is strong again: %.2f" % _letters())


## Large letters are the reason why it may lie over somebody for long. The small line stays whole.
func _test_small_line() -> void:
	await _put_under(somebody)
	_expect(main.notice.scale.y == 1.0 and main.notice._covers_somebody(), "the line is small, and somebody is under it")
	_expect(_letters() == 1.0 and _plate() == 1.0, "it stays whole: letters %.2f, plate %.2f" % [_letters(), _plate()])


## How strongly the letters are drawn, all that fades them counted together.
func _letters() -> float:
	var color: Color = main.notice.get_theme_color("font_color") if main.notice.label_settings == null else main.notice.label_settings.font_color
	return color.a * main.notice.modulate.a * main.notice.self_modulate.a


func _plate() -> float:
	var plate := main.notice.get_theme_stylebox("normal") as StyleBoxTexture
	return plate.modulate_color.a * main.notice.modulate.a * main.notice.self_modulate.a


## Between the letters and the edge that is drawn on every side of them, whatever the world
## is like there. 1 when a side has none.
func _contrast() -> float:
	var settings := main.notice.label_settings
	if settings == null:
		return 1.0
	var least := INF
	var sides := {}
	for index in settings.stacked_shadow_count:
		var edge := settings.get_stacked_shadow_color(index)
		if edge.a == 1.0:
			sides[settings.get_stacked_shadow_offset(index).sign()] = true
			least = minf(least, (_light(settings.font_color) + 0.05) / (_light(edge) + 0.05))
	return least if sides.size() == 8 else 1.0


static func _light(color: Color) -> float:
	var linear := color.srgb_to_linear()
	return 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b


func _put_under(who: Node2D) -> void:
	main.notice.text = GOAL
	# Shown in full from now on.
	main.notice._left = NoticeLine.SECONDS
	var middle := main.world.get_canvas_transform().affine_inverse() * main.notice.get_global_rect().get_center()
	who.global_position += middle - SeeThrough._body_of(who).get_center()
	await process_frame


func _put_away(who: Node2D) -> void:
	who.global_position = CLEARING if who == main.world.player else Vector2(-9000, -9000)
	await process_frame


func _start(window: Vector2i, seconds: float) -> void:
	root.size = window
	main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main.session.clock.seconds = seconds
	main.session.player_position = CLEARING
	root.add_child(main)
	# Nobody else may come under the line, and the view stays.
	main.world._wild.set_physics_process(false)
	main.world.process_mode = Node.PROCESS_MODE_DISABLED
	for who: Node2D in get_nodes_in_group(SeeThrough.SEEN):
		if who != main.world.player:
			who.remove_from_group(SeeThrough.SEEN)
	somebody = Node2D.new()
	somebody.name = "Somebody"
	main.world.add_child(somebody)
	somebody.add_to_group(SeeThrough.SEEN)
	main.notice.text = GOAL
	await _put_away(somebody)
	await _frames(5)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error("%s: %s" % [_where, message])
