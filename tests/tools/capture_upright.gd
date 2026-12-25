extends SceneTree
## The same moments in windows of every shape: the town, a talk, a battle and its lists,
## the party, the journal and the other screens. Needs a display:
##
##     godot --path . --fixed-fps 60 --script res://tests/tools/capture_upright.gd -- <folder> [size ...] [--touch]
##
## A size is written like 390x800.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const SIZES: PackedStringArray = ["390x800", "480x270", "640x360", "1000x700", "1280x720"]

var _folder := ""
var _size := ""
var _main: Main


func _init() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	var arguments := Array(DrawSeldom.words())
	_folder = arguments.pop_front()
	var by_touch := arguments.has("--touch")
	arguments.erase("--touch")
	for size: String in SIZES if arguments.is_empty() else PackedStringArray(arguments):
		_size = size
		root.min_size = Vector2i.ZERO
		root.size = Vector2i(int(size.get_slice("x", 0)), int(size.get_slice("x", 1)))
		await _start()
		if by_touch:
			Prompts.use_device(Prompts.Device.TOUCH, self)
		await _capture()
		_main.free()
	quit()


func _capture() -> void:
	var world := _main.world
	world.place_player(Vector2(700, 520))
	_main.notice.text = StoryGuide.LINES[StoryGuide.FIRST_FRIEND]
	await _save("town")
	world.place_player(Vector2(1014, 570))
	_main.dialogue.say("Corin Vale", ["My mother carried water up from the river all summer. Tonight she can stop."])
	await _save("talk")
	_main.dialogue._answered.emit(-1)
	_main.dialogue.choose(
		"Send the water back to the pool? The mill will stand still for good.", ["Not yet", "Yes, back to the pool"]
	)
	await _save("choice")
	_main.dialogue._answered.emit(0)
	_main.dialogue.ask("Mossling is your friend now. What will you call it?", "Mossling")
	await _save("name")
	_main.dialogue._answered.emit(-1)
	await _frames(3)

	_main.party_screen.open_party()
	_main._update_player_input()
	await _save("party")
	_main.party_screen._show_actions()
	_main.party_screen._open_moves()
	await _save("moves")
	_main._close_party()
	_main._open_inventory()
	await _save("satchel")
	_main._close_inventory()
	_main.journal.open()
	_main._update_player_input()
	await _save("journal")
	_main.journal.hide()
	_main._update_player_input()
	_main.pause.open()
	await _save("pause")
	_main.pause._resume()

	var foe := CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 1)
	world.battle([foe] as Array[CreatureInstance], BattleState.Kind.WILD)
	var battle := _main.battle
	await _until_choice()
	await _save("battle")
	battle._open_techniques()
	await _save("battle-techniques")
	battle._open_party()
	await _save("battle-party")
	battle._go_back.call()
	battle._chosen.emit(battle.state.available_actions(0)[0])
	await _frames(25)
	await _save("battle-turn")
	while battle.visible:
		if battle.menu.get_child_count() > 0:
			battle._chosen.emit(battle.state.available_actions(0)[0])
		await process_frame
	await _frames(100)
	await _save("after-battle")
	while _main.progress.visible or _main.dialogue.visible:
		if _main.dialogue.visible:
			_main.dialogue._answered.emit(0)
		else:
			_main.progress._advance()
		await _frames(3)
	await _battle_again("battle-farms", FarmsLayout.at(Vector2(1100, 640)))
	_main.session.clock.sleep_until(WorldClock.Part.NIGHT)
	await _battle_again("battle-night", Vector2(840, 500))


func _battle_again(picture: String, place: Vector2) -> void:
	_main.world.place_player(place)
	_main.world.battle([CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 1)] as Array[CreatureInstance], BattleState.Kind.WILD)
	await _until_choice()
	await _save(picture)
	_main.battle._chosen.emit(BattleAction.withdraw())
	while _main.battle.visible:
		await process_frame


func _until_choice() -> void:
	while _main.battle.menu.get_child_count() == 0:
		await process_frame


func _start() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Soot")
	root.add_child(_main)
	for species: StringName in [&"mossling", &"brackenewt", &"galewit", &"gloamoth", &"srmimilghel"]:
		_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(species), 6))
	_main.session.party[1].current_hp = 9
	_main.session.party[1].status = &"scorched"
	await _frames(10)


func _save(picture: String) -> void:
	await _frames(20)
	await DrawSeldom.save(self, "%s/%s-%s.png" % [_folder, picture, _size])


func _frames(count: int) -> void:
	for frame in count:
		await process_frame
