extends SceneTree
## Capture the satchel set in the running game, into an existing folder:
## godot --path . --script tests/tools/capture_satchel.gd -- /tmp/pictures
##
## Writes one picture for each pocket, and the cosmetics worn in the world and in
## battle. Main is not the current scene here, so no save file is touched.

const HATS: Array[StringName] = [&"straw_boater", &"bowler_hat"]
const NECKWEAR: Array[StringName] = [&"knitted_scarf", &"brass_bell_collar"]
const SPECIES: Array[String] = ["Mossling", "Cindervole", "Brackenewt", "Gloamoth"]

var _folder := ""
var _result := OK


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	var main: Main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	await process_frame
	main.world.set_player_input_enabled(false)

	# The new cosmetics have icons but no item files yet, so stand-ins hold them.
	var entries := main.inventory.contents()
	for id: StringName in HATS + NECKWEAR:
		entries.append(InventoryEntry.new(_stand_in(id), 1))
	main.inventory.restore_contents(entries)
	main._open_inventory()
	for category in InventoryScreen.CATEGORIES:
		main.inventory._on_category_pressed(category)
		var pocket := InventoryItemDefinition.category_name(category).to_lower().replace(" ", "-")
		await _save("satchel-%s" % pocket)
	main._close_inventory()

	# The hint at the bottom of the screen would cover the creatures.
	main.prompt.hide()

	# Line the four creatures up below the clinic, on both sides of the player.
	var camera: Camera2D = root.get_camera_2d()
	camera.position_smoothing_enabled = false
	main.world.player.position = Vector2(640, 1030)
	for swap in 2:
		for index in SPECIES.size():
			var creature: VisibleCreature = main.world.creature_named(SPECIES[index])
			creature.position = main.world.player.position + Vector2([-190, -90, 90, 190][index], 0)
			creature.set_cosmetics(_outfit(index + swap))
		await _save("worn-world-%d" % (swap + 1))

	var vole := CreatureInstance.new(load("res://src/data/creatures/cindervole.tres"), 4)
	for id: StringName in _outfit(1).values():
		vole.wear(id)
	main.session.add_friend(vole)
	main.world.dress_creature("Cindervole", vole.cosmetics)
	main.world.start_encounter(main.world.creature_named("Cindervole"))
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	await _save("worn-battle")
	quit(_result)


func _outfit(index: int) -> Dictionary:
	return {&"head": HATS[index % 2], &"neck": NECKWEAR[index % 2]}


func _stand_in(id: StringName) -> InventoryItemDefinition:
	var definition := InventoryItemDefinition.new()
	definition.id = id
	definition.display_name = String(id).capitalize()
	definition.description = "Shown for the picture only."
	definition.category = InventoryItemDefinition.Category.COSMETICS
	definition.can_use = true
	return definition


func _save(picture: String) -> void:
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var saved := root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))
	if saved != OK:
		_result = saved
