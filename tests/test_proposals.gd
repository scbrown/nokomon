extends SceneTree
## Before each of the three decisions the groups propose answers of their own: every stance that
## the vision names, at least three groups for each decision, control among them. The journal
## keeps what was heard under the question, also after a restart, and drops it once decided.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

const BOOK := "res://docs/book/src/making/proposals.md"
const DECISION_NAMES: Dictionary[String, StringName] = {
	"The water": Proposals.WATER, "The old path": Proposals.PATH, "The caps": Proposals.HOLLOW,
}
## Those who need the mill, the rails or the fields to be safe.
const NEED_IT_SAFE: Array[StringName] = [&"farmer", &"farmhand", &"porter", &"mill_keeper"]
const CONTROL_WORDS: Array[String] = ["fence", "watch", "bell", "register"]
## Nobody adds the player up, and nobody is praised.
const NEVER: Array[String] = ["points", "score", "reputation", "price", "coin", "buy ", "sell", "right choice", "best", " wise", "%"]

var failures := 0
var main: Main
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_test_every_stance()
	_test_each_proposal()
	_test_no_new_answers()
	_test_book_table()
	_test_heard_and_dropped()
	_test_nearest_when_deciding()
	_folder = DirAccess.create_temp("nokomon_proposals_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _test_journal_and_restart()
	await _test_said_once_then_remembered()
	await _test_decided_today()
	await _test_after_once_a_day()
	_folder = null
	print("proposals: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- Rules --------------------------------------------------------------------


func _test_every_stance() -> void:
	var stances := {}
	for decision in Proposals.DECISIONS:
		var groups: Dictionary = Proposals.ALL[decision]
		_expect(groups.size() >= 3, "%s: at least three groups propose, not %d" % [decision, groups.size()])
		for group: StringName in groups:
			_expect(Remembrance.GROUPS.has(group), "%s: %s is one of the four groups" % [decision, group])
			stances[groups[group].stance] = true
	for stance in Proposals.STANCES:
		_expect(stances.has(stance), "somebody proposes %s" % stance)
	_expect(stances.size() == Proposals.STANCES.size(), "no stance beyond the six: %s" % [stances.keys()])


func _test_each_proposal() -> void:
	for decision in Proposals.DECISIONS:
		for group: StringName in Proposals.ALL[decision]:
			var proposal: Dictionary = Proposals.ALL[decision][group]
			var label := "%s, %s" % [decision, group]
			_expect(proposal.who in Remembrance.GROUPS[group].people, "%s: %s stands there already" % [label, proposal.who])
			_expect(proposal.words.size() in [2, 3], "%s: two or three lines" % label)
			var said := " ".join(proposal.words)
			_expect(said.begins_with("We "), "%s: says we" % label)
			_expect(said.contains("pay"), "%s: says who pays" % label)
			_expect(not (" " + said).contains(" I ") and not said.contains("I'"), "%s: we, not I" % label)
			for line: String in proposal.words + [proposal.page] + proposal.after.values() + proposal.get("nearest_words", {}).values():
				_expect(not line.is_empty() and not line.contains("\n"), "%s: a line is a line" % label)
				for word in NEVER:
					_expect(not line.to_lower().contains(word), "%s: nobody is praised or added up: %s" % [label, line])
			if proposal.stance == "control":
				_expect(proposal.who in NEED_IT_SAFE, "%s: control is proposed by whoever needs the mill, the rails or the fields" % label)
				_expect(CONTROL_WORDS.filter(func(word: String) -> bool: return said.contains(word)).size() >= 2, "%s: control means fences, a watch, bells or a register" % label)
			for line: String in proposal.after.values():
				_expect(line.begins_with("We "), "%s: afterwards the group remembers what it had asked for" % label)


## The proposals add no answer, and each of them points at one that is there.
func _test_no_new_answers() -> void:
	var answers := {
		Proposals.WATER: [WaterDecision.TOWN, WaterDecision.POOL],
		Proposals.PATH: PathDecision.ANSWERS,
		Proposals.HOLLOW: HollowDecision.ANSWERS,
	}
	for decision in Proposals.DECISIONS:
		for group: StringName in Proposals.ALL[decision]:
			var proposal: Dictionary = Proposals.ALL[decision][group]
			var label := "%s, %s" % [decision, group]
			_expect(proposal.has("answer") != proposal.has("nearest"), "%s: an answer of its own, or the nearest" % label)
			if proposal.has("answer"):
				_expect(proposal.answer in answers[decision], "%s: its answer is there" % label)
			else:
				for answer: String in proposal.nearest:
					_expect(answer in answers[decision] and proposal.nearest_words.has(answer), "%s: %s is there and is said" % [label, answer])
			var after: Array = proposal.after.keys()
			after.sort()
			var all: Array = answers[decision].duplicate()
			all.sort()
			_expect(after == all, "%s: something to say after each answer" % label)
	_expect(PathDecision.ANSWERS.size() == 3 and HollowDecision.ANSWERS.size() == 3, "no answer was added")


## The table in the book is the data.
func _test_book_table() -> void:
	var rows: Array[PackedStringArray] = []
	for line in FileAccess.get_file_as_string(BOOK).split("\n"):
		var cells := line.split("|", false)
		if cells.size() == 5 and DECISION_NAMES.has(cells[0].strip_edges()):
			rows.append(PackedStringArray(Array(cells).map(func(cell: String) -> String: return cell.strip_edges())))
	var count := 0
	for decision in Proposals.DECISIONS:
		count += Proposals.ALL[decision].size()
	_expect(rows.size() == count, "a row for each proposal: %d, not %d" % [rows.size(), count])
	for row in rows:
		var decision := DECISION_NAMES[row[0]]
		var group: StringName = &""
		for id: StringName in Remembrance.GROUPS:
			if Remembrance.GROUPS[id].title == row[1]:
				group = id
		var label := "book: %s, %s" % [row[0], row[1]]
		if not Proposals.ALL[decision].has(group):
			_expect(false, label + ": that group proposes nothing there")
			continue
		var proposal: Dictionary = Proposals.ALL[decision][group]
		_expect(row[2] == Remembrance.NAMES[proposal.who].to_lower(), "%s: %s" % [label, row[2]])
		_expect(row[3] == proposal.stance, "%s: %s" % [label, row[3]])
		var answers: Array = [proposal.answer] if proposal.has("answer") else proposal.nearest
		var named: Array = RegEx.create_from_string("`([a-z]+)`").search_all(row[4]).map(
			func(found: RegExMatch) -> String: return found.get_string(1)
		)
		_expect(named == answers, "%s: %s, not %s" % [label, named, answers])
		_expect(row[4].begins_with("nearest") == proposal.has("nearest"), "%s: nearest or its own" % label)


func _test_heard_and_dropped() -> void:
	var facts := WorldState.new()
	_expect(not Proposals.has_heard_any(facts), "nothing heard at first")
	_expect(Proposals.is_spoken_of(Proposals.WATER, facts), "the water is spoken of from the start")
	_expect(not Proposals.is_spoken_of(Proposals.PATH, facts), "not the path while the water is open")
	var said := Proposals.words_of(&"porter", facts)
	_expect(said == PackedStringArray(Proposals.ALL[Proposals.WATER][&"town"].words), "the porter proposes: %s" % said)
	Proposals.note_said(&"porter", facts)
	_expect(Proposals.words_of(&"porter", facts).is_empty(), "and says it once")
	_expect(Proposals.pages(Proposals.WATER, facts).size() == 1, "the journal has it")
	facts.set_fact(WaterDecision.FACT, WaterDecision.POOL)
	_expect(Proposals.pages(Proposals.WATER, facts).is_empty(), "dropped once it is decided")
	var after := Proposals.words_of(&"porter", facts)
	_expect(after.size() == 1 and after[0] == Proposals.ALL[Proposals.WATER][&"town"].after[WaterDecision.POOL], "then one line of what was asked for: %s" % after)
	_expect(Proposals.is_spoken_of(Proposals.PATH, facts), "now the path is spoken of")
	_expect(Proposals.words_of(&"elder", facts) == PackedStringArray(Proposals.ALL[Proposals.PATH][&"town"].words), "the elder proposes for the path")
	# A damaged save.
	facts.set_fact(&"proposal_heard_path_town", "yes")
	_expect(not Proposals.is_heard(Proposals.PATH, &"town", facts), "only true counts as heard")


func _test_nearest_when_deciding() -> void:
	var facts := WorldState.new()
	var water: Array[String] = [WaterDecision.TOWN, WaterDecision.POOL]
	_expect(Proposals.at_deciding(Proposals.WATER, water, facts).is_empty(), "nothing comes back that was not heard")
	Proposals.note_said(&"farmhand", facts)
	Proposals.note_said(&"porter", facts)
	var lines := Proposals.at_deciding(Proposals.WATER, water, facts)
	_expect(lines.size() == 1 and lines[0].contains("the farmhand") and lines[0].contains("the town comes nearest"), "the farmhand says what comes nearest: %s" % lines)
	facts.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	Proposals.note_said(&"elder", facts)
	var without_lane: Array[String] = [PathDecision.THROUGH, PathDecision.AROUND]
	lines = Proposals.at_deciding(Proposals.PATH, without_lane, facts)
	_expect(lines.size() == 1 and lines[0].contains("leading them around"), "without a lane the elder names the next nearest: %s" % lines)
	lines = Proposals.at_deciding(Proposals.PATH, PathDecision.ANSWERS, facts)
	_expect(lines.size() == 1 and lines[0].contains("the lane comes nearest"), "with one, the lane: %s" % lines)


# --- In the world ---------------------------------------------------------------


## What was heard is in the journal under the question, after a restart too, and gone once decided.
func _test_journal_and_restart() -> void:
	await _start({})
	var journal := main.journal
	journal.open()
	journal.turn_to(journal._decisions_page())
	_expect(_page_text().contains("Nothing yet"), "nothing heard yet: " + _page_text())
	journal.hide()
	var porter := await _speak_to(&"porter")
	_expect(porter.has(Proposals.ALL[Proposals.WATER][&"town"].words[0]), "the porter proposes without being asked: %s" % porter)
	var farmhand := await _speak_to(&"farmhand")
	_expect(farmhand.has(Proposals.ALL[Proposals.WATER][&"farms"].words[0]), "the farmhand proposes: %s" % farmhand)
	journal.open()
	journal.turn_to(journal._decisions_page())
	var written := _page_text()
	_expect(written.contains(Proposals.QUESTIONS[Proposals.WATER]), "the question is there: " + written)
	for group: StringName in [&"town", &"farms"]:
		_expect(written.contains(Proposals.ALL[Proposals.WATER][group].page), "%s is under it: %s" % [group, written])
		_expect(written.contains(Proposals.SHORT[group] + ": "), "by group: " + written)
	_expect(not written.contains(Proposals.ALL[Proposals.WATER][&"fernwood"].page), "whoever was not heard is not there")
	_expect(not written.contains("Nothing yet"), "something is written")
	_expect(journal._tabs[journal._decisions_page()].theme_type_variation != &"JournalTabEmpty", "its tab is not empty")
	journal.hide()
	main.free()
	await _start({})
	main.journal.open()
	main.journal.turn_to(main.journal._decisions_page())
	_expect(_page_text() == written, "after a restart, too: " + _page_text())
	main.journal.hide()
	main.session.world_state.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	main.journal.open()
	main.journal.turn_to(main.journal._places_page())
	main.journal.turn_to(main.journal._decisions_page())
	var decided := _page_text()
	_expect(not decided.contains(Proposals.QUESTIONS[Proposals.WATER]), "dropped once decided: " + decided)
	_expect(not decided.contains(Proposals.ALL[Proposals.WATER][&"town"].page), "and its proposals with it: " + decided)
	main.free()


## Said the first time only; once decided, what was asked for, where they speak already.
func _test_said_once_then_remembered() -> void:
	DirAccess.remove_absolute(_path)
	await _start({&"guardian_calmed": true, WaterDecision.FACT: WaterDecision.POOL})
	var doctor_words: Array = Proposals.ALL[Proposals.HOLLOW][&"fernwood"].words
	var first: PackedStringArray = main.world.get_node("Remembrance").words_for(&"doctor")
	_expect(first.is_empty(), "the doctor first has to hear who the player is: %s" % first)
	main.session.world_state.set_fact(&"doctor_met", true)
	first = main.world.get_node("Remembrance").words_for(&"doctor")
	_expect(first.has(doctor_words[0]), "then the doctor proposes for the caps: %s" % first)
	var again: PackedStringArray = main.world.get_node("Remembrance").words_for(&"doctor")
	_expect(not again.has(doctor_words[0]), "and does not say it twice: %s" % again)
	var milliner := await _speak_to(&"milliner")
	var after: String = Proposals.ALL[Proposals.WATER][&"fernwood"].after[WaterDecision.POOL]
	_expect(milliner.has(after), "the milliner remembers what Fernwood asked for: %s" % milliner)
	main.free()


func _test_decided_today() -> void:
	DirAccess.remove_absolute(_path)
	await _start({&"doctor_met": true})
	var town: Dictionary = Proposals.ALL[Proposals.WATER][&"town"]
	var first: PackedStringArray = main.world.get_node("Remembrance").words_for(&"porter")
	_expect(first.has(town.words[0]), "the porter proposes before the decision")
	main.session.world_state.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	var after: String = town.after[WaterDecision.TOWN]
	var decided: PackedStringArray = main.world.get_node("Remembrance").words_for(&"porter")
	_expect(decided.has(after), "the porter remembers the decision even on the day of the proposal")
	var day := main.session.clock.day
	main.free()
	await _start({})
	var facts := main.session.world_state
	_expect(facts.get_fact(WaterDecision.FACT, "") == WaterDecision.TOWN, "the town decision survived restart")
	_expect(facts.get_fact(Proposals.after_said(&"porter"), 0) == day, "the response day survived restart")
	var restarted: PackedStringArray = main.world.get_node("Remembrance").words_for(&"porter")
	_expect(not restarted.has(after), "the decision line stays heard across a restart")
	main.free()


## What they had asked for is said once a day, also when a new proposal comes the same day,
## and also after a restart.
func _test_after_once_a_day() -> void:
	DirAccess.remove_absolute(_path)
	await _start({WaterDecision.FACT: WaterDecision.TOWN})
	var after: String = Proposals.ALL[Proposals.WATER][&"town"].after[WaterDecision.TOWN]
	var register: String = Proposals.ALL[Proposals.HOLLOW][&"town"].words[0]
	var first: PackedStringArray = main.world.get_node("Remembrance").words_for(&"porter")
	_expect(first.has(after), "the porter remembers what the town asked for: %s" % first)
	# The same day the guardian is calmed, and the caps are something to speak of.
	main.session.world_state.set_fact(&"guardian_calmed", true)
	var again: PackedStringArray = main.world.get_node("Remembrance").words_for(&"porter")
	_expect(again.has(register), "then the porter proposes for the caps: %s" % again)
	_expect(not again.has(after), "and does not say again what was said today: %s" % again)
	main.session.save()
	main.free()
	await _start({})
	var restarted: PackedStringArray = main.world.get_node("Remembrance").words_for(&"porter")
	_expect(not restarted.has(after) and not restarted.has(register), "not after a restart either: %s" % restarted)
	main.session.clock.day += 1
	var tomorrow: PackedStringArray = main.world.get_node("Remembrance").words_for(&"porter")
	_expect(tomorrow.has(after), "but the next day: %s" % tomorrow)
	main.free()


# --- Helpers ------------------------------------------------------------------


func _start(facts: Dictionary) -> void:
	main = load("res://src/main/main.tscn").instantiate()
	if facts.size() > 0 and FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	main.save_store = SaveStore.new(_path)
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main.session.world_state.set_fact(Millinery.MET, true)
	for fact: StringName in facts:
		main.session.world_state.set_fact(fact, facts[fact])
	root.add_child(main)
	await _physics(3)


func _speak_to(id: StringName) -> PackedStringArray:
	for creature in main.world._creatures:
		creature.leave(1000.0)
	main.world.place_player(main.world.get_node("Remembrance")._place_of(id) + Vector2(0, 30))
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


func _page_text() -> String:
	var lines: PackedStringArray = []
	for side: Node in [main.journal._left, main.journal._right]:
		for label: Label in side.find_children("*", "Label", true, false):
			if not label.is_queued_for_deletion():
				lines.append(label.text)
	return "\n".join(lines)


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
