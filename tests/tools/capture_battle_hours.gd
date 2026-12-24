extends SceneTree
## Battles in the light of the hour and in the rain, in the main scene, into an existing
## folder:
##
##     godot --path . --script res://tests/tools/capture_battle_hours.gd -- <folder>
##
## Words after the folder choose the pictures whose names contain one of them. Main is not
## the current scene here, so no save is touched.

const TOWN := Vector2(1000, 500)
const FOREST := Vector2(1360, 740)
const HOLLOW := Vector2(2350, 512)
const FARMS := FarmsLayout.CORNER + Vector2(1900, 1000)
## Name, day, seconds, where the player stands, and who meets whom.
const SHOTS: Array[Array] = [
	["town-day", 2, 90, TOWN, &"ampust", &"mossling"], ["forest-day", 2, 90, FOREST, &"mossling", &"cindervole"],
	["town-morning", 2, 0, TOWN, &"ampust", &"mossling"], ["forest-morning", 2, 0, FOREST, &"mossling", &"cindervole"],
	["town-evening", 2, 480, TOWN, &"ampust", &"mossling"], ["forest-evening", 2, 480, FOREST, &"mossling", &"cindervole"],
	["town-night", 2, 650, TOWN, &"ampust", &"mossling"], ["forest-night", 2, 650, FOREST, &"ampust", &"kilnvole"],
	["town-rain", 2, 180, TOWN, &"ampust", &"mossling"], ["forest-rain", 2, 180, FOREST, &"brackenewt", &"mossbarrow"],
	["town-night-rain", 3, 640, TOWN, &"galewit", &"srmimilghel"], ["forest-night-rain", 3, 640, FOREST, &"levinback", &"galewit"],
	["farms-evening", 2, 480, FARMS, &"ampust", &"lambcap"], ["farms-night", 2, 650, FARMS, &"mossling", &"sparchin"],
	["farms-night-rain", 3, 640, FARMS, &"galewit", &"ringram"],
	["forest-rain-calm", 2, 180, FOREST, &"brackenewt", &"mossbarrow"],
	["hollow-night-rain", 3, 640, HOLLOW, &"mossling", &"gloamoth"],
	["wide-night", 2, 650, TOWN, &"ampust", &"mossling"],
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var words := OS.get_cmdline_user_args().slice(1)
	root.size = Vector2i(1280, 720)
	for shot in SHOTS:
		if not words.is_empty() and not Array(words).any(func(word: String) -> bool: return shot[0].contains(word)):
			continue
		Settings.shaking_and_flashes = not shot[0].ends_with("calm")
		# Wider than the view, so that the mirror image beside it can be seen.
		root.size = Vector2i(1600, 720) if shot[0].begins_with("wide") else Vector2i(1280, 720)
		var main: Main = load("res://src/main/main.tscn").instantiate()
		main.session.world_state.set_fact(&"familiar_name", "Wick")
		root.add_child(main)
		await process_frame
		main.session.clock.day = shot[1]
		main.session.clock.seconds = shot[2]
		main.session.party[0] = CreatureInstance.new(ContentCatalog.creature(shot[4]), 6)
		main.world.place_player(shot[3])
		main.world.battle([CreatureInstance.new(ContentCatalog.creature(shot[5]), 5)] as Array[CreatureInstance], BattleState.Kind.WILD)
		while main.battle.menu.get_child_count() == 0:
			await process_frame
		for frame in 20:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join("%s.png" % shot[0]))
		main.free()
	quit()
