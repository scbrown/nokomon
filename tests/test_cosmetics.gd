extends SceneTree

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var main: Main = load("res://src/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.world.set_player_input_enabled(false)
	var ampust: CreatureInstance = main.session.party[0]

	# Only Ampust: it has no attachment points, so nothing can wear a cosmetic.
	main._on_item_action_requested(&"copper_goggles")
	_expect(main.notice.text.begins_with("No companion can wear Copper Goggles"), "refused without a wearer")
	_expect(ampust.cosmetics.is_empty(), "Ampust is unchanged")

	# Other items keep the existing hook.
	main._on_item_action_requested(&"moss_biscuit")
	_expect(main.notice.text == "Used inventory hook: moss_biscuit", "non-cosmetic item unchanged")

	# Befriend a Brackenewt; the goggles go on its head.
	var newt := CreatureInstance.new(load("res://src/data/creatures/brackenewt.tres"), 4)
	main.session.add_friend(newt)
	main._on_item_action_requested(&"copper_goggles")
	_expect(newt.cosmetics == {&"head": &"copper_goggles"}, "Brackenewt wears goggles on its head")
	_expect(main.notice.text == "Brackenewt now wears Copper Goggles.", "wear notice")
	main._on_item_action_requested(&"green_neckerchief")
	_expect(newt.cosmetics.size() == 2 and newt.cosmetics[&"neck"] == &"green_neckerchief", "neckerchief on its neck")

	# The overworld Brackenewt shows both, at its points scaled to the resting sprite.
	var world_newt: VisibleCreature = main.world.creature_named("Brackenewt")
	_expect(world_newt != null and world_newt.cosmetics.size() == 2, "overworld Brackenewt dressed")
	if world_newt != null:
		var rect := world_newt.texture_rect()
		var placed := AttachmentPoints.cosmetic_rects(
			rect, world_newt.creature_texture.get_size(), &"brackenewt", &"idle", 0, world_newt.cosmetics
		)
		var scale := rect.size.y / 32.0
		_expect(placed.size() == 2, "two cosmetics drawn")
		_expect(placed[0][0] == &"copper_goggles", "head drawn first")
		_expect(
			placed[0][1].position.is_equal_approx(rect.position + Vector2(7, 5) * scale),
			"goggles at head [11, 7] minus origin [4, 2]"
		)
		_expect(placed[0][1].size.is_equal_approx(Vector2(9, 4) * scale), "goggles scaled with the sprite")

	# Meeting a dressed companion in battle draws its cosmetics frame by frame.
	var vole := CreatureInstance.new(load("res://src/data/creatures/cindervole.tres"), 4)
	main.session.add_friend(vole)
	main._on_item_action_requested(&"copper_goggles")
	_expect(vole.cosmetics == {&"head": &"copper_goggles"}, "latest companion is dressed")
	_expect(newt.cosmetics.size() == 2, "earlier companion keeps its cosmetics")
	main.world.start_encounter(main.world.creature_named("Cindervole"))
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	var layer: CosmeticLayer = main.battle.actors[1].portrait.cosmetic_layer
	_expect(layer != null and layer.cosmetics == vole.cosmetics, "battle portrait wears the companion's goggles")
	_expect(main.battle.state.active(1).cosmetics == vole.cosmetics, "enemy instance carries cosmetics")
	await process_frame
	_expect(layer != null and layer.size == main.battle.actors[1].portrait.size, "cosmetic layer fills the portrait")
	_expect(
		AttachmentPoints.accessory_texture(&"copper_goggles") == AttachmentPoints.accessory_texture(&"copper_goggles"),
		"accessory texture stays loaded between draws"
	)
	if layer != null:
		layer.frame = 0
		var first: Rect2 = layer.rects()[0][1]
		layer.frame = 1
		var second: Rect2 = layer.rects()[0][1]
		var scale := layer.texture_rect().size.y / 32.0
		_expect(is_equal_approx(first.position.y - second.position.y, scale), "goggles follow the head down one pixel")

	# A wild creature with no dressed companion wears nothing.
	main.battle.hide()
	main.world.start_encounter(main.world.creature_named("Gloamoth"))
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	_expect(main.battle.actors[1].portrait.cosmetic_layer.cosmetics.is_empty(), "wild creature wears nothing")

	# The real USE path with the satchel open: the result is visible there and kept on close.
	main.battle.hide()
	var moss := CreatureInstance.new(load("res://src/data/creatures/mossling.tres"), 4)
	main.session.add_friend(moss)
	main._open_inventory()
	var satchel: InventoryScreen = main.inventory
	satchel._on_category_pressed(InventoryItemDefinition.Category.COSMETICS)
	var goggles_index := -1
	for index in satchel._visible_entries.size():
		if satchel._visible_entries[index].definition.id == &"copper_goggles":
			goggles_index = index
	_expect(goggles_index >= 0, "goggles listed in the cosmetics pocket")
	satchel._select_entry(goggles_index)
	satchel._action_button.pressed.emit()
	_expect(satchel._status_label.text == "Mossling now wears Copper Goggles.", "satchel status shows the wearer")
	main._close_inventory()
	_expect(main.notice.text == "Mossling now wears Copper Goggles.", "result kept on the HUD after closing")
	main._open_inventory()
	main._close_inventory()
	_expect(main.notice.text == "Satchel closed.", "plain close still says so")

	print("cosmetics: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
