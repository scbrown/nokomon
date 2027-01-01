extends RefCounted
## Takes the player to a place, an hour and a weather, for looking only. The game goes on
## from a copy of the save that is thrown away. The real one is left alone, and
## `go back` returns to it.

const COPY := "look.json"
const MAIN := "res://src/main/main.tscn"
const START_MENU := "res://src/ui/start/start_menu.tscn"
const BACK := "back"
const BATTLE := "battle"
const NAME := "Wick"
const SETTLE_SECONDS := 0.4
## The hours of a day in the game and how many seconds of it have passed then. The game itself
## knows only the morning, the evening and the night.
const HOURS: Array[Vector2] = [Vector2(6, 0), Vector2(18, 360), Vector2(22, 540), Vector2(30, 780)]
## So far into a shower it rains in earnest.
const INTO_RAIN := 20.0

var link: Node
## Where the player was: {"save": Dictionary, "store": SaveStore}, or empty.
var _home := {}
## Someone may come from the start menu.
var _is_looking := false
## Kept, because it takes long to read.
var _world: PackedScene


func _init(the_link: Node) -> void:
	link = the_link


func is_looking() -> bool:
	return _is_looking


## The world has not been read yet, and that takes long.
func is_first_time() -> bool:
	return _world == null


## Every place by its name: where the player stands there.
func _places() -> Dictionary[String, Vector2]:
	return {
		"town": Vector2(430, 500), "brassleaf": Vector2(430, 500),
		"clinic": ClinicInside.at(ClinicInside.BY_FRONT_DOOR), "sanctuary": ClinicInside.at(ClinicInside.BY_BACK_STEP),
		"fernwood": Vector2(1300, 500), "forest": Vector2(1300, 500), "pool": Vector2(1480, 620),
		"hollow": Vector2(2050, 510), "farms": FarmsLayout.at(FarmsLayout.BY_ROAD_END),
		"den": DenInside.at(DenInside.BY_WAY_IN), "icehouse": IcehouseInside.at(IcehouseInside.BY_WAY_IN),
		"glade": GladeInside.at(GladeInside.BY_WAY_IN), "pond": PondInside.at(PondInside.BY_WAY_IN),
		"fen": FenInside.at(FenInside.BY_WAY_IN),
	}


func name_of(place: Vector2) -> String:
	if ExplorationWorld.is_at_farms(place):
		return "farms"
	var rooms: Dictionary[String, Callable] = {
		"den": DenInside.has_place, "icehouse": IcehouseInside.has_place, "glade": GladeInside.has_place,
		"pond": PondInside.has_place, "fen": FenInside.has_place,
	}
	for room in rooms:
		if rooms[room].call(place):
			return room
	if place.y > ExplorationWorld.WORLD_SIZE.y:
		return "clinic"
	if place.x >= ExplorationWorld.HOLLOW_X:
		return "hollow"
	return "town" if place.x < ExplorationWorld.SETTLEMENT_RIGHT else "fernwood"


static func hour_of(seconds: float) -> float:
	for index in range(1, HOURS.size()):
		if seconds <= HOURS[index].y:
			return fmod(remap(seconds, HOURS[index - 1].y, HOURS[index].y, HOURS[index - 1].x, HOURS[index].x), 24.0)
	return HOURS[0].x


static func seconds_of(hour: float) -> float:
	hour = fposmod(hour, 24.0)
	if hour < HOURS[0].x:
		hour += 24.0
	for index in range(1, HOURS.size()):
		if hour <= HOURS[index].x:
			return minf(remap(hour, HOURS[index - 1].x, HOURS[index].x, HOURS[index - 1].y, HOURS[index].y), WorldClock.DAY_SECONDS - 1.0)
	return 0.0


## Why there is no way there, or nothing.
func problem(message: Dictionary) -> String:
	var place := _place_in(message)
	if place.begins_with(BATTLE):
		var words := place.split(" ", false)
		var foe := ContentCatalog.creature(StringName(words[1])) if words.size() > 1 else null
		return "Say whom to battle, such as 'battle mossling 5'." if foe == null else ""
	if place == BACK:
		return "" if _is_looking else "Nobody has gone anywhere."
	if place.is_empty() or _find(place) != Vector2.INF:
		return ""
	return "There is no '%s'. There are: %s, x,y, battle and back." % [place, ", ".join(_places().keys())]


static func _place_in(message: Dictionary) -> String:
	return String(message.get("place", "")).strip_edges().to_lower()


## "place" is a name, "x,y", "" for the same spot, "battle mossling 5" or "back".
func go(message: Dictionary) -> Dictionary:
	var why := problem(message)
	if not why.is_empty():
		return link.no(why)
	var place := _place_in(message)
	if place == BACK:
		return await _go_back()
	var words := place.split(" ", false)
	var foe: CreatureDefinition = null
	if place.begins_with(BATTLE):
		foe = ContentCatalog.creature(StringName(words[1]))
		place = ""
	var data := _present()
	if data == null:
		return link.no("The save cannot be read.")
	var to := data.player_position if place.is_empty() else _find(place)
	data.player_position = to
	if data.world.get_fact(Familiar.NAME_FACT, "") == "":
		data.world.set_fact(Familiar.NAME_FACT, NAME)
	_set_clock(data.world, message.get("hour"), message.get("rain"))
	var store := SaveStore.new(link.work + COPY)
	if not store.write(data):
		return link.no(store.notice)
	_is_looking = true
	await _enter(_new_main(store))
	if _main().world.player.position != to:
		# The game wakes nobody behind a door that is still shut. For a look that does not matter.
		_main().world.player.position = to
		_main().world._camera.reset_smoothing()
	if foe != null:
		var level := int(words[2]) if words.size() > 2 else 5
		_main().world.battle([CreatureInstance.new(foe, clampi(level, 1, 99))] as Array[CreatureInstance], BattleState.Kind.WILD)
	await link.get_tree().create_timer(SETTLE_SECONDS, true, false, true).timeout
	return link.yes({"state": link.looks.state()})


func _find(place: String) -> Vector2:
	var numbers := place.split_floats(",")
	if "," in place and numbers.size() == 2:
		return Vector2(numbers[0], numbers[1])
	return _places().get(place, Vector2.INF)


## The game as it is now, as a save. Before the first look it is kept to come back to.
func _present() -> SaveData:
	var main := _main()
	var raw := {}
	var store: SaveStore = null
	if main != null:
		main.session.player_position = main.world.player.position
		raw = main.session._make_save().encode()
		store = main.session.store
	else:
		var saved := SaveStore.new()
		if FileAccess.file_exists(saved.path):
			raw = JSON.parse_string(FileAccess.get_file_as_string(saved.path))
		else:
			var fresh := GameSession.new()
			fresh.party.append(CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5))
			fresh.player_position = Vector2(430, 500)
			raw = fresh._make_save().encode()
	if not _is_looking:
		_home = {"save": raw, "store": store} if main != null else {}
	# There and back again, so that nothing is shared with the game that is left.
	var data := SaveData.decode(JSON.parse_string(JSON.stringify(raw)))
	return data if data.problem == SaveData.Problem.NONE else null


func _go_back() -> Dictionary:
	_is_looking = false
	if _home.is_empty():
		var menu: StartMenu = load(START_MENU).instantiate()
		menu.store = SaveStore.new()
		await _enter(menu)
	else:
		var store: SaveStore = _home.store
		# A game that a test has started may have none.
		if store == null:
			store = SaveStore.new(link.work + COPY)
		if not store.write(SaveData.decode(JSON.parse_string(JSON.stringify(_home.save)))):
			return link.no(store.notice)
		await _enter(_new_main(store))
	return link.yes({"state": link.looks.state()})


func _set_clock(facts: WorldState, hour: Variant, rain: Variant) -> void:
	var clock := WorldClock.from_facts(facts)
	if hour is float or hour is int:
		clock.seconds = seconds_of(hour)
	if rain is bool:
		_find_weather(clock, rain)
	clock.write_facts(facts)


## Each day has its shower at another hour. The hour stays, if there is a day for it, and else it is
## the nearest one with rain.
func _find_weather(clock: WorldClock, rain: bool) -> void:
	var first := clock.day
	var wanted := clock.seconds
	var nearest := INF
	var best := first
	for day in range(first, first + WorldClock.SHOWERS.size()):
		clock.day = day
		var shower := clock.shower()
		var seconds := clampf(wanted, shower.x + INTO_RAIN, shower.y - INTO_RAIN) if rain else wanted
		var away := absf(seconds - wanted)
		if not rain and clock.is_raining():
			continue
		if away < nearest:
			nearest = away
			best = day
			clock.seconds = seconds
	clock.day = best
	if rain:
		var shower := clock.shower()
		clock.seconds = clampf(wanted, shower.x + INTO_RAIN, shower.y - INTO_RAIN)


func _new_main(store: SaveStore) -> Main:
	if _world == null:
		_world = load(MAIN)
	var main: Main = _world.instantiate()
	main.save_store = store
	return main


func _enter(scene: Node) -> void:
	var tree: SceneTree = link.get_tree()
	tree.paused = false
	tree.change_scene_to_node(scene)
	while tree.current_scene != scene or not scene.is_node_ready():
		await tree.process_frame


func _main() -> Main:
	return link.get_tree().current_scene as Main
