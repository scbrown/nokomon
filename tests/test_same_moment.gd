extends SceneTree
## What the world works out in every frame may be found in a cheaper way, but never later:
## the mark, a creature that notices the player, and a tall thing that lets somebody be seen
## all answer in the first frame in which they can. And the cheaper way finds the same as
## the plain one, which asks everybody and looks at everything.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const State := CreatureBehavior.State
const NOWHERE := Vector2(1100, 1000)
const CORIN := Vector2(1014, 501)
const MOVES: Array[StringName] = [&"move_right", &"move_down", &"move_left", &"move_up"]
## Where the player walks about while both ways are compared, and at what time of the day.
const WALKS: Array[Array] = [
	[Vector2(560, 480), 440.0], [Vector2(330, 860), 640.0], [Vector2(1150, 480), 200.0], [Vector2(1500, 800), 500.0],
	[Vector2(1700, 480), 640.0], [Vector2(2100, 500), 200.0], [Vector2(-3040, 440), 520.0], [Vector2(-2500, 1200), 200.0],
	[Vector2(-3200, 1300), 200.0],
]

var failures := 0
var main: Main
var world: ExplorationWorld
var see_through: SeeThrough


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.size = Vector2i(1280, 720)
	main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Soot")
	main.session.world_state.set_fact(&"adaptation_glow", true)
	main.session.world_state.set_fact(FarmsLayout.FOUND, true)
	root.add_child(main)
	world = main.world
	see_through = world.get_node("SeeThrough")
	world._wild._safe_seconds = INF
	await _frames(3)
	await _test_mark()
	await _test_notice()
	await _test_tree()
	await _test_whatever_changes()
	await _test_plain_way()
	main.free()
	print("same moment: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_mark() -> void:
	var mark: InteractMark = world.get_node("InteractMark")
	world.place_player(NOWHERE)
	world.player.face("down")
	await _frames(2)
	_expect(not mark.visible, "nobody answers here")
	# From here on, each wait is one frame: the scripts have run once.
	world.player.position = CORIN + Vector2(0, 50)
	await _frames(1)
	_expect(_is_over_corin(mark), "the mark is there in the first frame: %s" % mark.position)
	world.player.position = NOWHERE
	await _frames(1)
	_expect(not mark.visible, "and gone in the first one without anybody")
	world.player.position = CORIN + Vector2(0, 100)
	world.player.face("left")
	await _frames(1)
	_expect(not _is_over_corin(mark), "from there he answers only whoever looks at him")
	world.player.face("up")
	await _frames(1)
	_expect(_is_over_corin(mark), "whoever turns to him sees it at once")
	world.player.input_enabled = false
	await _frames(1)
	_expect(not mark.visible, "nobody has a mark while the player may not move")
	world.player.input_enabled = true
	await _frames(1)
	_expect(mark.visible, "and then again at once")


func _is_over_corin(mark: InteractMark) -> bool:
	return mark.visible and mark.position.distance_to(WorldArt.over_person(CORIN)) < 9.0


## One step too far away, and one step near enough. The creature was out of sight before.
func _test_notice() -> void:
	for kind: Array in [["Cindervole", State.WATCH, WaryBehavior.NOTICE_DISTANCE], ["Mossling", State.NOTICE, CuriousBehavior.NOTICE_DISTANCE]]:
		var creature := world.creature_named(kind[0])
		world.place_player(Vector2(-3040, 440))
		await _physics(10)
		_expect(not creature.is_in_sight, "%s is out of sight" % kind[0])
		_hold_still(creature)
		var feet := creature.feet()
		world.player.position = feet + Vector2(kind[2] + 1.0, 0)
		await _physics(1)
		_expect(creature.behavior_rules.state == State.WANDER, "%s does not mind the player there" % kind[0])
		world.player.position = feet + Vector2(kind[2] - 1.0, 0)
		await _physics(1)
		_expect(creature.behavior_rules.state == kind[1], "%s notices the player in the same step: %d" % [kind[0], creature.behavior_rules.state])
		_expect(creature.is_in_sight and creature.feet() == feet and creature._sign._state == kind[1], "and shows it, where it stands")
	var moth := world.creature_named("Gloamoth")
	world.player.position = NOWHERE
	await _physics(1)
	world._wild._safe_seconds = 0.0
	world.player.position = moth.spawn.home.get_center()
	await _physics(1)
	_expect(moth.behavior_rules.state == State.STALK, "Gloamoth hunts whoever is in its home from the first step on")
	world._wild._safe_seconds = INF


func _test_tree() -> void:
	var tree := _tall_tree()
	var step := SeeThrough.FADE_SPEED / 60.0
	world._wild.set_physics_process(false)
	world.player.position = tree.global_position + Vector2(0, 60)
	await _physics(20)
	_expect(tree.modulate.a == 1.0, "nobody is behind the tree")
	world.player.position = tree.global_position - Vector2(0, 30)
	await _physics(1)
	_expect(is_equal_approx(tree.modulate.a, 1.0 - step), "it lets the player be seen from the first step on: %f" % tree.modulate.a)
	await _physics(20)
	var low: float = _plain_hiding().get(tree.global_position, 1.0)
	_expect(low <= SeeThrough.OPACITY + 0.001 and is_equal_approx(tree.modulate.a, low), "and stays so: %f" % tree.modulate.a)
	world.player.position = tree.global_position + Vector2(0, 60)
	await _physics(1)
	_expect(is_equal_approx(tree.modulate.a, low + step), "and comes back as soon: %f" % tree.modulate.a)
	await _physics(20)
	var creature := world.creature_named("Mossling")
	var home := creature.position
	creature.position = tree.global_position - Vector2(0, VisibleCreature.GROUND + 12)
	await _physics(1)
	_expect(is_equal_approx(tree.modulate.a, 1.0 - step), "the same for a creature: %f" % tree.modulate.a)
	creature.position = home
	# Far away it still becomes whole.
	world.player.position = tree.global_position - Vector2(0, 30)
	await _physics(20)
	world.player.position = Vector2(-3040, 440)
	await _physics(20)
	_expect(tree.modulate.a == 1.0, "nothing stays see-through behind the player's back")
	world._wild.set_physics_process(true)


## Tall things come, move and go while the player stands there.
func _test_whatever_changes() -> void:
	world._wild.set_physics_process(false)
	world.player.position = NOWHERE
	await _physics(20)
	var texture := (_tall_tree() as Sprite2D).texture
	var front := NOWHERE + Vector2(0, 30)
	var tree := WorldArt.stand(world, texture, front)
	await _physics(1)
	_expect(tree.modulate.a < 1.0, "a new tree does not hide the player for one step")
	tree.position = front + Vector2(0, 600)
	await _physics(20)
	_expect(tree.modulate.a == 1.0, "nor one that has gone away")
	tree.position = front
	await _physics(1)
	_expect(tree.modulate.a < 1.0, "nor one that comes")
	await _physics(20)
	var low: float = _plain_hiding().get(tree.global_position, 1.0)
	_expect(low <= SeeThrough.OPACITY + 0.001 and is_equal_approx(tree.modulate.a, low), "it lets the player through: %f" % tree.modulate.a)
	world.player.z_index = 1
	await _physics(1)
	_expect(is_equal_approx(tree.modulate.a, low + SeeThrough.FADE_SPEED / 60.0), "whoever is drawn over it is in front of it: %f" % tree.modulate.a)
	world.player.z_index = 0
	await _physics(1)
	_expect(is_equal_approx(tree.modulate.a, low), "until they are down again")
	tree.hide()
	await _physics(20)
	_expect(tree.modulate.a == 1.0, "what is not there hides nobody")
	tree.free()
	await _physics(2)
	world._wild.set_physics_process(true)


## In every frame of some walks.
func _test_plain_way() -> void:
	var mark: InteractMark = world.get_node("InteractMark")
	var marks := {}
	var faded := {}
	for walk in WALKS:
		main.session.clock.seconds = walk[1]
		main.session.clock.turned.emit()
		world.place_player(walk[0])
		await _physics(30)
		for frame in 200:
			for index in MOVES.size():
				if frame / 50 == index:
					Input.action_press(MOVES[index])
				else:
					Input.action_release(MOVES[index])
			await process_frame
			var place := _plain_mark()
			if place != world.mark_place():
				_expect(false, "%s: the mark belongs over %s, not %s" % [world.player.position, place, world.mark_place()])
				break
			marks[place] = true
			await physics_frame
			var wanted := _plain_hiding()
			var before := _opacities()
			see_through._physics_process(1.0 / 60.0)
			if not _all_go_to(wanted, before):
				break
			for thing in wanted:
				faded[thing] = true
	for action in MOVES:
		Input.action_release(action)
	_expect(marks.size() > 20, "the walks lead past many who answer: %d" % marks.size())
	_expect(faded.size() > 12, "and behind many things: %d" % faded.size())


## The rule of ExplorationWorld.try_interact(), and everybody is asked: the nearest of all,
## and of those about as near the one most straight ahead.
func _plain_mark() -> Vector2:
	var player := world.player
	var waits := world._wild.who_waits() != null
	var found: Array[Array] = []
	for reach in ExplorationWorld.REACHES:
		var place := player.position + player.ahead() * reach
		for first: bool in [true, false]:
			for feature in world._features:
				if feature.answers_first() != first or feature.answers_last() or first and waits:
					continue
				var mark := feature.mark_over(place)
				if mark != WorldFeature.NOBODY and not found.any(func(other: Array) -> bool: return other[0] == feature and other[1] == mark):
					found.append([feature, mark, feature.answers_from(player.position, place, mark)])
		var creature := world._wild.who_answers(place)
		if creature != null and not found.any(func(other: Array) -> bool: return other[0] == creature):
			found.append([creature, creature.mark_place(), creature.feet()])
	if found.is_empty():
		return world.get_node("Familiar").mark_over(player.position)
	var nearest: float = found.map(func(one: Array) -> float: return player.position.distance_to(one[2])).min()
	var best: Array = []
	var best_ahead := -INF
	for one in found:
		if player.position.distance_to(one[2]) > nearest + ExplorationWorld.ABOUT_AS_NEAR:
			continue
		var way: Vector2 = one[2] - player.position
		var straight := player.ahead().dot(way.normalized()) if not way.is_zero_approx() else 1.0
		if best.is_empty() or straight > best_ahead + 0.01:
			best = one
			best_ahead = straight
	return best[1]


## By the places of all tall things that hide somebody, how much of each may still be drawn:
## all that stands over the same point of somebody lets through together as much as one alone.
## A creature hides only the player.
func _plain_hiding() -> Dictionary:
	var hiding := {}
	var near := Rect2(world.player.global_position - SeeThrough.SIGHT, SeeThrough.SIGHT * 2)
	for who: Node2D in get_nodes_in_group(SeeThrough.SEEN):
		if not near.has_point(who.global_position) or not who.is_visible_in_tree() or who.self_modulate.a == 0.0:
			continue
		var body := SeeThrough._body_of(who)
		var over := {}
		for thing: Node2D in get_nodes_in_group(SeeThrough.TALL) + (_creatures() if who == world.player else []):
			if near.has_point(thing.global_position) and who.global_position.y < thing.global_position.y and who.z_index <= thing.z_index:
				var points := see_through.covered_points(thing, body)
				if not points.is_empty():
					over[thing] = points
		var depth := {}
		for thing: Node2D in over:
			for point: int in over[thing]:
				depth[point] = depth.get(point, 0) + SeeThrough.layers(thing)
		if depth.size() <= SeeThrough.COVERED_AT_MOST:
			continue
		for thing: Node2D in over:
			var deepest := 1
			for point: int in over[thing]:
				deepest = maxi(deepest, depth[point])
			var opacity := 1.0 - pow(1.0 - SeeThrough.OPACITY, 1.0 / deepest)
			hiding[thing.global_position] = minf(hiding.get(thing.global_position, 1.0), opacity)
	return hiding


func _opacities() -> Dictionary:
	var result := {}
	for thing: Node2D in get_nodes_in_group(SeeThrough.TALL):
		result[thing] = thing.modulate.a
	for creature in _creatures():
		result[creature] = creature.modulate.a
	return result


func _creatures() -> Array[Node]:
	return get_nodes_in_group(SeeThrough.SEEN).filter(func(who: Node) -> bool: return who is VisibleCreature and who.self_modulate.a > 0.0)


func _all_go_to(hiding: Dictionary, before: Dictionary) -> bool:
	for thing: Node2D in before:
		var goal: float = hiding.get(thing.global_position, 1.0)
		if thing is VisibleCreature:
			# Whoever is faint by itself needs to fade less.
			goal = minf(1.0, goal / thing.self_modulate.a)
		var wanted := move_toward(before[thing], goal, SeeThrough.FADE_SPEED / 60.0)
		if not is_equal_approx(thing.modulate.a, wanted):
			_expect(false, "%s: opacity %f, not %f" % [thing.global_position, thing.modulate.a, wanted])
			return false
	return true


func _tall_tree() -> Node2D:
	for thing: Node2D in get_nodes_in_group(SeeThrough.TALL):
		if thing is Sprite2D and thing.texture.get_height() > 80 and Rect2(1300, 1000, 100, 200).has_point(thing.global_position):
			return thing
	return null


## Wandering, and in the middle of a long pause.
func _hold_still(creature: VisibleCreature) -> void:
	creature.behavior_rules._walk = 0.0
	creature.behavior_rules._pause = 100.0


func _physics(steps: int) -> void:
	for step in steps:
		await physics_frame


func _frames(frames: int) -> void:
	for frame in frames:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
