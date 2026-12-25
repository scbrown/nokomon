extends SceneTree
## Pictures of what tells a new player where to go next, with the keys, a gamepad and by
## touch: the opening line about the first friend, the goal at the top near the creature it
## names and again after the satchel has closed, the ferns of the lesson from beside them,
## and the goal in the field journal and the pause menu.
##
##     godot --path . --script res://tests/tools/capture_where_next.gd -- <folder>
##
## Main is not the current scene here, so no save file is touched.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
## How each device is used, and at which size: touch on a phone held sideways.
const DEVICES := {
	"keys": [Prompts.Device.KEYS, Vector2i(1280, 720)],
	"gamepad": [Prompts.Device.GAMEPAD, Vector2i(1280, 720)],
	"touch": [Prompts.Device.TOUCH, Vector2i(844, 390)],
}
## On the path west of the pool, where the orange one lives.
const WEST_OF_THE_POOL := Vector2(1290, 840)
## Where somebody stood beside the ferns and waited.
const BESIDE_THE_FERNS := Vector2(1637, 399)

var _folder := ""
var _device := ""
var _main: Main


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	_folder = DrawSeldom.words()[0]
	for device: String in DEVICES:
		_device = device
		root.size = DEVICES[device][1]
		Prompts.use_device(DEVICES[device][0], self)
		await _opening()
		await _goal()
		await _ferns()
		await _asked()
	quit()


## The last line before the familiar is named: the picture is taken anew for each line.
func _opening() -> void:
	await _start({})
	for line in 8:
		await _frames(10)
		if not root.find_children("*", "NamingBox", true, false).is_empty():
			break
		await _save("opening")
		_main.dialogue._answered.emit(-1)
	_main.free()


func _goal() -> void:
	await _start(_facts(true))
	_main.world.place_player(WEST_OF_THE_POOL)
	await _frames(30)
	await _save("goal")
	_main._open_inventory()
	await _frames(10)
	_main._close_inventory()
	await _frames(10)
	await _save("satchel-closed")
	await create_timer(NoticeLine.SECONDS + 1.0).timeout
	await _save("after-satchel")
	_main.free()


func _ferns() -> void:
	await _start(_facts(false))
	_main.world.place_player(BESIDE_THE_FERNS)
	await create_timer(0.6).timeout
	await _save("beside-the-ferns")
	_main.free()


func _asked() -> void:
	await _start(_facts(true))
	_main.world.place_player(WEST_OF_THE_POOL)
	await _frames(10)
	_main._open_inventory()
	_main._on_item_action_requested(FieldJournal.ITEM)
	await _frames(10)
	_main.journal._open_ask()
	var page: AskPage = _main.journal._ask
	page._show_answer(page._asking.answer("Where do I go next?"))
	await _frames(10)
	await _save("where-next")
	page._close()
	_main.journal.hide()
	_main.inventory.hide()
	_main._update_player_input()
	_main.pause.open()
	await _frames(10)
	await _save("pause")
	_main.free()


## A game after the pool and the lesson, or just before the lesson. The green one is a friend,
## so the next is the orange one.
func _facts(glows: bool) -> Dictionary:
	var facts := {
		&"familiar_name": "Wick", &"brackenewt_joined": true, &"pool_snags_cleared": 3,
		ContentCatalog.spawn(&"mossling").fact(): true,
	}
	if glows:
		facts[&"adaptation_glow"] = true
	return facts


func _start(facts: Dictionary) -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	for fact: StringName in facts:
		_main.session.world_state.set_fact(fact, facts[fact])
	if not facts.is_empty():
		_main.session.player_position = WEST_OF_THE_POOL
	root.add_child(_main)
	if not facts.is_empty():
		_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 3))
		_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"brackenewt"), 3))
	await _frames(4)


func _frames(count: int) -> void:
	for frame in count:
		await process_frame


func _save(picture: String) -> void:
	await _frames(4)
	await DrawSeldom.save(self, _folder.path_join("%s-%s.png" % [picture, _device]))
