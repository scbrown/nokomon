extends SceneTree
## The Field Journal: what it learns by which way, what a save keeps, how it fills
## in the running game, and reading it with keys, a gamepad, the mouse and touch.
## Uses temporary saves only.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const FieldNotes := preload("res://src/world/features/field_notes.gd")
const LONGEST_NAME := "Grandmothers"

var failures := 0
var main: Main
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var folder := DirAccess.create_temp("nokomon_journal_test")
	_path = folder.get_current_dir().path_join("save.json")
	_test_pages()
	_test_notes()
	_test_tempers()
	_test_homes()
	_test_hours()
	_test_friends()
	_test_travelling()
	_test_every_page_without_battles()
	_test_decisions()
	_test_old_save()
	_test_friend_by_watching()
	await _test_in_the_world()
	await _test_hours_in_the_world()
	await _test_travelling_in_the_world()
	await _test_reading()
	await _test_room()
	folder = null
	print("field journal: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- Rules ---


func _test_pages() -> void:
	var pages := FieldJournal.pages()
	var ids := pages.map(func(species: CreatureDefinition) -> StringName: return species.id)
	_expect(pages.size() == ContentCatalog.creatures().size(), "one page for each species: %s" % [ids])
	_expect(ids[0] == &"ampust" and ids[-1] == &"antlermoth", "from the first friend to the guardian: %s" % [ids])
	for species in pages:
		if not species.evolves_to.is_empty():
			_expect(ids.find(species.evolves_to) == ids.find(species.id) + 1, "%s is followed by what it becomes" % species.id)
		_expect(FieldJournal.can_befriend(species.id) == (species.id != &"antlermoth"), "%s as a friend" % species.id)
		for affinity in ContentCatalog.affinities():
			var factor := BattleRules.effectiveness_against(affinity.id, species)
			_expect(FieldJournal.hurt_by(species).has(affinity) == (factor > 1.0), "%s and %s" % [species.id, affinity.id])
			_expect(FieldJournal.resists(species).has(affinity) == (factor < 1.0), "%s resists %s" % [species.id, affinity.id])


func _test_notes() -> void:
	var journal := FieldJournal.new(WorldState.new())
	var lines: PackedStringArray = []
	journal.noted.connect(func(line: String) -> void: lines.append(line))
	_expect(journal.seen_count() == 0 and not journal.has_seen(&"mossling"), "it begins empty")
	journal.note_seen(&"mossling", "mossling")
	journal.note_seen(&"mossling", "pool")
	_expect(journal.has_seen(&"mossling") and journal.where(&"mossling") == "Just east of town", "where: " + journal.where(&"mossling"))
	_expect(journal.how(&"mossling") == FieldJournal.NOT_MET, "seen, not met")
	_expect(lines.size() == 1, "said once: %s" % [lines])
	journal.note_friends([_creature(&"galewit")])
	_expect(journal.how(&"galewit") == FieldJournal.WAYS["watched"], "won by keeping still: " + journal.how(&"galewit"))
	lines.clear()
	journal.note_met(&"mossling", "came")
	journal.note_met(&"mossling", "reached")
	_expect(journal.how(&"mossling") == FieldJournal.WAYS["came"], "the first meeting counts")
	_expect(not journal.has_watched(&"mossling") and not journal.has_battled(&"mossling"), "seeing teaches nothing else")
	journal.note_watched(&"mossling")
	_expect(journal.has_watched(&"mossling") and not journal.has_battled(&"mossling"), "watching teaches how it lives")
	journal.note_battle([_creature(&"ampust")], [_creature(&"gloamoth")], BattleState.Kind.RIVAL, "town")
	_expect(journal.has_battled(&"ampust") and journal.has_battled(&"gloamoth"), "a battle teaches about both sides")
	_expect(journal.has_seen(&"gloamoth") and journal.how(&"gloamoth") == FieldJournal.WAYS["rival"], "and the rival shows his")
	_expect(not journal.has_watched(&"gloamoth") and not journal.is_full(&"gloamoth"), "but not how it lives")
	_expect(not journal.has_seen(&"cindervole"), "who did not come out stays unknown")
	lines.clear()
	journal.note_battle([_creature(&"ampust")], [_creature(&"gloamoth")], BattleState.Kind.WILD, "forest")
	_expect(lines.is_empty(), "nothing new, no word: %s" % [lines])
	journal.note_battle([], [_creature(&"antlermoth")], BattleState.Kind.GUARDIAN, "hollow")
	journal.note_watched(&"antlermoth")
	_expect(journal.is_full(&"antlermoth"), "the page of the guardian is full without friendship")


## The temper takes a few battles, on either side, and a full page does not wait for it.
func _test_tempers() -> void:
	var facts := WorldState.new()
	var journal := FieldJournal.new(facts)
	var lines: PackedStringArray = []
	journal.noted.connect(func(line: String) -> void: lines.append(line))
	var battle := func() -> void:
		journal.note_battle([_creature(&"ampust")], [_creature(&"mossling"), _creature(&"mossling")], BattleState.Kind.WILD, "forest")
	for count in FieldJournal.BATTLES_TO_KNOW - 1:
		battle.call()
	journal.note_friends([_creature(&"mossling")])
	_expect(not journal.knows_temper(&"mossling") and journal.is_full(&"mossling"), "two of a kind count once, and the page is full without it")
	lines.clear()
	battle.call()
	_expect(journal.knows_temper(&"mossling") and journal.knows_temper(&"ampust"), "then both sides are known")
	_expect(lines.size() == 1 and lines[0].contains("the temper of Mossling and Ampust."), "said once: %s" % [lines])
	battle.call()
	_expect(lines.size() == 1 and journal.battles(&"mossling") == FieldJournal.BATTLES_TO_KNOW, "and nothing after that")
	journal.note_battle([], [_creature(&"antlermoth")], BattleState.Kind.GUARDIAN, "hollow")
	_expect(journal.knows_temper(&"antlermoth"), "the guardian is battled only once")
	# A save from before the battles were counted.
	facts.set_fact(&"journal_battled_gloamoth", true)
	_expect(journal.battles(&"gloamoth") == 1 and not journal.knows_temper(&"gloamoth"), "one battle at least")


## How rare it is and where it lives, for every species.
func _test_homes() -> void:
	_expect(FieldJournal.home_of(ContentCatalog.creature(&"cindervole")) == "Common, in the forest and by the railway.", "common")
	_expect(FieldJournal.home_of(ContentCatalog.creature(&"ampust")) == "Rare, in ruins and in dry grass.", "rare")
	for species in FieldJournal.pages():
		for place in species.habitat:
			_expect(FieldJournal.HABITATS.has(place), "%s: words for %s" % [species.id, place])


## What the night and the rain change stands there only once it was seen.
func _test_hours() -> void:
	var journal := FieldJournal.new(WorldState.new())
	var lines: PackedStringArray = []
	journal.noted.connect(func(line: String) -> void: lines.append(line))
	_expect(journal.hours(&"cindervole").is_empty(), "nothing before it was seen")
	journal.note_hour(&"cindervole", "shelters")
	journal.note_hour(&"cindervole", "shelters")
	_expect(lines.size() == 1 and lines[0].contains("Cindervole") and lines[0].contains("rain"), "said once: %s" % [lines])
	_expect(not journal.hours(&"cindervole").contains("sleeps"), "one habit does not tell the other")
	journal.note_hour(&"cindervole", "asleep")
	_expect(journal.hours(&"cindervole").begins_with("It sleeps at night. It sits out the rain"), "both: " + journal.hours(&"cindervole"))
	_expect(journal.hours(&"mossling").is_empty(), "nor does one species tell of another")
	_expect(not journal.has_watched(&"cindervole"), "and seeing it asleep is not watching it")
	for spawn in ContentCatalog.spawns():
		for habit: Array in [["asleep", spawn.sleeps != 0], ["shelters", spawn.rain_shelter != Vector2.ZERO], ["gentle", spawn.gentle != 0]]:
			if habit[1]:
				journal.note_hour(spawn.creature, habit[0])
				_expect(not journal.hours(spawn.creature).contains("  ") and not journal.hours(spawn.creature).contains("{"), "%s: %s" % [spawn.creature, journal.hours(spawn.creature)])
	_expect(journal.hours(&"gloamoth") == "It hunts nobody at night, and only comes to look.", "Gloamoth: " + journal.hours(&"gloamoth"))


func _test_friends() -> void:
	var session := GameSession.new()
	session.party.append(_creature(&"ampust"))
	session.note_friends()
	var journal := session.journal
	_expect(journal.has_befriended(&"ampust") and journal.has_watched(&"ampust"), "who lives with one knows how it lives")
	_expect(journal.how(&"ampust") == FieldJournal.WAYS["company"], "how: " + journal.how(&"ampust"))
	_expect(not journal.is_full(&"ampust"), "a battle is missing")
	journal.note_battle([session.party[0]], [], BattleState.Kind.WILD, "forest")
	_expect(journal.is_full(&"ampust"), "and now the page is full")
	session.add_friend(_creature(&"mossbarrow"))
	session.note_friends()
	_expect(journal.how(&"mossbarrow") == FieldJournal.WAYS["grew"], "a grown friend: " + journal.how(&"mossbarrow"))


## A long way with a friend tells what a battle would, and says so once.
func _test_travelling() -> void:
	var journal := FieldJournal.new(WorldState.new())
	var lines: PackedStringArray = []
	journal.noted.connect(func(line: String) -> void: lines.append(line))
	var party: Array[CreatureInstance] = [_creature(&"mossling"), _creature(&"mossling")]
	journal.note_friends(party)
	lines.clear()
	_expect(not journal.note_travel(party, FieldJournal.TRAVEL_SECONDS - 1), "not yet")
	_expect(not journal.knows_what_hurts(&"mossling") and lines.is_empty(), "two of a kind do not count twice")
	party.append(_creature(&"galewit"))
	_expect(journal.note_travel(party, 1), "now")
	_expect(journal.knows_what_hurts(&"mossling") and not journal.has_battled(&"mossling"), "known without a battle")
	_expect(not journal.knows_what_hurts(&"galewit"), "whoever came later is not")
	_expect(journal.is_full(&"mossling") and lines.size() == 2, "the page is full, and it says so: %s" % [lines])
	_expect(lines[0].contains("what hurts Mossling"), "what was learned: %s" % [lines])
	lines.clear()
	journal.note_travel(party, 10)
	journal.note_battle([party[0]], [], BattleState.Kind.WILD, "forest")
	_expect(lines.is_empty() and journal.has_battled(&"mossling"), "a battle afterwards has nothing new to tell: %s" % [lines])
	_expect(not journal.knows_what_hurts(&"ampust"), "nobody else is known by it")


## Whoever can be won without a battle has a page that can be filled without one. The
## others need a battle for their friendship, and that battle tells the rest.
func _test_every_page_without_battles() -> void:
	var peaceful: Array[StringName] = []
	for species in FieldJournal.pages():
		var needs_battle := species.recruitment != null and species.observation == null \
			and species.recruitment.kind == RecruitmentCondition.Kind.CALM_THEN_TREAT
		if FieldJournal.form_before(species.id) != null or not FieldJournal.can_befriend(species.id) or needs_battle:
			continue
		peaceful.append(species.id)
		var journal := FieldJournal.new(WorldState.new())
		var party: Array[CreatureInstance] = [_creature(species.id)]
		journal.note_friends(party)
		_expect(not journal.is_full(species.id), "%s: friendship alone is not all" % species.id)
		journal.note_travel(party, FieldJournal.TRAVEL_SECONDS)
		_expect(journal.is_full(species.id), "%s: full without a battle" % species.id)
	peaceful.sort_custom(func(one: StringName, other: StringName) -> bool: return String(one) < String(other))
	_expect(peaceful == ([&"ampust", &"brackenewt", &"drovewyrm", &"frazel", &"galewit", &"gloamoth", &"hodmadross", &"lambcap", &"mossling", &"tarrier"] as Array[StringName]), "friends without a battle: %s" % [peaceful])


func _test_decisions() -> void:
	var facts := WorldState.new()
	var journal := FieldJournal.new(facts)
	facts.set_fact(&"pool_snags_cleared", 2)
	_expect(journal.decisions().is_empty(), "two snags are no decision")
	facts.set_fact(&"pool_snags_cleared", 3)
	facts.set_fact(&"guardian_calmed", true)
	facts.set_fact(&"water_goes_to", "pool")
	_expect(_ids(journal) == [&"pool_cleared", &"guardian_faced", &"water_to_pool"], "in order: %s" % [_ids(journal)])
	facts.set_fact(&"water_goes_to", "town")
	_expect(_ids(journal)[-1] == &"water_to_town", "the other end of the choice")


func _ids(journal: FieldJournal) -> Array:
	return journal.decisions().map(func(decision: DecisionDefinition) -> StringName: return decision.id)


## A game from before the journal, and one that has it.
func _test_old_save() -> void:
	var session := _new_session()
	session.party.append(_creature(&"ampust"))
	session.world_state.set_fact(&"befriended_mossling", true)
	session.world_state.set_fact(&"brackenewt_joined", true)
	session.world_state.set_fact(&"rival_beaten", true)
	session.world_state.set_fact(&"guardian_calmed", true)
	_expect(session.save(), "saved")
	var later := _new_session()
	_expect(later.continue_game(), "continued")
	later.note_friends()
	var journal := later.journal
	_expect(journal.has_befriended(&"mossling") and journal.where(&"mossling") == "Just east of town", "an old friendship")
	_expect(journal.has_befriended(&"brackenewt") and journal.where(&"brackenewt") == FieldJournal.PLACES["pool"], "an old kindness")
	for species: StringName in [&"gloamoth", &"cindervole", &"srmimilghel", &"antlermoth"]:
		_expect(journal.has_battled(species), "an old battle with %s" % species)
	_expect(journal.is_full(&"antlermoth"), "the guardian")
	_expect(not journal.has_seen(&"mirewarden"), "and nothing that did not happen")
	journal.note_watched(&"cindervole")
	_expect(later.save(), "saved again")
	var last := _new_session()
	last.continue_game()
	_expect(last.journal.has_watched(&"cindervole"), "a save keeps the notes")
	DirAccess.remove_absolute(_path)


## Nobody battled this Gloamoth, and the journal does not say so after any save.
func _test_friend_by_watching() -> void:
	var session := _new_session()
	session.party.append(_creature(&"ampust"))
	session.note_friends()
	session.journal.note_seen(&"gloamoth", "gloamoth")
	session.add_friend(_creature(&"gloamoth"))
	session.world_state.set_fact(&"befriended_gloamoth", true)
	session.save()
	var later := _new_session()
	later.continue_game()
	later.note_friends()
	_expect(later.journal.how(&"gloamoth") == FieldJournal.WAYS["watched"], "how: " + later.journal.how(&"gloamoth"))
	_expect(later.journal.has_befriended(&"gloamoth") and not later.journal.has_battled(&"gloamoth"), "a friend without a battle")
	DirAccess.remove_absolute(_path)


func _new_session() -> GameSession:
	var session := GameSession.new()
	session.store = SaveStore.new(_path)
	return session


# --- In the running game ---


func _test_in_the_world() -> void:
	await _start(SaveStore.new(_path))
	var journal := main.session.journal
	_expect(journal.seen_count() == 1, "a new game knows the first friend only: %d" % journal.seen_count())
	var last_tab := main.journal._tabs[-1]
	_expect(last_tab.position.x + last_tab.size.x <= JournalScreen.BOOK.end.x, "every tab is above the book")
	var mossling := main.world.creature_named("Mossling")
	main.world.player.position = mossling.feet() - Vector2(FieldNotes.SIGHT + 200, 0)
	await _steps(4)
	_expect(not journal.has_seen(&"mossling"), "too far away")
	main.world.player.position = mossling.feet() - Vector2(FieldNotes.SIGHT - 60, 0)
	await _steps(4)
	_expect(journal.has_seen(&"mossling") and not journal.has_watched(&"mossling"), "seen at once, not watched")
	_expect(not FileAccess.file_exists(_path), "walking about writes no save")
	var notes: Node2D = main.world.find_child("Notebook", true, false).get_parent()
	_expect(notes._notebook.visible, "the player writes")
	main._open_inventory()
	await _steps(int(FieldNotes.WATCH_SECONDS * 70))
	_expect(not journal.has_watched(&"mossling") and not notes._notebook.visible, "not from inside the satchel")
	main._close_inventory()
	await _steps(int(FieldNotes.WATCH_SECONDS * 70))
	_expect(journal.has_watched(&"mossling") and not notes._notebook.visible, "standing still teaches how it lives")
	_expect(FileAccess.file_exists(_path), "and that is saved")

	main.world.player.position = mossling.feet() - Vector2(0, -40)
	await _steps(4)
	mossling.start_encounter()
	await process_frame
	_expect(journal.has_met(&"mossling"), "met: " + journal.how(&"mossling"))
	_expect(main.battle.visible and not journal.has_battled(&"mossling"), "the battle is not over")
	main.battle.state.active(1).current_hp = 1
	while main.battle.visible:
		if main.battle.menu.get_child_count() > 0:
			main.battle._chosen.emit(main.battle.state.available_actions(0)[0])
		await process_frame
	await _steps(4)
	_expect(journal.has_battled(&"mossling") and journal.has_battled(&"ampust"), "a battle teaches what hurts them")
	main.free()

	await _start(SaveStore.new(_path))
	_expect(main.session.journal.has_battled(&"mossling") and main.session.journal.has_watched(&"mossling"), "all of it after a restart")
	main.free()
	DirAccess.remove_absolute(_path)


## By day nothing of it is written, and at the right hour a look is enough.
func _test_hours_in_the_world() -> void:
	await _start(SaveStore.new(_path))
	var journal := main.session.journal
	var clock := main.session.clock
	# Day, seconds, who, and what is then written.
	for case: Array in [
		[2, 90, "Mossling", ""], [2, 650, "Mossling", "sleeps at night"],
		[2, 90, "Cindervole", ""], [2, 180, "Cindervole", "sits out the rain"],
		[2, 650, "KilnvoleNight", "at night only"], [2, 180, "MossbarrowRain", "in the rain only"],
		[2, 650, "Gloamoth", "hunts nobody at night"],
	]:
		var creature: VisibleCreature = main.world._wild.get_node(case[2])
		main.world.place_player(Vector2(430, 500))
		clock.day = case[0]
		clock.seconds = case[1]
		clock.turned.emit()
		main.world._wild._safe_seconds = 100.0
		await _steps(90)
		main.world.place_player(creature.feet() + Vector2(-90, 60))
		await _steps(60)
		var written := journal.hours(creature.creature_id())
		_expect(written.is_empty() if case[3].is_empty() else written.contains(case[3]), "%s: '%s'" % [case, written])
	_expect(not journal.hours(&"cindervole").contains("sleeps"), "the player has not seen it asleep")
	main.session.save()
	main.free()
	await _start(SaveStore.new(_path))
	_expect(main.session.journal.hours(&"kilnvole").contains("at night only"), "a save keeps it")
	main.journal.open()
	main.journal.turn_to(FieldJournal.pages().find(ContentCatalog.creature(&"mossling")))
	await _settle()
	_expect(_says("It sleeps at night."), "and the page shows it")
	main.free()
	DirAccess.remove_absolute(_path)


## Only walking counts, only for those who walk along, and a save keeps it.
func _test_travelling_in_the_world() -> void:
	await _start(SaveStore.new(_path))
	var journal := main.session.journal
	main.session.sanctuary.append(_creature(&"lambcap"))
	main.session.note_friends()
	main.world._wild._safe_seconds = 1000.0
	main.world.place_player(Vector2(430, 700))
	await _steps(60 * (FieldNotes.TRAVEL_STEP + 1))
	_expect(journal.travelled(&"ampust") == 0, "standing still is no journey")
	await _walk(FieldNotes.TRAVEL_STEP + 1)
	_expect(journal.travelled(&"ampust") == FieldNotes.TRAVEL_STEP, "walking is: %d" % journal.travelled(&"ampust"))
	_expect(journal.travelled(&"lambcap") == 0, "not for a friend who stays at the clinic")
	journal.note_travel(main.session.party, FieldJournal.TRAVEL_SECONDS - 2 * FieldNotes.TRAVEL_STEP)
	_expect(not journal.is_full(&"ampust"), "nearly there")
	await _walk(FieldNotes.TRAVEL_STEP)
	_expect(journal.is_full(&"ampust"), "and then the page is full")
	main.free()
	await _start(SaveStore.new(_path))
	_expect(main.session.journal.is_full(&"ampust"), "also after a restart")
	main.journal.open()
	await _settle()
	_expect(_title() == "Ampust" and _says("Hurt by:") and main.journal._leaf.visible, "the page shows it")
	main.free()
	DirAccess.remove_absolute(_path)


## To and fro in the south of the town.
func _walk(seconds: int) -> void:
	for step in seconds:
		var action := "move_right" if step % 2 == 0 else "move_left"
		Input.action_press(action)
		await _steps(60)
		Input.action_release(action)


# --- Reading it ---


func _test_reading() -> void:
	await _start(null)
	var screen := main.journal
	var last := screen.page_count() - 1

	await _key(KEY_TAB)
	await _choose_journal()
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	_expect(screen.visible and not main.inventory.visible, "keys: USE opens it")
	_expect(not main.world.player.input_enabled, "nobody walks while reading")
	_expect(screen._page == 0 and _title() == "Ampust", "the first page: " + _title())
	await _key(KEY_RIGHT)
	_expect(screen._page == 1 and _title() == "?", "right turns the page, to one nobody has seen")
	await _key(KEY_D)
	_expect(screen._page == 2, "so does D")
	await _key(KEY_E)
	_expect(screen._page == 3, "and E")
	await _key(KEY_LEFT)
	await _key(KEY_A)
	await _key(KEY_Q)
	await _key(KEY_Q)
	_expect(screen._page == last and _title() == "Who was here before", "back past the first is the last: %d" % screen._page)
	_expect(_says("Nobody yet"), "nobody was seen so far")
	await _key(KEY_Q)
	_expect(_title() == "Who knows you", "before it is what people say")
	_expect(_says("Nobody yet"), "nobody has said anything so far")
	await _key(KEY_Q)
	_expect(_title() == "What you decided", "before it are the decisions")
	_expect(_says("Nothing yet"), "no decision so far")
	await _key(KEY_E)
	await _key(KEY_E)
	_expect(screen._tabs[last].has_focus(), "the tab has the focus")
	await _key(KEY_ESCAPE)
	_expect(not screen.visible and main.inventory.visible, "keys: Escape leads back to the satchel")
	await _key(KEY_RIGHT)
	await _key(KEY_ENTER)
	_expect(screen.visible and screen._page == last, "it opens where it was closed")
	await _key(KEY_TAB)
	_expect(not screen.visible, "TAB leaves it")
	await _key(KEY_TAB)
	if not main.inventory.visible:
		await _key(KEY_TAB)

	await _button(JOY_BUTTON_DPAD_RIGHT)
	await _button(JOY_BUTTON_A)
	_expect(screen.visible, "gamepad: A opens it")
	_expect(screen._back.text == "B  BACK", "gamepad: prompts: " + screen._back.text)
	await _button(JOY_BUTTON_DPAD_RIGHT)
	_expect(screen._page == 0, "gamepad: the cross turns it: %d" % screen._page)
	await _button(JOY_BUTTON_RIGHT_SHOULDER)
	_expect(screen._page == 1, "gamepad: RB: %d" % screen._page)
	await _button(JOY_BUTTON_LEFT_SHOULDER)
	for value: float in [0.7, 0.8, 1.0, 0.9]:
		_send_stick(value)
		await _settle()
	_expect(screen._page == 1, "gamepad: the stick turns one page, however it moves: %d" % screen._page)
	_send_stick(0.0)
	await _settle()
	await _button(JOY_BUTTON_B)
	_expect(not screen.visible and main.inventory.visible, "gamepad: B leads back")

	await _click(_middle(main.inventory._action_button))
	_expect(screen.visible, "mouse: USE opens it")
	await _click(_middle(screen._tabs[4]))
	_expect(screen._page == 4, "mouse: a tab: %d" % screen._page)
	await _click(Vector2(1000, 400))
	_expect(screen._page == 5, "mouse: the right page turns on: %d" % screen._page)
	await _click(Vector2(200, 400))
	_expect(screen._page == 4, "mouse: the left page turns back: %d" % screen._page)
	await _click(Vector2(1000, 400), MOUSE_BUTTON_WHEEL_DOWN)
	_expect(screen._page == 5, "mouse: the wheel: %d" % screen._page)
	await _click(_middle(screen._back))
	_expect(not screen.visible and main.inventory.visible, "mouse: BACK")

	await _touch(_middle(main.inventory._action_button))
	_expect(screen.visible and screen._back.text == "BACK", "touch: USE opens it")
	await _touch(_middle(screen._tabs[2]))
	_expect(screen._page == 2, "touch: a tab: %d" % screen._page)
	await _swipe(Vector2(900, 400), Vector2(500, 400))
	_expect(screen._page == 3, "touch: a swipe to the left turns one page on: %d" % screen._page)
	await _swipe(Vector2(300, 400), Vector2(700, 400))
	_expect(screen._page == 2, "touch: to the right one back: %d" % screen._page)
	await _touch(_middle(screen._back))
	_expect(not screen.visible and main.inventory.visible, "touch: BACK")
	for control: Control in screen._tabs + [screen._back]:
		_expect(control.size.y >= 48, "large enough for a thumb: %s" % control.size)
	Prompts.use_device(Prompts.Device.KEYS, self)
	main.free()


## The fullest pages there can be have room for every word.
func _test_room() -> void:
	await _start(null)
	var journal := main.session.journal
	for definition in FieldJournal.pages():
		journal.note_seen(definition.id, "pool")
		journal.note_met(definition.id, "trusted")
		journal.note_watched(definition.id)
		for spawn in ContentCatalog.spawns():
			if spawn.creature == definition.id:
				for habit: Array in [
					["asleep", spawn.sleeps != 0], ["shelters", spawn.rain_shelter != Vector2.ZERO], ["gentle", spawn.gentle != 0],
					["night", spawn.comes == SpawnDefinition.Comes.AT_NIGHT], ["rain", spawn.comes == SpawnDefinition.Comes.IN_THE_RAIN],
				]:
					if habit[1]:
						journal.note_hour(definition.id, habit[0])
		for count in FieldJournal.BATTLES_TO_KNOW:
			journal.note_battle([], [_creature(definition.id)], BattleState.Kind.WILD, "pool")
		if FieldJournal.can_befriend(definition.id):
			for count in 5:
				var friend := _creature(definition.id)
				friend.nickname = LONGEST_NAME
				main.session.add_friend(friend)
	main.session.note_friends()
	for fact: Array in [[&"pool_snags_cleared", 3], [&"guardian_calmed", true], [&"water_goes_to", "town"]]:
		main.session.world_state.set_fact(fact[0], fact[1])
	for spirit in ContentCatalog.spirits():
		main.session.journal.note_spirit(spirit.id)
		if not spirit.after.is_empty():
			main.session.world_state.set_fact(spirit.after, main.session.world_state.get_fact(spirit.after, true))
	var screen := main.journal
	screen.open()
	for page in screen.page_count():
		screen.turn_to(page)
		await _settle()
		_expect_room(screen, _title())
		if page < FieldJournal.pages().size():
			var species := FieldJournal.pages()[page]
			_expect(_says(ContentCatalog.temper(species.temper).description), "%s: how it battles" % _title())
			_expect(_says(FieldJournal.home_of(species)), "%s: how rare it is, and where it lives" % _title())
			if FieldJournal.can_befriend(species.id):
				_expect(_says(FieldJournal.growth_line(species)), "%s: a friend shows how it grows" % _title())
				for label: Label in screen._right.find_children("*", "Label", true, false):
					_expect(label.get_minimum_size().x <= label.size.x + 1 and label.get_visible_line_count() == label.get_line_count(), "%s: '%s' has room" % [_title(), label.text])
		_expect(screen._leaf.visible == (page < FieldJournal.pages().size()), "%s: a leaf in a full page" % _title())
	for spirit in ContentCatalog.spirits():
		_expect(_says(spirit.title), "%s is on the last page" % spirit.id)
	screen.turn_to(screen._decisions_page())
	await _settle()
	_expect(_says("The price"), "the page of decisions tells the price")
	for goes_to: String in [WaterDecision.TOWN, WaterDecision.POOL]:
		for goes: String in PathDecision.ANSWERS:
			main.session.world_state.set_fact(&"nurse_log", "broken" if goes_to == WaterDecision.TOWN else "left")
			main.session.world_state.set_fact(WaterDecision.FACT, goes_to)
			main.session.world_state.set_fact(PathDecision.FACT, goes)
			screen._show_page()
			await _settle()
			_expect(_says("The old path") and _says("The log on the path"), "%s, %s: all five decisions" % [goes_to, goes])
			_expect_room(screen, "decisions, %s, %s" % [goes_to, goes])
			for column: VBoxContainer in [screen._left, screen._right]:
				var end := column.global_position.y + column.get_combined_minimum_size().y
				_expect(end <= screen._arrows[0].global_position.y, "decisions, %s, %s: clear of the arrows: %d of %d" % [goes_to, goes, end, screen._arrows[0].global_position.y])
	await _test_full_places(screen)
	await _test_full_neighbors(screen)
	await _test_old_ones(screen)
	main.free()


## Every state of the talks has room, and after the line in the shell the old path has more to say.
func _test_old_ones(screen: JournalScreen) -> void:
	var facts := main.session.world_state
	var old_ones := FieldJournal.pages().size() + 1
	screen.turn_to(old_ones)
	await _settle()
	_expect(_title() == "What the old ones showed" and _says("?"), "a page of its own for the very old ones: " + _title())
	for goes: String in PathDecision.ANSWERS:
		facts.set_fact(PathDecision.FACT, goes)
		for is_done: bool in [false, true]:
			facts.set_fact(OldTalk.ANSWER, "both" if is_done else "")
			facts.set_fact(OldTalk.LINE_FOUND, goes if is_done else "")
			facts.set_fact(RowWalk.WALKED, is_done)
			for who in OldTalk.ALL:
				OldTalk.note_heard(who, facts, OldTalk.pictures(who, main.session))
			screen.turn_to(old_ones)
			screen._show_page()
			await _settle()
			_expect_room(screen, "old ones, %s" % goes)
			for who in OldTalk.ALL:
				_expect(_says(OldTalk.line(who, facts)), "%s has its line" % who)
			screen.turn_to(old_ones + 1)
			await _settle()
			_expect_room(screen, "decisions, %s" % goes)
			_expect(_shows("old_" + OldTalk.LINE_OF[goes]) == is_done, "'%s': the page has the old line once it was found" % goes)


## The two longest things that people of each group can have said, clear of the arrows below them.
func _test_full_neighbors(screen: JournalScreen) -> void:
	var told: PackedStringArray = []
	for group in Remembrance.GROUPS:
		var said := []
		for id: StringName in Remembrance.GROUPS[group].people:
			var memories := Remembrance.MEMORIES[id].duplicate()
			memories.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return one.page.length() > other.page.length())
			said.append([id, memories[0]])
		said.sort_custom(func(one: Array, other: Array) -> bool: return one[1].page.length() > other[1].page.length())
		for entry: Array in said.slice(0, Remembrance.SHOWN):
			told.append("%s=%s" % [entry[0], entry[1].id])
	main.session.world_state.set_fact(Remembrance.TOLD, ",".join(told))
	screen.turn_to(screen._neighbors_page())
	screen._show_page()
	await _settle()
	for group in Remembrance.GROUPS:
		_expect(_says(Remembrance.GROUPS[group].title), "%s have their place" % group)
	_expect_room(screen, "who knows you")
	for column: VBoxContainer in [screen._left, screen._right]:
		var end := column.global_position.y + column.get_combined_minimum_size().y
		_expect(end <= screen._arrows[0].global_position.y, "who knows you: clear of the arrows: %d of %d" % [end, screen._arrows[0].global_position.y])


## The longest that can stand on the page of the places, clear of the arrows below it.
func _test_full_places(screen: JournalScreen) -> void:
	var longest := func(words: Array) -> Array:
		words.sort_custom(func(one: Array, other: Array) -> bool: return one[1].length() > other[1].length())
		return words.map(func(entry: Array) -> String: return entry[0])
	var as_pairs := func(words: Dictionary) -> Array: return words.keys().map(func(key: String) -> Array: return [key, words[key]])
	var notes: Array = longest.call(as_pairs.call(PlaceNotes.WORDS))
	for habitat in Habitats.ALL:
		var look: String = longest.call(as_pairs.call(PlaceNotes.LOOKS[habitat]))[0]
		main.session.world_state.set_fact(StringName(PlaceNotes.LOOK + habitat), look)
		main.session.world_state.set_fact(StringName(PlaceNotes.NOTES + habitat), ",".join(notes.slice(0, PlaceNotes.SHOWN)))
	screen.turn_to(FieldJournal.pages().size())
	screen._show_page()
	await _settle()
	_expect(_title() == "Places" and _says("The icehouse"), "the page of the places: " + _title())
	_expect_room(screen, "places")
	for column: VBoxContainer in [screen._left, screen._right]:
		var end := column.global_position.y + column.get_combined_minimum_size().y
		_expect(end <= screen._arrows[0].global_position.y, "places: clear of the arrows: %d of %d" % [end, screen._arrows[0].global_position.y])


func _expect_room(screen: JournalScreen, what: String) -> void:
	for column: VBoxContainer in [screen._left, screen._right]:
		var page: Control = column.get_parent()
		var style := page.get_theme_stylebox("panel")
		var room := JournalScreen.BOOK.size.y - 30 - style.content_margin_top - style.content_margin_bottom
		_expect(column.get_combined_minimum_size().y <= room, "%s: %d high, in %d" % [what, column.get_combined_minimum_size().y, room])
		_expect(column.size.x <= (JournalScreen.BOOK.size.x - 30) / 2.0, "%s: %d wide" % [what, column.size.x])
	for label: Label in screen.find_children("*", "Label", true, false):
		_expect(label.get_visible_line_count() == label.get_line_count(), "%s: all of '%s'" % [what, label.text])


func _title() -> String:
	return main.journal._name.text


func _says(words: String) -> bool:
	return main.journal.find_children("*", "Label", true, false).any(
		func(label: Label) -> bool: return label.text.contains(words)
	)


func _shows(picture_name: String) -> bool:
	return main.journal.find_children("*", "TextureRect", true, false).any(
		func(picture: TextureRect) -> bool: return picture.texture == WorldArt.generated(picture_name)
	)


func _choose_journal() -> void:
	var satchel := main.inventory
	satchel._on_category_pressed(ContentCatalog.item(FieldJournal.ITEM).category)
	for index in satchel._visible_entries.size():
		if satchel._visible_entries[index].definition.id == FieldJournal.ITEM:
			await _settle()
			satchel._item_buttons[index].grab_focus()
	await _settle()


# --- Helpers ---


func _start(store: SaveStore) -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = store
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	await _settle()


func _creature(species: StringName) -> CreatureInstance:
	return CreatureInstance.new(ContentCatalog.creature(species), 5)


func _steps(count: int) -> void:
	for step in count:
		await physics_frame


func _settle() -> void:
	for frame in 3:
		await process_frame


func _middle(control: Control) -> Vector2:
	return control.get_global_rect().get_center()


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _button(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _send_stick(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_LEFT_X
	event.axis_value = value
	Input.parse_input_event(event)


func _click(at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.position = root.get_final_transform() * at
		event.global_position = event.position
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _touch(at: Vector2) -> void:
	_send_touch(at, true)
	await _settle()
	_send_touch(at, false)
	await _settle()


func _swipe(from: Vector2, to: Vector2) -> void:
	_send_touch(from, true)
	for step in 8:
		var event := InputEventScreenDrag.new()
		event.position = root.get_final_transform() * from.lerp(to, (step + 1) / 8.0)
		event.relative = root.get_final_transform().basis_xform((to - from) / 8.0)
		Input.parse_input_event(event)
	await _settle()
	_send_touch(to, false)
	await _settle()


func _send_touch(at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = root.get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
