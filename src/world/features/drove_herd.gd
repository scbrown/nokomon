extends WorldFeature
## The herd on the old lower path in Fernwood, on some evenings after the answer at the
## farms. DroveWalk says where each of them is; this draws them. Drovewyrm, who goes last,
## is in drove.gd.

const MOST := 5
## Here they know the way, so they let somebody come nearer than at the farms.
const SHY := 100.0
## South of here the trees of the thicket are in front of them.
const BEHIND_TREES: Array[Rect2] = [Rect2(840, 1050, 1080, 300)]
## Hooves have been here. By day this is all there is to see of them.
const PRINTS: Array[Vector2] = [Vector2(1140, 933), Vector2(1341, 927), Vector2(1428, 936), Vector2(1662, 930)]

var _animals: Array[HerdAnimal] = []
var _prints: Array[Sprite2D] = []
## The evening and the round in which they ran away.
var _ran := Vector2i(-1, -1)
## They were heard in this one.
var _heard := Vector2i(-1, -1)
var _run_seconds := 0.0


func setup() -> void:
	y_sort_enabled = true
	for index in PRINTS.size():
		var print_here := WorldArt.stand(self, WorldArt.generated("farm/prints" if index % 2 == 0 else "farm/prints_b"), PRINTS[index])
		# Those of the farms go south.
		print_here.rotation = PI / 2
		print_here.z_index = WorldScenery.FLAT_Z
		_prints.append(print_here)
	for index in MOST:
		var animal := HerdAnimal.new()
		animal.name = "Animal%d" % index
		animal.hides_lights = BEHIND_TREES
		animal.hide()
		add_child(animal)
		_animals.append(animal)
	session.world_state.changed.connect(func(key: StringName) -> void:
		if key == PathDecision.FACT:
			_show_prints()
	)
	_show_prints()


func _show_prints() -> void:
	for print_here in _prints:
		print_here.visible = DroveWalk.passes(PathDecision.made(session.world_state))


func now() -> Vector2i:
	return Vector2i(session.clock.day, DroveWalk.round_of(PathDecision.made(session.world_state), session.clock))


func has_run() -> bool:
	return now().y >= 0 and _ran == now()


## Of those who are there now, the first one, or null.
func first() -> HerdAnimal:
	for animal in _animals:
		if animal.visible:
			return animal
	return null


func _physics_process(delta: float) -> void:
	var goes := PathDecision.made(session.world_state)
	if has_run():
		_run(delta if world.player.input_enabled else 0.0)
		return
	var is_about := now().y >= 0 and Rect2(Vector2.ZERO, ExplorationWorld.WORLD_SIZE).has_point(world.player.position)
	for index in _animals.size():
		if not is_about:
			_animals[index].hide()
			continue
		var step := DroveWalk.step_of(index, goes, session.clock)
		var is_young: bool = index < HerdWalk.WHO[goes].size() and HerdWalk.WHO[goes][index]
		_animals[index].show_step(step, step.place, is_young, session.clock)
	if not is_about:
		return
	for animal in _animals:
		if not animal.visible:
			continue
		if animal.position.distance_to(world.player.position) < SHY:
			_ran = now()
			_run_seconds = 0.0
		elif _heard != now() and WorldArt.is_near_view(self, animal.position, 0.0):
			_heard = now()
			Sound.play(&"world/herd")


## Along the path, away from whoever came too near.
func _run(delta: float) -> void:
	_run_seconds += delta
	for animal in _animals:
		if animal.visible:
			var side := 1.0 if animal.position.x > world.player.position.x else -1.0
			animal.run(Vector2(side, 0), delta, _run_seconds)
