extends SceneTree
## Pictures of the icehouse and its Frazel from the running game, into an existing folder:
## (parts: outside, meeting, light, night, battle, journal)
## godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_icehouse.gd -- <folder> [part]

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const Feature := preload("res://src/world/features/icehouse.gd")
const Room := preload("res://src/world/interiors/icehouse_inside.gd")
const State := CreatureBehavior.State

var _main: Main
var _folder: String
## Nothing here touches the real save.
var _saves: DirAccess
var _icehouse: Feature
var _stoat: VisibleCreature


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	_folder = DrawSeldom.words()[0]
	for part in DrawSeldom.words().slice(1):
		await call("_" + part)
	quit()


func _outside() -> void:
	await _start()
	_main.world.place_player(Vector2(690, 1026))
	await _physics(20)
	await _save("1-outside")
	_main.session.clock.seconds = 620.0
	await _physics(20)
	await _save("2-outside-at-night")
	await _start(true)
	_main.world.place_player(Vector2(690, 1026))
	await _physics(20)
	await _save("12-afterwards-outside")
	await _stand(Vector2(150, 150))
	await _save("11-afterwards-inside")


func _meeting() -> void:
	await _start()
	await _stand(Vector2(150, 150))
	await _physics(60)
	await _save("3-lies-flat-in-the-warm-air")
	_icehouse._is_shut = true
	_icehouse._show_door()
	await _until(func() -> bool: return _stoat.behavior_rules.state == State.APPROACH)
	await _physics(50)
	await _save("4-comes-with-the-door-shut")
	Input.action_press("move_right")
	await _physics(24)
	Input.action_release("move_right")
	await _save("5-a-step-too-soon")
	await _until(func() -> bool: return _stoat.behavior_rules.state == State.SETTLED)
	await _physics(40)
	await _save("6-sits-up-beside-the-player")
	await _until(func() -> bool: return _main.dialogue.visible)
	await _physics(10)
	await _save("7-a-paw-on-the-boot")


func _light() -> void:
	await _start()
	_main.session.world_state.set_fact(&"adaptation_glow", true)
	await _stand(Vector2(170, 145))
	_icehouse._is_shut = true
	_icehouse._show_door()
	await _until(func() -> bool: return _icehouse._words.text == Feature.WORDS_LIGHT % "Wick")
	await _save("8-stops-at-the-light")
	await _stand(Vector2(226, 152))
	_icehouse._is_hidden = _icehouse._familiar.send_to(_icehouse, Room.at(Room.IN_HEAP), "idle_left")
	await _until(func() -> bool: return not _icehouse._familiar.companion.visible)
	await _until(func() -> bool: return _stoat.behavior_rules.state == State.APPROACH)
	await _physics(60)
	await _save("9-comes-with-the-light-in-the-sawdust")


func _night() -> void:
	await _start()
	_main.session.clock.seconds = 620.0
	await _stand(Vector2(140, 150))
	await _until(func() -> bool: return _stoat.behavior_rules.state == State.APPROACH)
	await _physics(50)
	await _save("10-at-night-the-door-may-stand-open")


## With a friend of this kind in front, and what its page in the journal then says.
func _battle() -> void:
	await _start(true)
	var frazel := CreatureInstance.new(ContentCatalog.creature(&"frazel"), 7, "Rime")
	_main.session.party.push_front(frazel)
	_main.world.battle([CreatureInstance.new(ContentCatalog.creature(&"mossling"), 6)], BattleState.Kind.WILD)
	await _until(func() -> bool: return _main.battle.menu.get_child_count() > 0)
	await _physics(30)
	await _save("13-in-battle")


func _journal() -> void:
	await _start()
	var journal := _main.session.journal
	journal.note_seen(&"frazel", "frazel")
	journal.note_met(&"frazel", "watched")
	journal.note_watched(&"frazel")
	var frazel := CreatureInstance.new(ContentCatalog.creature(&"frazel"), 4, "Rime")
	_main.session.add_friend(frazel)
	_main.session.note_friends()
	journal.note_battle([frazel] as Array[CreatureInstance], [CreatureInstance.new(ContentCatalog.creature(&"mossling"), 4)] as Array[CreatureInstance], BattleState.Kind.WILD, "forest")
	_main._open_inventory()
	_main._on_item_action_requested(FieldJournal.ITEM)
	for index in FieldJournal.pages().size():
		if FieldJournal.pages()[index].id == &"frazel":
			_main.journal.turn_to(index)
	await _physics(30)
	await _save("14-its-page")


func _start(is_befriended := false) -> void:
	if _main != null:
		_main.free()
	_saves = DirAccess.create_temp("nokomon_pictures")
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_saves.get_current_dir().path_join("save.json"))
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	_main.session.world_state.set_fact(Feature.FOUND, true)
	# Somebody who knows the keys, so that their line is gone.
	_main.session.world_state.set_fact(KeyLine.USED, (1 << KeyLine.KEYS.size()) - 1)
	_main.session.world_state.set_fact(&"befriended_frazel", is_befriended)
	root.add_child(_main)
	await _physics(4)
	_main.world._camera.position_smoothing_enabled = false
	_icehouse = _main.world.get_node("Icehouse")
	_stoat = _main.world._wild.get_node("Frazel")


func _stand(place: Vector2) -> void:
	_main.world.player.position = Room.at(place)
	await _physics(4)
	# Beside the player, as if they had walked here.
	_main.world.get_node("Familiar").companion.position = Room.at(place + Vector2(22, 3))


func _until(done: Callable) -> void:
	for tick in 2400:
		if done.call():
			return
		await _physics(1)
	push_error("it never came")


func _physics(ticks: int) -> void:
	for tick in ticks:
		await physics_frame


func _save(file: String) -> void:
	await process_frame
	await DrawSeldom.save(self, _folder.path_join(file + ".png"))
