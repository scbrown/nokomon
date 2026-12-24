extends SceneTree
## Pictures of the habitats in the running game, with a temporary save, into an existing
## folder. Each picture comes from its own start of the main scene.
##
##     godot --path . --resolution 1280x720 --script res://tests/tools/capture_habitats.gd -- <folder> [name...]
##
## Every file is one of SHOTS: a state of the world, a time of the day, and where the
## player stands. With names it takes only those.

const MORNING := 60.0
const DAY := 270.0
const EVENING := 365.0

## name: [state, day, seconds, player, what is open]
const SHOTS := {
	"fernwood-1-calm": ["", 3, DAY, Vector2(1200, 760)],
	"fernwood-2-hunted": ["hunted", 3, DAY, Vector2(1200, 760)],
	"fernwood-3-next-morning": ["hunted a day ago", 3, MORNING, Vector2(1200, 760)],
	"fernwood-4-two-days-later": ["hunted two days ago", 3, DAY, Vector2(1200, 760)],
	"fernwood-5-visitor": ["friends", 3, EVENING, Vector2(1390, 440)],
	"pool-1-choked": ["", 3, DAY, Vector2(1680, 850)],
	"pool-2-freed": ["freed", 3, DAY, Vector2(1680, 850)],
	"pool-3-full": ["spring to the pool", 3, DAY, Vector2(1680, 850)],
	"pool-4-dry": ["spring to the town", 3, DAY, Vector2(1680, 850)],
	"pool-5-visitor": ["friends", 3, EVENING, Vector2(1836, 660)],
	"farms-1-before": ["", 3, DAY, Vector2(-3820, 1040)],
	"farms-2-through": ["through", 3, DAY, Vector2(-3820, 1040)],
	"farms-3-lane": ["lane", 3, DAY, Vector2(-3820, 1040)],
	"pond-1-before": ["", 3, DAY, Vector2(672, 14700)],
	"pond-2-pool-is-dry": ["spring to the town", 3, DAY, Vector2(672, 14700)],
	"icehouse-1-cold": ["", 3, DAY, Vector2(700, 1060)],
	"icehouse-2-fetched": ["ice", 3, DAY, Vector2(740, 1070)],
	"icehouse-3-frost": ["ice and friend", 3, MORNING, Vector2(740, 1070)],
	"stall-1-before": ["", 3, DAY, Vector2(760, 900)],
	"stall-2-all": ["all goods", 3, DAY, Vector2(760, 900)],
	"stall-3-hunted": ["hunted", 3, DAY, Vector2(760, 900)],
	"clinic-1-free": ["", 3, DAY, Vector2(590, 3230)],
	"clinic-2-wild-patient": ["hunted", 3, DAY, Vector2(590, 3230)],
	"journal-1-empty": ["", 3, DAY, Vector2(430, 500), "journal"],
	"journal-2-seen": ["seen", 3, DAY, Vector2(430, 500), "journal"],
}

var _folder: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var words := OS.get_cmdline_user_args()
	_folder = words[0]
	root.size = Vector2i(1280, 720)
	var temporary := DirAccess.create_temp("nokomon_habitat_pictures")
	for shot: String in SHOTS:
		if words.size() == 1 or shot in words:
			await _shoot(shot, temporary.get_current_dir().path_join(shot + ".json"))
	temporary = null
	quit()


func _shoot(shot: String, path: String) -> void:
	var wish: Array = SHOTS[shot]
	var main: Main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(path)
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main.session.clock.day = wish[1]
	_make(main.session, wish[0])
	root.add_child(main)
	main.get_node("Interface/Hud").hide()
	main.session.clock.seconds = wish[2]
	main.session.clock.turned.emit()
	main.world.place_player(wish[3])
	# What lies below the world has its own features, which see that the player is there.
	main.world.player.position = wish[3]
	main.world.player.face("up")
	if wish.size() > 4:
		main.journal.open()
		main.journal.turn_to(main.journal.page_count() - 2)
	await create_timer(1.6).timeout
	root.get_texture().get_image().save_png(_folder.path_join(shot + ".png"))
	main.free()


func _make(session: GameSession, state: String) -> void:
	var facts := session.world_state
	match state:
		"hunted", "hunted a day ago", "hunted two days ago":
			var before := ["hunted", "hunted a day ago", "hunted two days ago"].find(state)
			session.clock.day -= before
			for index in Habitats.HUSHED_FROM:
				Habitats.note_beaten(session, Vector2(1300, 700), &"cindervole")
			session.clock.day += before
		"friends":
			for species: StringName in [&"mossling", &"brackenewt"]:
				session.sanctuary.append(CreatureInstance.new(ContentCatalog.creature(species), 6))
			facts.set_fact(&"pool_snags_cleared", 3)
			facts.set_fact(Habitats.NEWT_JOINED, true)
		"freed":
			facts.set_fact(&"pool_snags_cleared", 3)
			facts.set_fact(Habitats.NEWT_JOINED, true)
		"spring to the pool":
			facts.set_fact(&"pool_snags_cleared", 3)
			facts.set_fact(Habitats.NEWT_JOINED, true)
			facts.set_fact(WaterDecision.FACT, WaterDecision.POOL)
		"spring to the town":
			facts.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
		"through", "lane":
			facts.set_fact(PathDecision.FACT, state)
			facts.set_fact(FarmsLayout.UNDERPASS_BUILT, true)
			facts.set_fact(FarmsLayout.FIELD_LEFT, state == "through")
		"ice":
			facts.set_fact(&"befriended_frazel", true)
		"ice and friend":
			facts.set_fact(&"befriended_frazel", true)
			session.sanctuary.append(CreatureInstance.new(ContentCatalog.creature(&"frazel"), 6))
		"all goods":
			facts.set_fact(&"befriended_frazel", true)
			facts.set_fact(&"pool_snags_cleared", 3)
		"seen":
			facts.set_fact(&"pool_snags_cleared", 3)
			facts.set_fact(PathDecision.FACT, PathDecision.LANE)
			for habitat in Habitats.ALL:
				if habitat != Habitats.POND:
					PlaceNotes.note_look(session, habitat)
			for note: String in ["frogs", "kingcups"]:
				PlaceNotes.note(session, Habitats.POOL, note)
			for note: String in ["finches", "quiet", "back", "sprouts"]:
				PlaceNotes.note(session, Habitats.FERNWOOD, note)
			PlaceNotes.note(session, Habitats.FARMS, "larks")
