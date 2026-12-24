extends WorldFeature
## Shows in the world what the habitats remember: how many small animals are about and how
## near they let anybody come, what grows, where the ground is trampled, whose prints lie
## there in the morning, and which friend has come from the sanctuary for the evening.
## Habitats has the rules, SmallLife the animals, and PlaceNotes the words for the journal.
##
## None of this is in anybody's way: nothing here can be battled, and nothing is solid.

const PIXEL := ExplorationWorld.PIXEL
## The player looks around so often.
const LOOK_EVERY := 0.4
const SIGHT := 270.0
## Whoever is farther out of the view does not move. That would draw it all anew.
const OUT_OF_VIEW := 150.0
const REACH := 66.0
## Leaves rustle for the first bird, and not for every one after it.
const RUSTLE_PAUSE := 5.0
const RUSTLE_PITCH := 1.7
const SPLASH_PITCH := 1.7

## Where the small ones like to be, and what they are. The first places fill first.
const FINCHES: Array[Vector2] = [Vector2(1149, 636), Vector2(1290, 600), Vector2(1587, 222), Vector2(1284, 855)]
const FROGS: Array[Vector2] = [Vector2(1548, 690), Vector2(1728, 798), Vector2(1779, 660), Vector2(1608, 801)]
const FROGS_DIVE := Vector2(1665, 700)
const THISTLE_FINCHES: Array[Vector2] = [Vector2(1629, 696), Vector2(1704, 744), Vector2(1731, 639)]
const WAGTAILS: Array[Vector2] = [Vector2(654, 1062), Vector2(561, 1062)]
## At the farms and the pond in source pixels.
const LARKS: Array[Vector2] = [Vector2(612, 236), Vector2(1172, 556), Vector2(420, 612), Vector2(566, 662)]
const LARKS_IN_LANE: Array[Vector2] = [Vector2(612, 236), Vector2(1172, 556), Vector2(488, 610)]
const POND_FROGS: Array[Vector2] = [Vector2(176, 90), Vector2(284, 91), Vector2(140, 91)]
const POND_DIVE := Vector2(0, 34)
const MOORHEN := Vector2(346, 176)
const MOORHEN_HIDES := Vector2(428, 176)

const KINGCUPS: Array[Vector2] = [Vector2(1569, 798), Vector2(1671, 813), Vector2(1539, 750), Vector2(1773, 720), Vector2(1545, 645)]
const THISTLES: Array[Vector2] = [Vector2(1602, 702), Vector2(1680, 750), Vector2(1761, 645), Vector2(1650, 606)]
const BY_THE_ICEHOUSE: Array[Vector2] = [Vector2(594, 1002), Vector2(810, 1005)]
const MELTWATER := Vector2(612, 1035)
const DOORSTEP := Vector2(654, 996)
const POPPIES: Array[Vector2] = [Vector2(362, 566), Vector2(446, 694), Vector2(594, 574), Vector2(626, 692), Vector2(392, 648), Vector2(338, 700), Vector2(414, 556), Vector2(644, 640), Vector2(600, 624)]
const POPPIES_IN_LANE: Array[Vector2] = [Vector2(456, 590), Vector2(522, 646), Vector2(458, 700), Vector2(452, 548), Vector2(520, 560)]
const LILIES: Array[Vector2] = [Vector2(140, 116), Vector2(160, 128), Vector2(300, 118), Vector2(320, 130), Vector2(292, 134)]
const LILY_FLOWERS := [1, 2]

## The middle of the ground that is trampled first, and so on.
const PATCHES: Dictionary[StringName, Array] = {
	Habitats.FERNWOOD: [Vector2(1254, 696), Vector2(1080, 702), Vector2(1428, 636)],
	Habitats.POOL: [Vector2(1497, 660), Vector2(1572, 861), Vector2(1500, 807)],
	Habitats.FARMS: [Vector2(-2640, 1410), Vector2(-2115, 1335), Vector2(-1755, 1140)],
}
const PATCH_SIZE := Vector2(24, 11)

## Where the prints of the small ones lie in the morning, by their upper left corner.
const PRINTS: Dictionary[StringName, Array] = {
	Habitats.FERNWOOD: [Vector2(1128, 702), Vector2(1350, 852)],
	Habitats.POOL: [Vector2(1812, 612), Vector2(1488, 720)],
	Habitats.FARMS: [Vector2(-3180, 402), Vector2(-3720, 378)],
	Habitats.POND: [Vector2(585, 14625), Vector2(804, 14634)],
	Habitats.ICEHOUSE: [Vector2(720, 1062)],
}
const FROG_PRINTS: Array[StringName] = [Habitats.POOL, Habitats.POND]

## Where a friend walks about in the evening, and the way of the prints that are left.
const VISITS: Dictionary[StringName, Rect2] = {
	Habitats.FERNWOOD: Rect2(1260, 336, 150, 45), Habitats.POOL: Rect2(1812, 540, 48, 66),
	Habitats.FARMS: Rect2(-2160, 1605, 180, 105), Habitats.POND: Rect2(420, 14562, 132, 66),
	Habitats.ICEHOUSE: Rect2(588, 1050, 84, 24),
}
const PRINTS_ALONG := 5
const ANY_TRACK := &"moss"

const GREETINGS := {
	"curious": "%s has found the place where it used to sleep, and wants you to see it.",
	"wary": "%s listens to something that you cannot hear. It has seen you, and it stays.",
	"aggressive": "%s has walked once around everything, to see whether it is all still there. It is.",
}
const GOES_BACK := "When it gets dark, it will find its way back to the sanctuary by itself."

var small: Array[SmallAnimal] = []
var visitors: Dictionary[StringName, ClinicGuest] = {}
## What grows and lies there, and the prints.
var _still: Node2D
## What all of it was made from, so that nothing is made anew without need.
var _shown := {}
## Place and note, for whoever comes near it.
var _notable: Array[Array] = []
var _is_stale := true
var _until_look := 0.0
var _rustle := 0.0
var _view := CreatureBehavior.PlayerView.new()


func setup() -> void:
	y_sort_enabled = true
	session.world_state.changed.connect(_on_fact_changed)
	session.clock.turned.connect(_note_stale)
	session.friends_changed.connect(_note_stale)


func _note_stale() -> void:
	_is_stale = true


func _on_fact_changed(key: StringName) -> void:
	Habitats.note_fact(session, key)
	# The time is written with every save, and the journal only says what is here anyway.
	if not String(key).begins_with("journal_") and not String(key).begins_with("clock_"):
		_is_stale = true


func _physics_process(delta: float) -> void:
	# Not before every other feature is set up, for some give a creature rules of its own.
	if _is_stale:
		_is_stale = false
		_show_all()
	if not world.player.input_enabled:
		return
	_rustle = maxf(0.0, _rustle - delta)
	var walks := not world.player.velocity.is_zero_approx()
	for animal in small:
		if WorldArt.is_near_view(self, animal.life.place, OUT_OF_VIEW):
			_move(animal, walks, delta)
	_view.place = world.player.position
	for habitat in visitors:
		_move_visitor(habitat, visitors[habitat], delta)
	_until_look -= delta
	if _until_look <= 0.0:
		_until_look = LOOK_EVERY
		_look_around()


func _move(animal: SmallAnimal, player_walks: bool, delta: float) -> void:
	animal.life.step(delta, world.player.position, player_walks)
	animal.show_life()
	if not animal.life.has_left or _rustle > 0.0:
		return
	_rustle = RUSTLE_PAUSE
	match animal.life.kind:
		SmallLife.Kind.BIRD:
			Sound.play(&"world/leaves", RUSTLE_PITCH)
		SmallLife.Kind.FROG:
			Sound.play(&"world/snag", SPLASH_PITCH)


func _move_visitor(habitat: StringName, guest: ClinicGuest, delta: float) -> void:
	if not WorldArt.is_near_view(self, guest.feet(), OUT_OF_VIEW):
		return
	var from := guest.feet()
	var wanted := guest.behavior_rules.step(delta, from, _view)
	guest.move_feet((from + wanted * delta).clamp(VISITS[habitat].position, VISITS[habitat].end), _view.place, delta)


# --- The friend who is visiting -----------------------------------------------


func mark_over(player_position: Vector2) -> Vector2:
	var guest := _visitor_near(player_position)
	return guest.mark_place() if guest != null else NOBODY


func interact(player_position: Vector2) -> bool:
	var guest := _visitor_near(player_position)
	if guest == null:
		return false
	guest.greet(world.player.position)
	Sound.play_stream(guest.friend.definition.voice)
	var called := guest.friend.nickname
	dialogue.say(called, [GREETINGS[guest.friend.definition.behavior] % called, GOES_BACK])
	return true


func _visitor_near(place: Vector2) -> ClinicGuest:
	for habitat in visitors:
		if visitors[habitat].feet().distance_to(place) <= REACH:
			return visitors[habitat]
	return null


func _show_visitors() -> void:
	for habitat in Habitats.ALL:
		var friend := Habitats.visitor_in(session, habitat)
		var guest: ClinicGuest = visitors.get(habitat)
		if guest != null and guest.friend != friend:
			guest.queue_free()
			visitors.erase(habitat)
			guest = null
		if friend == null:
			continue
		if guest != null:
			guest.set_cosmetics(friend.cosmetics)
			continue
		guest = ClinicGuest.new(friend)
		var home := VISITS[habitat]
		guest.behavior_rules = ClinicGuest.Rules.new(home, session.clock.day)
		guest.stand_at(home.get_center())
		# It comes into sight, and is not suddenly there.
		guest.self_modulate.a = 0.0
		visitors[habitat] = guest
		add_child(guest)


# --- What is there now --------------------------------------------------------


func _show_all() -> void:
	_show_visitors()
	_set_nerves()
	var now := {}
	for habitat in Habitats.ALL:
		now[habitat] = [
			Habitats.small_ones_in(session, habitat), Habitats.nerve_in(session, habitat), Habitats.has_settled(session, habitat),
			Habitats.patches_in(session, habitat), Habitats.sprouts_in(session, habitat), Habitats.flowers_in(session, habitat),
			Habitats.is_picked(session, habitat), PlaceNotes.look_now(session, habitat), _visitor_before(habitat),
		]
	now[&"hour"] = [session.clock.part(), session.clock.is_raining()]
	if now == _shown:
		return
	_shown = now
	_notable.clear()
	if _still != null:
		_still.queue_free()
	_still = Node2D.new()
	_still.y_sort_enabled = true
	add_child(_still)
	_grow_at_the_pool()
	_grow_at_the_farms()
	_grow_elsewhere()
	for habitat in Habitats.ALL:
		_show_ground(habitat)
		_show_prints(habitat)
	_show_small_ones()


## The wild creatures know, too. It is no matter to those who hunt.
func _set_nerves() -> void:
	for creature in world._wild.creatures:
		if creature.behavior_rules != null:
			var habitat := Habitats.at(creature.spawn.position)
			creature.behavior_rules.nerve = Habitats.nerve_in(session, habitat) if not habitat.is_empty() else 1.0


func _grow_at_the_pool() -> void:
	var water := Habitats.water(session)
	var settled := Habitats.has_settled(session, Habitats.POOL)
	if water == Habitats.Water.DRY:
		if settled:
			_grow("habitat_thistle", THISTLES, "thistles")
		return
	if water != Habitats.Water.FREE and water != Habitats.Water.FULL:
		return
	var places := KINGCUPS.slice(0, 3 if water == Habitats.Water.FREE else KINGCUPS.size())
	if Habitats.is_picked(session, Habitats.POOL):
		places.pop_back()
	if settled:
		_grow("habitat_kingcups", places, "kingcups")
	else:
		_grow("habitat_kingcups_young", places)


func _grow_at_the_farms() -> void:
	if not Habitats.has_settled(session, Habitats.FARMS):
		return
	match PathDecision.made(session.world_state):
		PathDecision.THROUGH:
			_grow("habitat_poppies", POPPIES.map(FarmsLayout.at), "poppies")
		PathDecision.LANE:
			_grow("habitat_poppies", POPPIES_IN_LANE.map(FarmsLayout.at), "poppies")


func _grow_elsewhere() -> void:
	var is_day := session.clock.part() == WorldClock.Part.MORNING
	for index in LILIES.size():
		var opens := is_day and index in LILY_FLOWERS
		var pad := WorldArt.generated("habitat_lily_flower" if opens else "habitat_lily")
		var place := PondInside.at(LILIES[index])
		_lay(pad, place - Vector2(pad.get_size() * PIXEL / 2.0).snappedf(PIXEL))
		if opens:
			_notable.append([place, "lilies"])
	if PlaceNotes.look_now(session, Habitats.ICEHOUSE) == "fetched":
		_grow("habitat_kingcups_young", BY_THE_ICEHOUSE)
		_lay(WorldArt.generated("icehouse_puddle"), MELTWATER)


func _show_ground(habitat: StringName) -> void:
	if not PATCHES.has(habitat):
		return
	var places: Array = PATCHES[habitat]
	var trampled := Habitats.patches_in(session, habitat)
	var sprouts := Habitats.sprouts_in(session, habitat)
	for index in places.size():
		var middle: Vector2 = places[index]
		if index < trampled:
			_lay(WorldArt.generated("habitat_trampled"), middle - (PATCH_SIZE * PIXEL / 2.0).snappedf(PIXEL))
			_notable.append([middle, "trampled"])
		elif index < sprouts:
			_grow("habitat_kingcups_young", [middle], "sprouts")
		elif index < Habitats.flowers_in(session, habitat):
			var at_farms := habitat == Habitats.FARMS
			_grow("habitat_poppies" if at_farms else "habitat_foxglove", [middle], "field_flowers" if at_farms else "flowers")


## Only in the morning, before the feet of the day are over them.
func _show_prints(habitat: StringName) -> void:
	if session.clock.part() != WorldClock.Part.MORNING or session.clock.is_raining():
		return
	if Habitats.small_ones_in(session, habitat) > 0:
		# In a dry pool the small ones are goldfinches.
		var is_dry := habitat == Habitats.POOL and Habitats.water(session) == Habitats.Water.DRY
		var picture := WorldArt.generated("habitat_prints_frog" if habitat in FROG_PRINTS and not is_dry else "habitat_prints_bird")
		for corner: Vector2 in PRINTS[habitat].slice(0, ceili(Habitats.small_ones_in(session, habitat) / 2.0)):
			_lay(picture, corner)
	var visitor := _visitor_before(habitat)
	if visitor == null:
		return
	if visitor.definition.id == &"frazel":
		_lay(WorldArt.generated("habitat_frost"), DOORSTEP)
		_notable.append([DOORSTEP, "frost"])
		return
	var kind := visitor.definition.track if not visitor.definition.track.is_empty() else ANY_TRACK
	var home := VISITS[habitat]
	for index in PRINTS_ALONG:
		var part := float(index) / (PRINTS_ALONG - 1)
		var side := 6.0 if index % 2 == 0 else -6.0
		var print := _lay(WorldArt.generated("track_%s" % kind), home.position.lerp(home.end, part) + Vector2(-side, side))
		print.centered = true
		print.flip_h = index % 2 == 0
	_notable.append([home.get_center(), "visited"])


## Who was here on the evening before.
func _visitor_before(habitat: StringName) -> CreatureInstance:
	return Habitats.visitor_on(session, habitat, session.clock.day - 1) if session.clock.day > 1 else null


## Whoever stays where they are goes on with what they do.
func _show_small_ones() -> void:
	var wanted: Array[Array] = []
	var is_dry := Habitats.water(session) == Habitats.Water.DRY
	_want(wanted, &"finch", Habitats.FERNWOOD, FINCHES)
	_want(wanted, &"finch" if is_dry else &"frog", Habitats.POOL, THISTLE_FINCHES if is_dry else FROGS)
	var larks := LARKS_IN_LANE if PathDecision.made(session.world_state) == PathDecision.LANE else LARKS
	_want(wanted, &"lark", Habitats.FARMS, larks.map(FarmsLayout.at))
	_want(wanted, &"frog", Habitats.POND, POND_FROGS.map(PondInside.at))
	_want(wanted, &"wagtail", Habitats.ICEHOUSE, WAGTAILS)
	if not session.clock.is_night():
		wanted.append([&"moorhen", Habitats.POND, PondInside.at(MOORHEN)])
	for animal: SmallAnimal in small.duplicate():
		var same := func(one: Array) -> bool: return one[0] == animal.kind and one[2] == animal.life.spot
		if not wanted.any(same):
			small.erase(animal)
			animal.queue_free()
	for one in wanted:
		var known := small.filter(func(animal: SmallAnimal) -> bool: return animal.kind == one[0] and animal.life.spot == one[2])
		var animal: SmallAnimal = known[0] if not known.is_empty() else _add_small_one(one[0], one[2])
		animal.life.nerve = Habitats.nerve_in(session, one[1])


## So many of the places as there are small ones there now. Birds sleep at night, and in
## the rain they sit in the leaves. Frogs like both.
func _want(wanted: Array[Array], kind: StringName, habitat: StringName, places: Array) -> void:
	if kind != &"frog" and (session.clock.is_night() or session.clock.is_raining()):
		return
	for place: Vector2 in places.slice(0, Habitats.small_ones_in(session, habitat)):
		wanted.append([kind, habitat, place])


func _add_small_one(kind: StringName, place: Vector2) -> SmallAnimal:
	var kinds := {&"frog": SmallLife.Kind.FROG, &"moorhen": SmallLife.Kind.SWIMMER}
	var life := SmallLife.new(kinds.get(kind, SmallLife.Kind.BIRD), place, hash([kind, place]))
	if kind == &"moorhen":
		life.refuge = PondInside.at(MOORHEN_HIDES)
	elif kind == &"frog":
		life.refuge = place + POND_DIVE * PIXEL if PondInside.has_place(place) else FROGS_DIVE
	var animal := SmallAnimal.new(kind, life)
	small.append(animal)
	add_child(animal)
	return animal


func _grow(picture: String, places: Array, note := "") -> void:
	for place: Vector2 in places:
		WorldArt.stand(_still, WorldArt.generated(picture), place)
		if not note.is_empty():
			_notable.append([place, note])


func _lay(picture: Texture2D, corner: Vector2) -> Sprite2D:
	var sprite := WorldArt.lay(_still, picture, corner)
	sprite.z_index = WorldScenery.FLAT_Z
	return sprite


# --- What the player sees of it -----------------------------------------------


## It goes into the next save. Walking about does not write one.
func _look_around() -> void:
	var here := world.player.position
	var habitat := Habitats.at(here)
	if habitat.is_empty():
		return
	if habitat != Habitats.FARMS or _sees_the_field(here):
		PlaceNotes.note_look(session, habitat)
	for thing in _notable:
		if Habitats.at(thing[0]) == habitat and here.distance_to(thing[0]) <= SIGHT:
			PlaceNotes.note(session, habitat, thing[1])
	if Habitats.is_picked(session, habitat):
		PlaceNotes.note(session, habitat, "picked")
	for animal in small:
		if animal.is_seen() and Habitats.at(animal.life.spot) == habitat and here.distance_to(animal.life.place) <= SIGHT:
			_note_small_one(habitat, animal)
	if visitors.has(habitat) and here.distance_to(visitors[habitat].feet()) <= SIGHT:
		PlaceNotes.note(session, habitat, "visitor")
	if Habitats.ease_in(session, habitat) == Habitats.Ease.HUSHED:
		PlaceNotes.note(session, habitat, "quiet")


func _note_small_one(habitat: StringName, animal: SmallAnimal) -> void:
	if habitat != Habitats.POOL or animal.kind != &"finch":
		PlaceNotes.note(session, habitat, {
			&"finch": "finches", &"frog": "frogs", &"lark": "larks", &"moorhen": "moorhen", &"wagtail": "wagtails",
		}[animal.kind])
	match Habitats.ease_in(session, habitat):
		Habitats.Ease.CALM:
			PlaceNotes.note(session, habitat, "back")
		Habitats.Ease.WARY:
			if animal.life.state == SmallLife.State.LEAVE:
				PlaceNotes.note(session, habitat, "wary")


## The look of the farms is that of the field by the bank.
func _sees_the_field(here: Vector2) -> bool:
	return FarmsLayout.area(Rect2(330, 520, 320, 210)).grow(SIGHT).has_point(here)
