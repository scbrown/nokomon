extends SceneTree
## The people of the farms, of the old path, of Brassleaf and of Fernwood remember what the
## player did: the same meetings after different histories, in the running game with a
## temporary save. What they do is measured by where they stand and what one gets.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

const NEEDS: Array[String] = ["id", "if", "act", "calls", "words", "page"]
## Nobody adds the player up, and nobody sells anything.
const NEVER: Array[String] = ["points", "score", "reputation", "level", "friendship", "price", "coin", "buy ", "sell", " evil", "%"]
## So far from somebody the player comes into view.
const FROM := 150.0

## What the player did, and what each group then does: how they move, whether they hand
## something over, and what comes of it for the player.
const HISTORIES: Dictionary[String, Dictionary] = {
	"water to the town, and the path through the field": {
		"facts": {&"water_goes_to": "town", &"old_path_goes": "through"},
		"acts": {&"farmer": Remembrance.Act.SILENT, &"orchardist": Remembrance.Act.COMES, &"elder": Remembrance.Act.COMES, &"milliner": Remembrance.Act.SILENT},
	},
	"water to the pool, and the path around": {
		"facts": {&"water_goes_to": "pool", &"old_path_goes": "around"},
		"acts": {&"farmer": Remembrance.Act.COMES, &"orchardist": Remembrance.Act.AWAY, &"elder": Remembrance.Act.GREETS, &"milliner": Remembrance.Act.COMES},
	},
	"water to the pool, and a lane": {
		"facts": {&"water_goes_to": "pool", &"old_path_goes": "lane"},
		"acts": {&"farmer": Remembrance.Act.ASKS, &"orchardist": Remembrance.Act.SILENT, &"elder": Remembrance.Act.AWAY, &"milliner": Remembrance.Act.COMES},
	},
	"made up for the field and for the pool": {
		"facts": {&"water_goes_to": "town", &"old_path_goes": "through", Remembrance.SHEAVES: true, Remembrance.TADPOLES: true},
		"acts": {&"farmer": Remembrance.Act.OPENS, &"orchardist": Remembrance.Act.COMES, &"elder": Remembrance.Act.COMES, &"milliner": Remembrance.Act.GREETS},
	},
	"no decision yet, but the herd, the snags and the log": {
		"facts": {PathDecision.HERD_SEEN: true, &"farms_ditch_open": true, &"pool_snags_cleared": 3, &"nurse_log": "left"},
		"acts": {&"farmer": Remembrance.Act.COMES, &"orchardist": Remembrance.Act.GREETS, &"milliner": Remembrance.Act.GREETS},
	},
}
## The disappointment, who feels it, and the later deed that wins them back.
const WON_BACK: Array[Array] = [
	[&"farmer", {&"old_path_goes": "through"}, {Remembrance.SHEAVES: true}],
	[&"farmhand", {&"old_path_goes": "around"}, {PathDecision.HERD_SEEN_AGAIN: true}],
	[&"orchardist", {&"old_path_goes": "around"}, {PathDecision.HERD_SEEN_AGAIN: true}],
	[&"orchardist", {&"old_path_goes": "lane"}, {PathDecision.HERD_SEEN_AGAIN: true}],
	[&"elder", {&"water_goes_to": "pool"}, {Remembrance.BARREL: true}],
	[&"porter", {&"old_path_goes": "through"}, {Remembrance.SHEAVES: true}],
	[&"milliner", {&"water_goes_to": "town"}, {Remembrance.TADPOLES: true}],
	[&"milliner", {&"nurse_log": "broken"}, {Remembrance.LOG_TENDED: true}],
]

var failures := 0
var main: Main
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_test_table()
	_test_views_differ()
	_test_won_back()
	_test_worn_places()
	_test_damaged_facts()
	_folder = DirAccess.create_temp("nokomon_remembrance_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _test_same_meetings()
	await _test_kept_and_written_down()
	await _test_work()
	await _test_bed()
	await _test_old_save()
	_folder = null
	print("remembrance: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- Rules --------------------------------------------------------------------


func _test_table() -> void:
	var session := _session({})
	var people := []
	for group in Remembrance.GROUPS:
		people.append_array(Remembrance.GROUPS[group].people)
	_expect(people == Remembrance.MEMORIES.keys() and people == Remembrance.NAMES.keys() and people == Remembrance.AGAIN.keys(), "everybody belongs to one group: %s" % [people])
	for id in Remembrance.MEMORIES:
		var ids := []
		for memory: Dictionary in Remembrance.MEMORIES[id]:
			var label := "%s, %s" % [id, memory.id]
			_expect(NEEDS.all(func(key: String) -> bool: return memory.has(key)), label + ": it is complete")
			_expect(memory.id not in ids, label + ": only once")
			ids.append(memory.id)
			for deed: String in memory["if"] + memory.get("unless", []):
				Remembrance.holds(deed, session)
			_expect(memory.has("gift") == memory.has("giving"), label + ": words for what is given")
			if memory.has("gift"):
				_expect(memory.act == Remembrance.Act.COMES, label + ": whoever gives something comes over")
				_expect(ContentCatalog.item(memory.gift) != null, label + ": the gift exists")
			for line: String in [memory.calls, memory.page, memory.get("giving", ""), memory.get("silence", "")] + memory.words:
				for word in NEVER:
					_expect(not line.to_lower().contains(word), "%s: no '%s' in: %s" % [label, word, line])
	for id in Remembrance.MEMORIES:
		_expect(Remembrance.of(id, session).is_empty(), "%s remembers nothing in a new game" % id)


## Two groups see one deed differently, and so do two people of one group.
func _test_views_differ() -> void:
	for deed: Dictionary in [{&"old_path_goes": "through"}, {&"old_path_goes": "around"}]:
		var session := _session(deed)
		_expect(Remembrance.is_glad(&"farmer", session) != Remembrance.is_glad(&"orchardist", session), "two groups differ: %s" % deed)
	for water: String in ["town", "pool"]:
		var session := _session({&"water_goes_to": water})
		_expect(Remembrance.is_glad(&"elder", session) != Remembrance.is_glad(&"milliner", session), "town and Fernwood differ: %s" % water)
	var pool := _session({&"water_goes_to": "pool"})
	_expect(Remembrance.is_glad(&"child", pool) and not Remembrance.is_glad(&"elder", pool), "the child and the elder differ")
	var around := _session({&"old_path_goes": "around"})
	_expect(Remembrance.is_glad(&"farmer", around) and not Remembrance.is_glad(&"farmhand", around), "the farmer and the farmhand differ")


func _test_won_back() -> void:
	for case in WON_BACK:
		var session := _session(case[1])
		_expect(not Remembrance.is_glad(case[0], session), "%s is disappointed by %s" % [case[0], case[1]])
		var before := Remembrance.words_of(case[0], session)
		# Neither talking nor time changes it.
		Remembrance.note_told(case[0], session)
		session.clock.day += 10
		_expect(not Remembrance.is_glad(case[0], session), "%s: not by words" % case[0])
		for fact: StringName in case[2]:
			session.world_state.set_fact(fact, case[2][fact])
		_expect(Remembrance.is_glad(case[0], session), "%s is won back by %s" % [case[0], case[2]])
		_expect(Remembrance.words_of(case[0], session) != before, "%s says something else then" % case[0])


func _test_worn_places() -> void:
	for case: Array in [[Habitats.FARMS, &"farmer", FarmsLayout.AREA.get_center()], [Habitats.FERNWOOD, &"milliner", Vector2(1300, 500)], [Habitats.POOL, &"doctor", Vector2(1500, 520)]]:
		var session := _session({})
		session.world_state.changed.connect(func(fact: StringName) -> void: Remembrance.note_fact(session, fact))
		for time in Habitats.WARY_FROM - 1:
			Habitats.note_beaten(session, case[2], &"mossling")
		_expect(Remembrance.of(case[1], session).is_empty(), "%s: nobody minds a few battles" % case[0])
		Habitats.note_beaten(session, case[2], &"mossling")
		_expect(Remembrance.of(case[1], session).get("id") == "worn", "%s: %s minds that it is worn out" % case.slice(0, 2))
		session.clock.day += Remembrance.WORN_FOR
		_expect(Remembrance.of(case[1], session).get("id") == "quiet", "%s: %s is glad when it was left in peace" % case.slice(0, 2))
		session.clock.day += Remembrance.QUIET_UNTIL
		_expect(Remembrance.of(case[1], session).is_empty(), "%s: then it is forgotten" % case[0])


func _test_damaged_facts() -> void:
	var session := _session({
		&"water_goes_to": 7, &"old_path_goes": "up", &"pool_snags_cleared": "many", &"nurse_log": 1,
		StringName(Remembrance.WORN_DAY + Habitats.FARMS): "today", Remembrance.TOLD: "elder,=,elder=nothing,nobody=well,child=singing",
	})
	for id in Remembrance.MEMORIES:
		_expect(Remembrance.of(id, session).is_empty(), "%s makes nothing of damaged facts" % id)
	_expect(Remembrance.pages(&"town", session).size() == 1, "only what is known is written down")


# --- In the world ---------------------------------------------------------------


## The same people are met from the same side, once after each history.
func _test_same_meetings() -> void:
	var seen := {}
	for history in HISTORIES:
		await _start(HISTORIES[history].facts)
		for id: StringName in HISTORIES[history].acts:
			var expected: Remembrance.Act = HISTORIES[history].acts[id]
			var met := await _meet(id)
			var label := "%s after '%s'" % [id, history]
			_expect(met.act == expected, "%s: %s, not %s" % [label, _name_of(met.act), _name_of(expected)])
			_expect(not met.called.is_empty(), label + ": words stand in the world")
			_expect(not met.words.is_empty(), label + ": they say something")
			seen.get_or_add(id, []).append(met)
		main.free()
	for id: StringName in seen:
		var acts := {}
		var words := {}
		for met: Dictionary in seen[id]:
			acts[met.act] = true
			words[met.words] = true
		print("%s: %s" % [id, acts.keys().map(_name_of)])
		_expect(acts.size() >= 3, "%s does something else after different histories: %d" % [id, acts.size()])
		_expect(words.size() >= 3, "%s says something else after different histories: %d" % [id, words.size()])


## Comes into view, waits, and then speaks to them. What they did is read from the world.
func _meet(id: StringName) -> Dictionary:
	_send_wild_away()
	var home := _place_of(id)
	var from := _open_place_near(home)
	main.world.place_player(home + Vector2(0, 2000) if home.y < 0 else home + Vector2(900, 0))
	await _physics(3)
	var remembrance := main.world.get_node("Remembrance")
	remembrance._words.be_quiet()
	main.world.place_player(from)
	await _physics(4)
	var met := {"called": remembrance._words.text, "words": ""}
	await _physics(200)
	var now := _place_of(id)
	var items := _items()
	var first := await _speak_to(id)
	var silent := first.size() == 1 and first[0] == Remembrance.silence_of(id, main.session)
	var lines := await _speak_to(id) if silent else first
	met.words = "\n".join(Remembrance.words_of(id, main.session))
	_expect(lines.has(Remembrance.words_of(id, main.session)[0]), "%s says what is on their mind: %s" % [id, lines])
	var farther := now.distance_to(from) - home.distance_to(from)
	if silent:
		met.act = Remembrance.Act.SILENT
	elif farther > 30.0:
		met.act = Remembrance.Act.AWAY
	elif farther < -30.0 or _items() > items:
		met.act = Remembrance.Act.COMES
	elif main.world.get_node("Remembrance").has_bed() and id == &"farmer":
		met.act = Remembrance.Act.OPENS
	elif Remembrance.of(id, main.session).act == Remembrance.Act.ASKS:
		met.act = Remembrance.Act.ASKS
	else:
		met.act = Remembrance.Act.GREETS
	return met


func _test_kept_and_written_down() -> void:
	await _start({&"water_goes_to": "pool"})
	var journal := main.journal
	journal.open()
	journal.turn_to(journal._neighbors_page())
	_expect(_page_text().contains("Nobody yet"), "nobody has said anything yet: " + _page_text())
	journal.hide()
	await _speak_to(&"elder")
	await _speak_to(&"child")
	journal.open()
	journal.turn_to(journal._neighbors_page())
	var written := _page_text()
	for id: StringName in [&"elder", &"child"]:
		_expect(written.contains(Remembrance.of(id, main.session).page), "%s is written down: %s" % [id, written])
	_expect(not written.contains(Remembrance.GROUPS[&"farms"].title), "whoever has said nothing is not there")
	for digit in "0123456789":
		_expect(not written.contains(digit), "no number: " + written)
	journal.hide()
	main.free()
	await _start({})
	main.journal.open()
	main.journal.turn_to(main.journal._neighbors_page())
	_expect(_page_text() == written, "after a restart, too: " + _page_text())
	main.free()


## Each of the three pieces of work can be reached, asks first, and is done once.
func _test_work() -> void:
	const Hands := preload("res://src/world/features/helping_hands.gd")
	DirAccess.remove_absolute(_path)
	await _start({})
	for fact in Hands.WORK:
		_expect(not main.world.get_node("HelpingHands").waits(fact), "%s: nothing to do before the decision" % fact)
	main.free()
	for fact in Hands.WORK:
		var work := Hands.WORK[fact]
		await _start({StringName(work.after[0]): work.after[1]})
		var hands := main.world.get_node("HelpingHands")
		_expect(hands.waits(fact), "%s: it waits" % fact)
		var stands := _open_place_near(work.place, 48.0)
		_expect(stands != Vector2.INF, "%s: one can get there" % fact)
		for answer in 2:
			_send_wild_away()
			main.world.place_player(stands)
			await _physics(3)
			_expect(main.world.mark_place() != WorldFeature.NOBODY, "%s: a mark hangs there" % fact)
			await _press(KEY_F)
			_expect(main.dialogue._speaker.text == work.name, "%s answers, not %s" % [fact, main.dialogue._speaker.text])
			while main.dialogue.visible and main.dialogue._options.get_child_count() == 0:
				await _press(KEY_F)
			if answer == 1:
				await _press(KEY_S)
			await _press(KEY_F)
			await _physics(100)
			_expect(main.dialogue.visible == (answer == 1), "%s: words when it is done" % fact)
			while main.dialogue.visible:
				await _press(KEY_F)
			_expect(hands.waits(fact) == (answer == 0), "%s: the first answer changes nothing, the second does it" % fact)
			_expect(main.world.player.input_enabled, "%s: the player can walk on" % fact)
		main.free()


## Only where the farmer has opened the door, and only in the evening.
func _test_bed() -> void:
	DirAccess.remove_absolute(_path)
	await _start({&"old_path_goes": "through", Remembrance.SHEAVES: true})
	var farm := main.world.get_node("FarmFolk")
	_expect(not farm._has_bed_now(), "no bed by day")
	main.session.clock.sleep_until(WorldClock.Part.NIGHT)
	await _physics(2)
	_expect(farm._has_bed_now(), "a bed at night")
	main.session.party[0].current_hp = 1
	var day := main.session.clock.day
	main.world.place_player(_place_of(&"farmer") + Vector2(0, 24))
	await _physics(2)
	await _press(KEY_F)
	while main.dialogue.visible and main.dialogue._options.get_child_count() == 0:
		await _press(KEY_F)
	await _press(KEY_S)
	await _press(KEY_F)
	await _physics(260)
	_expect(main.session.clock.part() == WorldClock.Part.MORNING and main.session.clock.day == day + 1, "it is the next morning")
	_expect(main.session.party[0].current_hp > 1, "everybody is rested")
	while main.dialogue.visible:
		await _press(KEY_F)
	main.free()


## A save from before all this knows the decisions, and so do the people.
func _test_old_save() -> void:
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://tests/fixtures/old_saves/ef2a50cc/path_through.json"), _path)
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await _physics(3)
	var facts := main.session.world_state
	_expect(PathDecision.made(facts) == PathDecision.THROUGH, "the save is loaded")
	_expect(facts.get_fact(Remembrance.TOLD, "") == "", "and is an old one")
	_expect(Remembrance.of(&"farmer", main.session).get("id") == "field_gone", "the farmer remembers")
	_expect(main.world.get_node("HelpingHands").waits(Remembrance.SHEAVES), "and can still be won back")
	main.free()


# --- Helpers ------------------------------------------------------------------


func _session(facts: Dictionary) -> GameSession:
	var session := GameSession.new()
	session.world_state.set_fact(&"familiar_name", "Wick")
	for fact: StringName in facts:
		session.world_state.set_fact(fact, facts[fact])
	return session


func _start(facts: Dictionary) -> void:
	main = load("res://src/main/main.tscn").instantiate()
	if facts.size() > 0 and FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	main.save_store = SaveStore.new(_path)
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main.session.world_state.set_fact(Millinery.MET, true)
	for fact: StringName in facts:
		if fact == PathDecision.FACT:
			# It changes the farms as well.
			PathDecision.make(main.session.world_state, facts[fact])
		else:
			main.session.world_state.set_fact(fact, facts[fact])
	root.add_child(main)
	await _physics(3)


func _place_of(id: StringName) -> Vector2:
	return main.world.get_node("Remembrance")._place_of(id)


func _send_wild_away() -> void:
	for creature in main.world._creatures:
		creature.leave(1000.0)


## Where the player can stand, and from where the way to them is free.
func _open_place_near(place: Vector2, distance := FROM) -> Vector2:
	var remembrance := main.world.get_node("Remembrance")
	for index in 16:
		var from := place + Vector2.DOWN.rotated(TAU * index / 16.0) * distance
		if not main.world.is_solid(from) and (distance < FROM or remembrance.is_free(place, from)):
			return from
	return Vector2.INF


func _speak_to(id: StringName) -> PackedStringArray:
	main.world.place_player(_place_of(id) + Vector2(0, 30))
	var lines: PackedStringArray = []
	var feature: WorldFeature = main.world.get_node("Milliner" if id == &"milliner" else "FarmFolk" if id in [&"farmer", &"farmhand", &"orchardist"] else "TownWater")
	feature.interact(main.world.player.position)
	for press in 30:
		await process_frame
		if not main.dialogue.visible:
			break
		if main.dialogue._options.get_child_count() == 0:
			lines.append(main.dialogue._message.text)
		await _press(KEY_F)
	return lines


func _items() -> int:
	var count := 0
	for entry in main.session.inventory.entries():
		count += entry.quantity
	return count


func _page_text() -> String:
	var lines: PackedStringArray = []
	for side: Node in [main.journal._left, main.journal._right]:
		for label: Label in side.find_children("*", "Label", true, false):
			if not label.is_queued_for_deletion():
				lines.append(label.text)
	return "\n".join(lines)


func _name_of(act: Remembrance.Act) -> String:
	return Remembrance.Act.find_key(act)


func _physics(ticks: int) -> void:
	for tick in ticks:
		await physics_frame


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
