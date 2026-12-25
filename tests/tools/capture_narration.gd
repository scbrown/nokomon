extends SceneTree
## The four volumes in both menus, and lines while they are spoken, also beside the main story:
## a place, a creature, the evening after a decision, a stone, and Corin before a battle. The
## pack is one of tones that this makes itself. Uses a temporary save only.
##
##     godot --path . --script res://tests/tools/capture_narration.gd -- <folder>

const Tones := preload("res://tests/fixtures/tone_pack.gd")

var _folder: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	var temporary := DirAccess.create_temp("nokomon_capture_narration")
	var here := temporary.get_current_dir()
	var tones := {}
	for line in Narration.lines():
		tones[String(line)] = 3.0
	Tones.write(here.path_join("pack"), tones)
	Sound.use_pack(SoundPack.open(here.path_join("pack")))

	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(here.path_join("save.json"))
	root.add_child(menu)
	menu._show_settings()
	menu._list._open_sound()
	await _save("start-menu")
	Sound.use_pack(null)
	menu._list._close_sound()
	menu._show_settings()
	menu._list._open_sound()
	await _save("start-menu-without-pack")
	menu.free()
	Sound.use_pack(SoundPack.open(here.path_join("pack")))

	var main: Main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	main.world._camera.position_smoothing_enabled = false
	await create_timer(0.4).timeout
	await _save("guide")
	main.pause.open()
	main.pause._list._open_sound()
	await _save("pause-menu")
	main.pause._list._close_sound()
	main.pause._resume()
	main.dialogue.say("Old sluice", load("res://src/world/features/sluice.gd").EXPLANATION)
	await _save("sluice")
	while main.dialogue.visible:
		main.dialogue._answered.emit(-1)
		await process_frame
	for told: Array in [
		["place", Telling.PLACES[&"fernwood"]], ["creature", ContentCatalog.creature(&"lambcap").first_sight],
		["evening", Telling.AFTER.water_town.evening],
	]:
		main.notice.text = told[1]
		await _save("told-" + told[0])
	Sound.stop_speaking()
	main.dialogue.say("The stone", load("res://src/world/features/pond.gd").STONE_LINES)
	await _save("told-stone")
	while main.dialogue.visible:
		main.dialogue._answered.emit(-1)
		await process_frame
	main.world.battle([CreatureInstance.new(ContentCatalog.creature(&"gloamoth"), 2)] as Array[CreatureInstance], BattleState.Kind.RIVAL)
	await create_timer(0.7).timeout
	await _save("told-corin")
	main.free()
	main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	main.session.store = SaveStore.new(here.path_join("save.json"))
	main.session.save()
	main.free()
	menu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(here.path_join("save.json"))
	root.add_child(menu)
	await _save("start-menu-with-a-save")
	menu._show_settings()
	menu._list._open_sound()
	await _save("start-menu-with-a-save-sound")
	menu.free()
	Sound.fall_silent()
	quit()


func _save(picture: String) -> void:
	await create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	print("%s: %s" % [picture, Sound.spoken_line()])
	root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))
