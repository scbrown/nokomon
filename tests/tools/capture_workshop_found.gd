extends SceneTree
## The question of tools/live/game/live_finder.gd above the game, for one workshop and for two, and
## the line in the settings that leads back from "No, do not ask again". The names are made up.
## Nothing is sent: the finder gets what it would have found.
##
##     godot --path . --script res://tests/tools/capture_workshop_found.gd -- <folder>

const Finder := preload("res://tools/live/game/live_finder.gd")
const ATTIC := {"name": "Attic", "host": "workshop.example.home", "port": 443}
const BARN := {"name": "Barn", "host": "workshop.example.home", "port": 8443}
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(844, 390), Vector2i(390, 844)]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	# So that the link has an address and does not look by itself.
	ProjectSettings.set_setting("live/address", "ws://127.0.0.1:1/live")
	change_scene_to_file("res://src/main/main.tscn")
	var link: Node = load("res://tools/live/game/live_link.gd").new()
	root.add_child(link)
	link.set_process(false)
	for size in SIZES:
		root.size = size
		for workshops: Array in [[ATTIC], [ATTIC, BARN]]:
			var some: Array[Dictionary] = []
			some.assign(workshops)
			await create_timer(1.0).timeout
			var question := Finder.Question.new(some)
			link.panel.add_child(question)
			await _take("found-%d" % some.size())
			question._list.cancelled.emit()
	var switch := Finder.Switch.new(link, ATTIC.host)
	# As after that no.
	switch._is_on = false
	link.add_child(switch)
	for size in SIZES:
		root.size = size
		var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
		menu.store = SaveStore.new("user://capture/save.json")
		change_scene_to_node(menu)
		await create_timer(1.0).timeout
		menu._on_picked(StartMenu.SETTINGS)
		await _take("settings")
	Sound.fall_silent()
	quit()


func _take(what: String) -> void:
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join("%s-%dx%d.png" % [what, root.size.x, root.size.y]))
