extends SceneTree
## Saves pictures of asking the Field Journal into an existing folder:
##
##     godot --path . --script res://tests/tools/capture_asking.gd -- <folder> 1280 720 [touch]
##
## Main is not the current scene here, so no save is touched.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")

var _folder: String
var _main: Main


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	var args := DrawSeldom.words()
	_folder = args[0]
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(int(args[1]), int(args[2]))
	if args.has("touch"):
		Prompts.use_device(Prompts.Device.TOUCH, self)
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	await process_frame
	_main._open_inventory()
	_main._on_item_action_requested(FieldJournal.ITEM)
	await _save("1-journal")
	_main.journal._open_ask()
	await _save("2-questions")
	var page := _main.journal._ask
	page._write()
	if args.has("touch"):
		await _save("3-letters")
	page._line.text = "how do I heal my friends"
	page._ask_words()
	await _save("4-hint")
	page._show_more()
	await _save("5-more")
	page._line.text = "where is Antlermoth"
	page._ask_words()
	await _save("6-later")
	page._line.text = "how tall is the moon"
	page._ask_words()
	await _save("7-unknown")
	quit()


func _save(picture_name: String) -> void:
	await create_timer(0.3).timeout
	await DrawSeldom.save(self, _folder.path_join(picture_name + ".png"))
