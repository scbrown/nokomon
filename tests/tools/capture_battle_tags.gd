extends SceneTree
## A battle where both creatures carry every tag they can have at once: fresh, the status
## with the longest name and all three stages. With the commands, the techniques and the
## choice of who comes in. Needs a display:
##
##     godot --path . --fixed-fps 60 --script res://tests/tools/capture_battle_tags.gd -- <folder> [size ...] [--touch]
##
## A size is written like 844x390.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const SIZES: PackedStringArray = ["390x844", "844x390", "667x375"]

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
		_size = size + ("-touch" if by_touch else "-keys")
		root.min_size = Vector2i.ZERO
		root.size = Vector2i(int(size.get_slice("x", 0)), int(size.get_slice("x", 1)))
		_main = load("res://src/main/main.tscn").instantiate()
		_main.session.world_state.set_fact(&"familiar_name", "Soot")
		root.add_child(_main)
		await _frames(10)
		Prompts.use_device(Prompts.Device.TOUCH if by_touch else Prompts.Device.KEYS, self)
		await _capture()
		_main.free()
	quit()


func _capture() -> void:
	var foe := CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 1)
	_main.world.battle([foe] as Array[CreatureInstance], BattleState.Kind.WILD)
	var battle := _main.battle
	while battle.menu.get_child_count() == 0 or battle._settling > 0.0:
		await process_frame
	var longest: StatusDefinition
	for status in ContentCatalog.statuses():
		if longest == null or BattleArt.text_width(status.display_name.to_upper()) > BattleArt.text_width(longest.display_name.to_upper()):
			longest = status
	for card in battle.cards:
		card.set_fresh(true)
		card.set_status(longest.id)
		for stat in BattleCard.STAT_NAMES:
			card.set_stage(stat, -6)
	await _save("battle-tags")
	battle._open_techniques()
	await _save("battle-tags-techniques")
	battle._open_replacements()
	await _save("battle-tags-next")


func _save(picture: String) -> void:
	await _frames(20)
	await DrawSeldom.save(self, "%s/%s-%s.png" % [_folder, picture, _size])


func _frames(count: int) -> void:
	for frame in count:
		await process_frame
