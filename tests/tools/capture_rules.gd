extends SceneTree
## Saves pictures of the rules that design/verification/rules/README.md closed: what
## USE answers, EXP at the pool, the grown newt at the full pool, the doctor's treat.
##
##     godot --path . --resolution 1280x720 --script res://tests/tools/capture_rules.gd -- <folder>

const Pool := preload("res://src/world/features/pool.gd")

var _folder: String
var _main: Main


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	await process_frame
	await _use(&"honeyed_seed", "1-treat")
	await _use(&"wayfinder_compass", "2-compass")
	await _use(&"copper_scrap", "3-no-use")
	_main._close_inventory()

	_main.session.world_state.set_fact(Pool.SNAGS_CLEARED, 3)
	_main.world.place_player(Pool.ORIGIN + Pool.NEWT_PLACES[3] + Vector2(48, 0))
	await _press(KEY_F)
	while _main.dialogue._options.get_child_count() == 0:
		await _press(KEY_F)
	await _press(KEY_F)
	await create_timer(1.5).timeout
	await _save("4-pool-experience")
	while not _main.world.player.input_enabled:
		await _press(KEY_F)

	_main.session.world_state.set_fact(WaterDecision.FACT, WaterDecision.POOL)
	# The closing scene comes first.
	while _main.world.player.input_enabled:
		await process_frame
	while not _main.world.player.input_enabled:
		if _main.dialogue.visible:
			await _press(KEY_F)
		await process_frame
	# Water is worth four times as much against Ampust, so the new friend leads.
	_main.session.party.reverse()
	_main.session.party[0].level = 9
	_main.session.heal_party()
	var pool_water := _main.world.get_node("PoolWater")
	_main.world.place_player(pool_water.NEWCOMER_PLACE + Vector2(0, 42))
	for tick in 4:
		await physics_frame
	await _press(KEY_F)
	await _menu()
	(_main.battle.menu.get_node("Offer Food") as Button).pressed.emit()
	while not _main.battle._label_of(_main.battle._message).text.contains("want"):
		await process_frame
	await _save("5-grown-newt-refuses-food")
	await _menu()
	(_main.battle.menu.get_node("Withdraw") as Button).pressed.emit()
	await _main.battle.hidden
	await process_frame

	for treat: StringName in [&"moss_biscuit", &"honeyed_seed"]:
		_main.session.inventory.remove_item(treat, 99)
	_main.session.heal_party()
	_main.world.get_node("Clinic")._put_player(ClinicInside.at(Vector2(218, 276)), "up")
	await create_timer(0.5).timeout
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("6-doctors-treat")
	quit()


func _use(item_id: StringName, picture: String) -> void:
	_main._open_inventory()
	var satchel := _main.inventory
	satchel._on_category_pressed(ContentCatalog.item(item_id).category)
	await process_frame
	for index in satchel._visible_entries.size():
		if satchel._visible_entries[index].definition.id == item_id:
			satchel._select_entry(index, true)
	if satchel._action_button.visible:
		satchel._action_button.pressed.emit()
	await _save(picture)


func _menu() -> void:
	while _main.battle.menu.get_child_count() == 0:
		# A refusal waits for a key.
		_main.battle._skips = _main.battle._skips or _main.battle._sign.text.contains("GO ON")
		await process_frame


func _save(picture: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame
