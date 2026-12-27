extends SceneTree
## The cards of a battle with the longest words they can show: a friend with a name of twelve
## letters at level 100 against the species with the longest name, both with every tag, and
## six friends to choose from after a faint. Then the tallest species, Antlermoth, on both
## sides with every tag. Needs a display:
##
##     godot --path . --fixed-fps 60 --script res://tests/tools/capture_battle_cards.gd -- <folder> [size ...] [--touch]
##
## A size is written like 844x390.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const SIZES: PackedStringArray = ["390x844", "844x390", "667x375"]
const LONG_NAME := "Mothwickling"
const FRIENDS: Array[StringName] = [&"ampust", &"drovewyrm", &"mirewarden", &"hodmadross", &"srmimilghel", &"levinback"]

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
		for picture in ["battle-cards", "battle-antlermoth"]:
			_main = load("res://src/main/main.tscn").instantiate()
			_main.session.world_state.set_fact(&"familiar_name", "Soot")
			root.add_child(_main)
			await _frames(10)
			Prompts.use_device(Prompts.Device.TOUCH if by_touch else Prompts.Device.KEYS, self)
			if picture == "battle-cards":
				await _capture_cards()
			else:
				await _capture_tallest()
			_main.free()
	quit()


func _capture_cards() -> void:
	var party: Array[CreatureInstance] = []
	for index in FRIENDS.size():
		party.append(CreatureInstance.new(ContentCatalog.creature(FRIENDS[index]), 100, LONG_NAME if index == 0 else ""))
	_main.session.party = party
	var battle := await _begin(&"hodmadross")
	await _save("battle-cards")
	battle._open_techniques()
	await _save("battle-cards-techniques")
	battle._open_replacements()
	await _save("battle-cards-next")


func _capture_tallest() -> void:
	_main.session.party = [CreatureInstance.new(ContentCatalog.creature(&"antlermoth"), 100)] as Array[CreatureInstance]
	await _begin(&"antlermoth")
	await _save("battle-antlermoth")


func _begin(foe: StringName) -> BattleScreen:
	var opponent := CreatureInstance.new(ContentCatalog.creature(foe), 100)
	_main.world.battle([opponent] as Array[CreatureInstance], BattleState.Kind.WILD)
	var battle := _main.battle
	while battle.menu.get_child_count() == 0 or battle._settling > 0.0:
		await process_frame
	var longest: StatusDefinition
	for status in ContentCatalog.statuses():
		if longest == null or BattleArt.text_width(status.display_name.to_upper()) > BattleArt.text_width(longest.display_name.to_upper()):
			longest = status
	for card in battle.cards:
		card.set_left(6, 6)
		card.set_fresh(true)
		card.set_status(longest.id)
		for stat in BattleCard.STAT_NAMES:
			card.set_stage(stat, -6)
	return battle


func _save(picture: String) -> void:
	await _frames(20)
	await DrawSeldom.save(self, "%s/%s-%s.png" % [_folder, picture, _size])


func _frames(count: int) -> void:
	for frame in count:
		await process_frame
