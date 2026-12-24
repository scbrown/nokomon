extends SceneTree

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var main: Main = load("res://src/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main.world.set_player_input_enabled(false)
	var ampust: CreatureInstance = main.session.party[0]

	# The first friend can wear something from the start, and so can the familiar.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main._on_item_action_requested(&"copper_goggles")
	var screen := main.party_screen
	_expect(screen.visible, "who wears it?")
	screen._cards[0].pressed.emit()
	_expect(ampust.cosmetics == {&"head": &"copper_goggles"}, "Ampust")
	_expect(main.notice.text == "Ampust now wears the Copper Goggles.", "said by name")
	main._on_item_action_requested(&"copper_goggles")
	screen._familiar_card.pressed.emit()
	_expect(main.session.familiar.cosmetics == {&"head": &"copper_goggles"}, "or the familiar")
	_expect(main.notice.text == "Wick now wears the Copper Goggles. Ampust gave it up.", "one at a time")
	await _test_hand_drawn(main)

	# Befriend a Brackenewt; the goggles go on its head.
	var newt := CreatureInstance.new(load("res://src/data/creatures/brackenewt.tres"), 4)
	main.session.add_friend(newt)
	_give(main, &"copper_goggles", 1)
	_expect(newt.cosmetics == {&"head": &"copper_goggles"}, "Brackenewt wears goggles on its head")
	_expect(main.notice.text == "Brackenewt now wears the Copper Goggles. Wick gave it up.", "wear notice")
	_expect(main.session.familiar.cosmetics.is_empty(), "the familiar gave them up")
	_give(main, &"green_neckerchief", 1)
	_expect(newt.cosmetics.size() == 2 and newt.cosmetics[&"neck"] == &"green_neckerchief", "neckerchief on its neck")

	# They are for looks only: a bare one of the same level is as strong.
	var bare := CreatureInstance.new(newt.definition, newt.level)
	_expect(newt.max_hp() == bare.max_hp() and BattleFighter.new(newt).speed() == BattleFighter.new(bare).speed(), "the same HP and speed")
	_expect(BattleRules.technique_damage(9, newt, ampust) == BattleRules.technique_damage(9, bare, ampust), "the same attack")
	_expect(BattleRules.technique_damage(9, ampust, newt) == BattleRules.technique_damage(9, ampust, bare), "the same defense")

	# Both are drawn at the points of whoever wears them.
	var placed := AttachmentPoints.cosmetic_rects(
		Rect2(10, 20, 96, 96), Vector2(32, 32), &"brackenewt", &"idle", 0, newt.cosmetics
	)
	_expect(placed.size() == 2 and placed[0][0] == &"copper_goggles", "two cosmetics, the head first")
	_expect(placed[0][1] == Rect2(Vector2(10, 20) + Vector2(7, 5) * 3, Vector2(9, 4) * 3), "goggles at head [11, 7] minus origin [4, 2]")

	# A wild creature of the same species wears nothing, in the world and in battle.
	var vole := CreatureInstance.new(load("res://src/data/creatures/cindervole.tres"), 4)
	main.session.add_friend(vole)
	_give(main, &"copper_goggles", 2)
	_expect(vole.cosmetics == {&"head": &"copper_goggles"}, "another companion gets them")
	_expect(newt.cosmetics == {&"neck": &"green_neckerchief"}, "one friend at a time wears them")
	for creature in main.world._creatures:
		_expect(creature.cosmetics.is_empty(), "the wild %s wears nothing" % creature.creature_name)
	main.session.swap_places(0, 2)
	main.world.start_encounter(main.world.creature_named("Cindervole"))
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	_expect(main.battle.state.active(1).definition == vole.definition, "two of the same species")
	_expect(main.battle.state.active(1).cosmetics.is_empty(), "the wild one owns nothing")
	_expect(main.battle.actors[1].portrait.cosmetic_layer.cosmetics.is_empty(), "and is drawn bare")
	var layer: CosmeticLayer = main.battle.actors[0].portrait.cosmetic_layer
	_expect(layer.cosmetics == vole.cosmetics, "the friend wears its goggles")
	await process_frame
	_expect(layer.size == main.battle.actors[0].portrait.size, "cosmetic layer fills the portrait")
	_expect(
		AttachmentPoints.accessory_texture(&"copper_goggles") == AttachmentPoints.accessory_texture(&"copper_goggles"),
		"accessory texture stays loaded between draws"
	)
	layer.animation = &"idle"
	layer.frame = 0
	var first: Rect2 = layer.rects()[0][1]
	layer.frame = 1
	var second: Rect2 = layer.rects()[0][1]
	var scale := layer.texture_rect().size.y / 32.0
	_expect(is_equal_approx(first.position.y - second.position.y, scale), "goggles follow the head down one pixel")
	main.session.swap_places(0, 2)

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
	_expect(main.party_screen.visible and not satchel.visible, "the party screen asks who wears it")
	main.party_screen._cards[3].pressed.emit()
	var result := "Mossling now wears the Copper Goggles. Cindervole gave it up."
	_expect(satchel.visible and satchel._status_label.text == result, "satchel status shows the wearer")
	main._close_inventory()
	_expect(main.notice.text == result, "result kept on the HUD after closing")
	main._open_inventory()
	main._close_inventory()
	_expect(main.notice.text == "Satchel closed.", "plain close still says so")

	print("cosmetics: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Cosmetics on Ampust and Srmimilghel have the pixels of the creatures beside them.
func _test_hand_drawn(main: Main) -> void:
	for id: StringName in [&"ampust", &"srmimilghel"]:
		var friend := CreatureInstance.new(ContentCatalog.creature(id), 6)
		_expect(friend.wear(&"straw_boater") and friend.wear(&"knitted_scarf"), "%s wears a hat and a scarf" % id)
		var guest := ClinicGuest.new(friend)
		_expect(is_equal_approx(guest.cosmetic_pixel() * guest.scale.x, ExplorationWorld.PIXEL), "%s in the sanctuary" % id)
		guest.free()
		var actor := BattleActor.new(BattleState.PLAYER, Vector2.ZERO)
		root.add_child(actor)
		for view_pixel: float in [1.0, 2.0, 3.0, 4.0]:
			actor.view_pixel = view_pixel
			actor.stand(friend)
			await process_frame
			_expect(actor.portrait.cosmetic_layer.rects()[0][1].size == Vector2(13, 7) * 2.0, "%s in battle" % id)
		actor.free()
		var card := PartyCard.new(0)
		root.add_child(card)
		card.show_creature(friend)
		card.size = Vector2(320, 160)
		await process_frame
		var layer := card._portrait.cosmetic_layer
		_expect(layer.rects()[0][1].size == Vector2(13, 7) * 2.0, "%s on its card" % id)
		# The picture without its margins fills the card, and the hat follows it.
		var used := Rect2(friend.definition.battle_texture.get_image().get_used_rect())
		var whole := layer.texture_rect()
		var drawn := Rect2(whole.position + used.position * whole.size / layer.texture_size, used.size * whole.size / layer.texture_size)
		_expect(is_equal_approx(drawn.size.x, PartyCard.PORTRAIT_SIZE) and Rect2(Vector2.ZERO, layer.size).grow(0.1).encloses(drawn), "%s is trimmed: %s" % [id, drawn])
		card.free()


## USE in the satchel, then pick who wears it.
func _give(main: Main, item_id: StringName, place: int) -> void:
	main._on_item_action_requested(item_id)
	main.party_screen._cards[place].pressed.emit()


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
