extends RefCounted
## The story player's eyes and hands. The eyes read the state of the game; the
## hands only ever press keys, as InputEventKey through Input.parse_input_event,
## the way the platform hands them to the engine. Nothing here calls a function
## of the game that changes it.
##
## Every wait ends when `deadline` has passed, so a step that cannot go on fails
## and never hangs. Whatever can fail returns false.

const WayFinder := preload("way_finder.gd")

const FRAME := 1.0 / 60.0
## A person who presses a key holds it for about this many frames.
const HOLD := 5
const PAUSE := 5
## Frames between two looks at the words in the world.
const GLANCE := 20
## Frames without getting anywhere after which a walk is given up.
const PATIENCE := 240
## Letters a person reads in a second.
const READING_SPEED := 25.0
## Farther away than any room, see _area().
const AT_FARMS := -1
const END_OF_TOWN := Vector2(40, 456)
const WALK_KEYS: Dictionary[Key, Vector2] = {
	KEY_A: Vector2.LEFT, KEY_D: Vector2.RIGHT, KEY_W: Vector2.UP, KEY_S: Vector2.DOWN,
}
const FOCUS_KEYS: Dictionary[Side, Key] = {
	SIDE_LEFT: KEY_LEFT, SIDE_TOP: KEY_UP, SIDE_RIGHT: KEY_RIGHT, SIDE_BOTTOM: KEY_DOWN,
}

var tree: SceneTree
## Null while the start menu is open.
var main: Main
var world: ExplorationWorld
var finder: WayFinder
## Counts the game's own steps of 1/60 s.
var frames := 0
var deadline := 0
## For the broken step: no key arrives any more.
var are_tied := false
## Why the game cannot go on any more, once that is so. Then every wait is over.
var dead_end := ""
## Called when a battle has begun, and must see it through.
var on_battle: Callable
## Called with every new text or screen that is shown.
var on_seen: Callable

## Called when somebody is about to be spoken to and the mark hangs over them.
var on_mark: Callable
## Called now and then while the player walks or waits in the world.
var on_glance: Callable
## Called when something has answered over which no mark hung.
var on_unmarked: Callable

## Answers to pick when they are offered, as parts of the text. Without one the
## first option is taken, which in this game never changes anything.
var answers: PackedStringArray = []
## The names to give next, in order.
var names: PackedStringArray = []
## Asked for a choice about moves; returns the index of the option.
var on_move_choice: Callable

var _held: Dictionary[Key, bool] = {}
## The frame in which a talk was over, after which whoever spoke answers again only a
## moment later.
var _talk_over_at := -1_000_000
var _last_seen := ""
var _is_glancing := false


func _init(scene_tree: SceneTree) -> void:
	tree = scene_tree


## The game has begun; or it is over, with null.
func enter(main_scene: Main) -> void:
	main = main_scene
	world = main.world if main != null else null
	finder = WayFinder.new(world) if main != null else null


# --- Time ---


func frame() -> void:
	await tree.physics_frame
	frames += 1
	if frames % GLANCE == 0 and not _is_glancing and on_glance.is_valid() and main != null and is_free():
		_is_glancing = true
		await on_glance.call()
		_is_glancing = false


func wait(seconds: float) -> void:
	for index in roundi(seconds / FRAME):
		await frame()


func is_late() -> bool:
	return frames >= deadline or not dead_end.is_empty()


## Wait until `check` is true. False when it did not happen in time.
func until(check: Callable, seconds := 10.0) -> bool:
	var end := mini(deadline, frames + roundi(seconds / FRAME))
	while not check.call():
		if frames >= end or not dead_end.is_empty():
			return false
		await frame()
	return true


# --- Keys ---


func press(key: Key, letter := 0) -> void:
	_send(key, true, letter)
	for index in HOLD:
		await frame()
	_send(key, false)
	for index in PAUSE:
		await frame()


func type(text: String) -> void:
	if screen() in [&"naming", &"asking"]:
		await press(KEY_BACKSPACE)
	for letter in text:
		await press(OS.find_keycode_from_string(letter.to_upper()), letter.unicode_at(0))


func _send(key: Key, is_down: bool, letter := 0) -> void:
	if are_tied:
		return
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.unicode = letter if is_down else 0
	event.pressed = is_down
	Input.parse_input_event(event)


func _hold(direction: Vector2) -> void:
	for key in WALK_KEYS:
		var wanted := WALK_KEYS[key].dot(direction) > 0.0
		if wanted != _held.get(key, false):
			_held[key] = wanted
			_send(key, wanted)


func let_go() -> void:
	_hold(Vector2.ZERO)


# --- What is on the screen ---


## battle, naming, line, choice, asking, progress, party, journal, satchel, menu, world, or
## busy when nothing takes a key now.
func screen() -> StringName:
	if main == null:
		return &"menu"
	if naming_box() != null:
		return &"naming"
	if main.dialogue.visible:
		if main.dialogue._entry.visible:
			return &"asking"
		return &"choice" if main.dialogue._options.get_child_count() > 0 else &"line"
	if main.progress.visible:
		return &"progress"
	if main.battle.visible:
		return &"battle"
	if main.party_screen.visible:
		return &"party"
	if main.journal.visible:
		return &"journal"
	if main.inventory.visible:
		return &"satchel"
	var focused := focus()
	if focused != null and focused is BaseButton and focused.is_visible_in_tree():
		return &"menu"
	return &"world" if world.player.input_enabled and not world.get_node("Clinic")._is_fading else &"busy"


func naming_box() -> Control:
	for child in main.dialogue.get_parent().get_children():
		if child is NamingBox and child.visible:
			return child
	return null


func focus() -> Control:
	return tree.root.gui_get_focus_owner()


func is_free() -> bool:
	return screen() == &"world"


## The options that the dialogue box offers now.
func options() -> PackedStringArray:
	var result: PackedStringArray = []
	for button: Button in main.dialogue._options.get_children():
		result.append(button.text)
	return result


# --- Talking ---


## Get through everything that is open until the player can walk again.
func finish_talking(seconds := 60.0) -> bool:
	var end := mini(deadline, frames + roundi(seconds / FRAME))
	while frames < end and dead_end.is_empty():
		match screen():
			&"world":
				# A next line may follow at once.
				await wait(0.1)
				if is_free():
					_talk_over_at = frames
					return true
			&"battle":
				await on_battle.call()
			&"busy":
				await frame()
			&"satchel", &"party", &"journal":
				await press(KEY_ESCAPE)
			_:
				await answer()
	return false


## Read what is open and give one answer to it.
func answer() -> void:
	let_go()
	await _read()
	match screen():
		&"line", &"progress":
			await press(KEY_F)
		&"choice":
			# A person who means it does not press on: a choice that must not be made in
			# passing takes a key only after a pause, see HeldKeys.
			await wait(HeldKeys.SETTLE_SECONDS + 0.05)
			await pick(await _wanted_option())
		&"asking", &"naming":
			await wait(HeldKeys.SETTLE_SECONDS + 0.05)
			if not names.is_empty():
				await type(names[0])
				names.remove_at(0)
			await press(KEY_ENTER)
		&"menu":
			await press(KEY_ENTER)
	await wait(0.1)


## Move to an option with the keys and take it.
func pick(index: int) -> void:
	for attempt in 12:
		if screen() != &"choice" or main.dialogue._selected_option() == index:
			break
		await press(KEY_DOWN if main.dialogue._selected_option() < index else KEY_UP)
	if screen() == &"choice" and main.dialogue._selected_option() == index:
		await press(KEY_F)


func _wanted_option() -> int:
	var offered := options()
	for wanted in answers:
		for index in offered.size():
			if offered[index].containsn(wanted):
				return index
	if on_move_choice.is_valid() and offered[-1].begins_with("Replace "):
		return await on_move_choice.call(offered)
	return 0


## Take the time to read it, and let the player look at it once.
func _read() -> void:
	var words := visible_words()
	if words == _last_seen:
		return
	_last_seen = words
	await on_seen.call()
	if screen() in [&"line", &"choice"]:
		await wait(main.dialogue._message.text.length() / READING_SPEED)


func visible_words() -> String:
	var result := ""
	for label: Label in tree.root.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			result += label.text + "\n"
	return result


# --- Menus ---


## Go to a button with the arrow keys and press it. It is found by the way the
## focus moves, so where it is on the screen does not matter.
func push(button: Control) -> bool:
	if not await focus_on(button):
		return false
	await press(KEY_ENTER)
	return true


func focus_on(button: Control) -> bool:
	for attempt in 40:
		if is_late() or not is_instance_valid(button) or not button.is_visible_in_tree():
			return false
		if button.has_focus():
			return true
		var key := _key_towards(button)
		if key == KEY_NONE:
			return false
		await press(key)
	return false


## The first key on the shortest way of the focus to a button.
func _key_towards(button: Control) -> Key:
	var start := focus()
	if start == null:
		return KEY_DOWN  # Any of them wakes the focus up.
	var first_key: Dictionary[Control, Key] = {start: KEY_NONE}
	var waiting: Array[Control] = [start]
	while not waiting.is_empty():
		var control: Control = waiting.pop_front()
		for side in FOCUS_KEYS:
			var next := control.find_valid_focus_neighbor(side)
			if next == null or first_key.has(next):
				continue
			first_key[next] = FOCUS_KEYS[side] if control == start else first_key[control]
			if next == button:
				return first_key[next]
			waiting.append(next)
	return KEY_NONE


## A visible button under `parent` by a part of its text or its name.
func button_with(parent: Node, text: String) -> Button:
	for button: Button in parent.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and not button.disabled:
			if button.text.containsn(text) or String(button.name).containsn(text):
				return button
	return null


# --- Walking ---


## Walk to within `reach` of a place. Battles and talks on the way are seen
## through. Give a creature to follow it instead.
func walk_to(place: Vector2, reach := 8.0, creature: Node2D = null) -> bool:
	var path: PackedVector2Array = []
	var next_look := 0
	var stuck := 0
	var is_new_to_it := true
	var last := Vector2.INF
	while not is_late():
		if not is_free():
			let_go()
			if not await finish_talking():
				return false
			next_look = 0
			continue
		if _area(place) != _area(world.player.position):
			let_go()
			if not await _go_through_door(_area(place)):
				return false
			next_look = 0
			continue
		var at: Vector2 = world.player.position
		if creature != null:
			if creature.is_away:
				let_go()
				return false
			place = creature.feet()
		if at.distance_to(place) <= reach:
			let_go()
			await frame()
			return true
		stuck = stuck + 1 if at == last else 0
		last = at
		if stuck > PATIENCE:
			let_go()
			return false
		if frames >= next_look:
			finder.look(creature)
			path = finder.way(at, place, maxf(reach, WayFinder.CELL))
			next_look = frames + (30 if creature != null else 90)
			if path.is_empty() or stuck > 20:
				# A way may have opened or closed since the ground was looked at.
				if is_new_to_it:
					is_new_to_it = false
					finder.forget()
					next_look = 0
					continue
				if path.is_empty():
					let_go()
					return false
		while path.size() > 1 and at.distance_to(path[0]) < WayFinder.CELL / 2:
			path.remove_at(0)
		# Close beside its line something may still be in the way, so then keep to it exactly.
		_hold(_direction(path[0] - at, 2.0 if stuck < 10 else 0.0))
		await frame()
	let_go()
	return false


## One of ClinicInside.Area, or AT_FARMS.
func _area(place: Vector2) -> int:
	return AT_FARMS if ExplorationWorld.is_at_farms(place) else int(ClinicInside.area_at(place))


## Take the door that leads to another area, or nearer to it.
func _go_through_door(goal: int) -> bool:
	var here := _area(world.player.position)
	if here == AT_FARMS:
		return await _walk_out(FarmsLayout.at(FarmsLayout.BY_ROAD_END), Vector2.RIGHT)
	if goal == AT_FARMS and here == ClinicInside.Area.OUTSIDE:
		return await _walk_out(END_OF_TOWN, Vector2.LEFT)
	var door: Vector2 = world.CLINIC_DOOR
	if here == ClinicInside.Area.SANCTUARY:
		door = ClinicInside.at(ClinicInside.BY_BACK_STEP)
	elif here == ClinicInside.Area.ROOM:
		var leads_back := goal == ClinicInside.Area.SANCTUARY
		door = ClinicInside.at(ClinicInside.BY_BACK_DOOR if leads_back else ClinicInside.BY_FRONT_DOOR)
	for attempt in 3:
		# Walking up to a door may already lead through it.
		if _area(world.player.position) == here and await walk_to(door, 6.0):
			await press(KEY_F)
		if await until(func() -> bool: return is_free() and _area(world.player.position) != here, 2.0):
			await wait(0.4)  # It is dark for a moment.
			return true
	return false


## Along the road until it is another area.
func _walk_out(by_the_end: Vector2, direction: Vector2) -> bool:
	var here := _area(world.player.position)
	if not await walk_to(by_the_end, 12.0):
		return false
	_hold(direction)
	var is_out := await until(func() -> bool: return _area(world.player.position) != here, 3.0)
	let_go()
	await wait(0.4)  # It is dark for a moment.
	return is_out


## Which keys lead there: none for a side that is closer than one step.
func _direction(way: Vector2, step := 2.0) -> Vector2:
	return Vector2(
		signf(way.x) if absf(way.x) > step else 0.0,
		signf(way.y) if absf(way.y) > step else 0.0
	)


## The small mark over whoever would answer now.
func sees_mark() -> bool:
	return is_free() and (world.get_node("InteractMark") as Node2D).visible


## Walk up to something and press the key there. True once something has opened.
## Tries it from more than one side.
func use(place: Vector2, reach: float) -> bool:
	while _area(place) != _area(world.player.position):
		if not await _go_through_door(_area(place)):
			return false
	for side: Vector2 in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.ZERO]:
		var spot := place + side * reach * 0.7
		if side != Vector2.ZERO and finder.is_solid(spot):
			continue
		if not await walk_to(spot, reach * 0.25):
			continue
		# Whoever has just talked answers again a moment later, unless the player has moved;
		# until then somebody else beside them would.
		var rest := ExplorationWorld.TALKED_SECONDS - (frames - _talk_over_at) * FRAME
		if rest > 0.0:
			await wait(rest + 0.1)
		if not await until(sees_mark, 0.2):
			# Nobody would answer from here, unless the game has forgotten a mark.
			await press(KEY_F)
			if await until(func() -> bool: return not is_free(), 0.5):
				await on_unmarked.call()
				return true
			continue
		await on_mark.call()
		await press(KEY_F)
		if await until(func() -> bool: return not is_free(), 0.5):
			return true
		if is_late():
			return false
	return false
