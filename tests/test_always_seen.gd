extends SceneTree
## The player is always seen: at the lower edge of the world the view goes on over it, so
## that the line with the keys and the controls on the glass lie below the player, and behind
## every tall thing of the world and every creature, however many stand in front of one
## another, enough of the player shows through.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
## Windows: wide, two phones held sideways, and one held upright.
const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(844, 390), Vector2i(667, 375), Vector2i(390, 844)]
const DEVICES := {"keys": Prompts.Device.KEYS, "gamepad": Prompts.Device.GAMEPAD, "touch": Prompts.Device.TOUCH}
## Along the lower edge of town, forest and Hollow, and of the farms.
const ALONG := 120
## What still shows through all that stands in front of a point of the player, at most.
const COVERED := 0.5
## Open ground, where nothing but a creature stands in front of the player.
const MEADOW := Vector2(1380, 540)
## By the stone at the end of the old row, where whoever comes along goes past in front.
const BY_THE_STONE: Array[Vector2] = [Vector2(1000, 890), Vector2(1036, 890)]

var failures := 0
var main: Main
var world: ExplorationWorld


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.min_size = Vector2i.ZERO
	for window in WINDOWS:
		for device: String in DEVICES:
			root.size = window
			await _start()
			Prompts.use_device(DEVICES[device], self)
			await _test_lower_edge("%d x %d, %s" % [window.x, window.y, device])
			main.free()
	root.size = WINDOWS[0]
	await _start()
	await _test_behind_tall_things()
	await _test_behind_creatures()
	await _test_creature_comes_and_goes()
	await _test_guest_leaves()
	main.free()
	for place in BY_THE_STONE:
		await _test_old_row(place)
	Prompts.use_device(Prompts.Device.KEYS, self)
	print("always seen: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Wherever the player can stand at the lower edge, nothing on the glass lies over them.
func _test_lower_edge(label: String) -> void:
	world._camera.position_smoothing_enabled = false
	world._wild.set_physics_process(false)
	var places: Array[Vector2] = []
	for x in range(ALONG / 2, ExplorationWorld.WORLD_SIZE.x, ALONG):
		places.append(Vector2(x, ExplorationWorld.WORLD_SIZE.y))
	for x in range(int(FarmsLayout.AREA.position.x) + ALONG / 2, int(FarmsLayout.AREA.end.x), ALONG * 2):
		places.append(Vector2(x, FarmsLayout.AREA.end.y - 1.0))
	var tried := 0
	for place in places:
		world.place_player(place)
		var feet := world.player.position
		if world._is_blocked(feet):
			continue
		tried += 1
		# The view has come to rest, and so has whatever fades.
		await _physics(75)
		var body := world.get_canvas_transform() * Rect2(feet + TouchControls.BODY.position, TouchControls.BODY.size)
		var window := root.get_visible_rect()
		_expect(body.position.y >= window.position.y and body.end.y <= window.end.y, "%s, %s: the player is in the window: %s" % [label, feet, body])
		for cover in _covers():
			_expect(not cover.get_global_rect().intersects(body), "%s, %s: %s lies over the player" % [label, feet, cover.name])
	_expect(tried > 20, "%s: many places at the edge: %d" % [label, tried])
	_expect(main.prompt.visible, "%s: the line with the keys is there" % label)
	world._wild.set_physics_process(true)


func _covers() -> Array[Control]:
	var covers: Array[Control] = []
	for cover: Control in get_nodes_in_group(WorldWords.COVERS):
		# What has faded lets the player show through.
		if cover.is_visible_in_tree() and cover.modulate.a > 0.5 and cover != main.notice:
			covers.append(cover)
	return covers


## Behind each tall thing, wherever the player can stand there: at most a few points of
## the player are covered by more than COVERED, all that stands in front counted together.
func _test_behind_tall_things() -> void:
	world._wild.set_physics_process(false)
	var see_through: SeeThrough = world.get_node("SeeThrough")
	var tall := _tall_things()
	var tried := 0
	var behind_several := 0
	for thing: Node2D in tall:
		var area := see_through._area(thing)
		for across: float in [0.3, 0.5, 0.7]:
			for up: float in [30.0, area.size.y * 0.35, area.size.y * 0.6]:
				var feet := Vector2(area.position.x + area.size.x * across, thing.global_position.y - up).round()
				if world._inside_world(feet, feet) != feet or world._is_blocked(feet):
					continue
				world.player.position = feet
				# Long enough for every fade to arrive.
				see_through._physics_process(1.0)
				see_through._physics_process(1.0)
				var covered := _covered_points(see_through, tall, feet)
				tried += 1
				if covered[1] > 1:
					behind_several += 1
				_expect(covered[0] <= SeeThrough.COVERED_AT_MOST, "behind %s at %s, %s: %d points of the player are covered" % [
					thing.get_parent().name, thing.global_position, feet, covered[0]
				])
	_expect(tried > 300, "the player stands behind many: %d" % tried)
	_expect(behind_several > 20, "and often behind several at once: %d" % behind_several)
	world._wild.set_physics_process(true)


## Behind each creature, where it lives and on open ground, whichever way it looks: the same
## as behind a tall thing. What stands there too is counted with it.
func _test_behind_creatures() -> void:
	world._wild.set_physics_process(false)
	var see_through: SeeThrough = world.get_node("SeeThrough")
	var guest := _guest_with_hat()
	var covers := {}
	var with_tall := 0
	for creature: VisibleCreature in world._creatures + [guest]:
		creature.show()
		creature.is_in_sight = true
		creature.self_modulate.a = 1.0
		covers[creature.name] = 0
		var home := creature.position
		for place: Vector2 in [home, MEADOW]:
			creature.position = place
			for right: bool in [false, true]:
				creature.look_to(right)
				var area := creature.body()
				for across: float in [0.3, 0.5, 0.7]:
					for up: float in [2.0, 20.0, 40.0]:
						var feet := Vector2(area.position.x + area.size.x * across, creature.global_position.y - up).round()
						world.player.position = feet
						see_through._physics_process(1.0)
						see_through._physics_process(1.0)
						var all := _tall_things()
						var tall := _covered_points(see_through, all, feet)
						all.append(creature)
						var covered := _covered_points(see_through, all, feet)
						with_tall += int(tall[1] > 0 and covered[1] > tall[1])
						covers[creature.name] += int(_points_under(creature) > SeeThrough.COVERED_AT_MOST)
						_expect(covered[0] <= SeeThrough.COVERED_AT_MOST, "behind %s at %s, %s: %d points of the player are covered" % [
							creature.name, place, feet, covered[0]
						])
		creature.position = home
		creature.hide()
	for creature: String in covers:
		_expect(covers[creature] > 0, "%s would hide the player somewhere" % creature)
	_expect(covers.size() > 15, "all creatures are tried: %d" % covers.size())
	_expect(with_tall > 5, "some of them together with something tall: %d" % with_tall)
	guest.free()
	world._wild.show_all()
	world._wild.set_physics_process(true)


## Only whoever hides the player is see-through, only for so long, and one that is faint by
## itself does not vanish.
func _test_creature_comes_and_goes() -> void:
	world._wild.set_physics_process(false)
	var step := SeeThrough.FADE_SPEED / 60.0
	var wide := world.creature_named("Mossbarrow")
	var other := world.creature_named("Mossling")
	for creature: VisibleCreature in [wide, other]:
		creature.show()
		creature.self_modulate.a = 1.0
	wide.position = MEADOW
	other.position = MEADOW + Vector2(0, 12)
	world.player.position = MEADOW + Vector2(0, 90)
	await _physics(30)
	_expect(wide.modulate.a == 1.0 and other.modulate.a == 1.0, "creatures in front of one another stay whole")
	other.hide()
	world.player.position = MEADOW - Vector2(0, 20)
	await _physics(1)
	_expect(is_equal_approx(wide.modulate.a, 1.0 - step), "it lets the player be seen from the first step on: %f" % wide.modulate.a)
	await _physics(30)
	_expect(is_equal_approx(wide.modulate.a, SeeThrough.OPACITY), "and stays so: %f" % wide.modulate.a)
	_expect(wide.self_modulate.a == 1.0, "it can be met as before")
	wide.is_up = true
	await _physics(30)
	_expect(is_equal_approx(wide.modulate.a, SeeThrough.OPACITY), "the same for one that has climbed something")
	wide.is_up = false
	wide.self_modulate.a = AggressiveBehavior.STALK_OPACITY
	await _physics(30)
	_expect(is_equal_approx(wide.modulate.a * wide.self_modulate.a, SeeThrough.OPACITY), "one that stalks the player does not vanish: %f" % wide.modulate.a)
	wide.self_modulate.a = 1.0
	world.player.position = MEADOW + Vector2(0, 90)
	await _physics(30)
	_expect(wide.modulate.a == 1.0, "whole again once the player has gone: %f" % wide.modulate.a)
	# One that goes away for good while it is see-through.
	var guest := _guest_with_hat()
	guest.position = MEADOW
	wide.hide()
	world.player.position = MEADOW - Vector2(0, 20)
	await _physics(30)
	_expect(guest.modulate.a < 1.0, "a friend with a hat lets the player be seen too: %f" % guest.modulate.a)
	guest.free()
	await _physics(2)
	world._wild.set_physics_process(true)


## Those of the old row come and go by an opacity of their own. They let the player be seen
## all the same, from when they set out until the last one is gone.
func _test_old_row(place: Vector2) -> void:
	await _start(true)
	var row: WorldFeature = world.get_node("OldRow")
	world.place_player(RowWalk.HOME + Vector2(-30, 15))
	await _physics(6)
	world.place_player(RowWalk.HOME + Vector2(-100, 15))
	await _physics(2)
	_expect(row._walk != null and row._walkers.size() == 4, "%s: the row sets out" % place)
	if row._walk == null:
		main.free()
		return
	world.place_player(place)
	var hidden := Hidden.new()
	var covering := {}
	var faintest := 1.0
	var came := false
	var went := false
	for frame in 60 * 60:
		await physics_frame
		if main.dialogue.visible:
			main.dialogue._answered.emit(-1)
		if row._walk == null:
			break
		for index in row._walkers.size():
			var walker: VisibleCreature = row._walkers[index]
			if _points_under(walker) > SeeThrough.COVERED_AT_MOST and walker.self_modulate.a == 1.0:
				covering[walker.creature_name] = true
		var first: VisibleCreature = row._walkers[0]
		var opacity := first.modulate.a * first.self_modulate.a
		faintest = minf(faintest, opacity)
		came = came or (row._walk.phase == RowWalk.Phase.WALKS and faintest < 0.1 and is_equal_approx(opacity, 1.0))
		went = came and opacity < 0.1
		_note_hidden(hidden)
	_expect(row._walk == null and main.session.world_state.get_fact(RowWalk.WALKED) == true, "%s: they have all gone past" % place)
	_expect(covering.size() > 1, "%s: several of them stand in front of the player: %s" % [place, covering.keys()])
	_expect(came and went, "%s: the first one comes out of the ferns, and is faint again at the end" % place)
	_expect_seen(hidden, "the old row, %s" % place)
	main.free()


## Friends that fade out while they leave: the first one of a new game, and a new one on
## its way to the clinic.
func _test_guest_leaves() -> void:
	world._wild.set_physics_process(false)
	var wild := world.creature_named("Mossling")
	wild.position = MEADOW
	wild.show()
	wild.self_modulate.a = 1.0
	world.player.position = MEADOW - Vector2(0, 20)
	var joins: WorldFeature = world.get_node("NewFriend")
	main.session.friend_joined.emit(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 6), false)
	joins._enter(joins.Stage.LEAVES)
	await _test_leaving(joins, "a new friend")
	world._wild.show_all()
	world._wild.set_physics_process(true)
	var first: WorldFeature = world.get_node("FirstFriend")
	first._guest = _guest_with_hat()
	world.player.position = MEADOW - Vector2(0, 20)
	first._come_along()
	await _test_leaving(first, "the first friend")


func _test_leaving(feature: WorldFeature, label: String) -> void:
	var hidden := Hidden.new()
	var opacity := 1.0
	var covered := 0
	for frame in 120:
		if feature._guest == null or feature._guest.is_queued_for_deletion():
			break
		var guest: ClinicGuest = feature._guest
		# Close behind it all the way.
		world.player.position = (guest.feet() - Vector2(0, 30)).round()
		await physics_frame
		if not is_instance_valid(guest) or guest.is_queued_for_deletion():
			break
		opacity = guest.modulate.a * guest.self_modulate.a
		covered += int(_points_under(guest) > SeeThrough.COVERED_AT_MOST)
		_note_hidden(hidden)
	_expect(covered > 20, "%s is in front of the player: %d" % [label, covered])
	_expect(opacity < 0.1, "%s has faded out: %f" % [label, opacity])
	_expect_seen(hidden, "%s that leaves" % label)


## For how many steps on end too much of the player was covered, now and at most.
class Hidden extends RefCounted:
	var now := 0
	var longest := 0
	var all := 0


func _note_hidden(hidden: Hidden) -> void:
	var things := _tall_things()
	for who in get_nodes_in_group(SeeThrough.SEEN):
		if who is VisibleCreature and who.is_visible_in_tree():
			things.append(who)
	var covered := _covered_points(world.get_node("SeeThrough"), things, world.player.global_position)
	hidden.now = hidden.now + 1 if covered[0] > SeeThrough.COVERED_AT_MOST else 0
	hidden.longest = maxi(hidden.longest, hidden.now)
	hidden.all += int(hidden.now > 0)


## What hides the player has as long as it takes to fade, and no longer.
func _expect_seen(hidden: Hidden, label: String) -> void:
	var fade := ceili((1.0 - SeeThrough.OPACITY) / SeeThrough.FADE_SPEED * 60.0)
	_expect(hidden.longest <= fade, "%s: the player is hidden for %d steps on end, %d in all" % [label, hidden.longest, hidden.all])


func _guest_with_hat() -> ClinicGuest:
	var friend := CreatureInstance.new(ContentCatalog.creature(&"mossling"), 6)
	friend.cosmetics = {&"head": &"bowler_hat"}
	var guest := ClinicGuest.new(friend)
	guest.name = "Guest"
	guest.position = MEADOW
	world.add_child(guest)
	return guest


## How many points of the player the picture of this creature alone covers.
func _points_under(creature: VisibleCreature) -> int:
	var body := SeeThrough._body_of(world.player)
	var points := 0
	for y in SeeThrough.POINTS.y:
		for x in SeeThrough.POINTS.x:
			points += int(_creature_draws_at(creature, _point(body, x, y)))
	return points


func _point(body: Rect2, x: int, y: int) -> Vector2:
	return body.position + body.size * (Vector2(x, y) + Vector2.ONE / 2) / Vector2(SeeThrough.POINTS)


## Worked out from the picture itself, as VisibleCreature draws it.
func _creature_draws_at(creature: VisibleCreature, point: Vector2) -> bool:
	var place := creature.global_transform.affine_inverse() * point
	if creature._faces_right:
		place.x = -place.x
	var rect := creature.texture_rect()
	var image := creature.creature_texture.get_image()
	return SeeThrough._is_drawn(image, (place - rect.position) * Vector2(image.get_size()) / rect.size)


## How many points of the player are covered by more than COVERED, and by how many
## things in front of them the most covered point is.
func _covered_points(see_through: SeeThrough, tall: Array[Node], feet: Vector2) -> Array[int]:
	var body := SeeThrough._body_of(world.player)
	var covered := 0
	var most := 0
	for y in SeeThrough.POINTS.y:
		for x in SeeThrough.POINTS.x:
			var point := _point(body, x, y)
			var shows := 1.0
			var over := 0
			for thing: Node2D in tall:
				if thing.global_position.y <= feet.y or thing.z_index < world.player.z_index or thing.z_index < 0:
					continue
				if not _draws_at(see_through, thing, point):
					continue
				over += 1
				# A thing with pictures of its own in it draws each of them over the point.
				for layer in _layers(thing):
					shows *= 1.0 - thing.modulate.a * thing.self_modulate.a
			most = maxi(most, over)
			if 1.0 - shows > COVERED:
				covered += 1
	return [covered, most]


func _draws_at(see_through: SeeThrough, thing: Node2D, point: Vector2) -> bool:
	if thing is VisibleCreature:
		return _creature_draws_at(thing, point)
	if not see_through._area(thing).has_point(point):
		return false
	if thing is TileMapLayer:
		return true
	var image: Image = see_through._image(see_through._texture(thing))
	return SeeThrough._is_drawn(image, thing.global_transform.affine_inverse() * point - Vector2(thing.offset))


func _layers(thing: Node2D) -> int:
	if thing is VisibleCreature and not thing.cosmetics.is_empty():
		return 2
	var layers := 1
	for child in thing.get_children():
		if (child is TileMapLayer or child is Sprite2D) and child.visible:
			layers += 1
	return layers


func _tall_things() -> Array[Node]:
	return get_nodes_in_group(SeeThrough.TALL).filter(func(thing: Node2D) -> bool: return thing.is_visible_in_tree())


## Early in the morning whoever has understood Drovewyrm can go ahead of the old row.
func _start(knows_row := false) -> void:
	main = load("res://src/main/main.tscn").instantiate()
	if knows_row:
		var facts := main.session.world_state
		facts.set_fact(WaterDecision.FACT, WaterDecision.POOL)
		facts.set_fact(&"befriended_drovewyrm", true)
		OldTalk.note_heard(OldTalk.DROVEWYRM, facts, OldTalk.pictures(OldTalk.DROVEWYRM, main.session))
		main.session.clock.seconds = 10.0
	main.session.world_state.set_fact(&"familiar_name", "Soot")
	main.session.world_state.set_fact(&"adaptation_glow", true)
	root.add_child(main)
	world = main.world
	await _frames(3)


func _physics(frames: int) -> void:
	for frame in frames:
		await physics_frame


func _frames(frames: int) -> void:
	for frame in frames:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
