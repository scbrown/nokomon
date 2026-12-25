extends SceneTree
## The caps in the Hollow, with a temporary save: whom the player has to hear and what they
## have to see before anybody can decide, that nothing is decided by habit, and for each of the
## three answers what it changes in the Hollow, in Brassleaf, at the clinic, for the people and
## for Antlermoth. The sign of the answer in between fades, and costs more, until it is made
## again. All of it is still so after a restart, and a game saved by an older version is asked,
## too, and loses nothing until it goes back. The lanterns may end a talk with Antlermoth that is
## still open: the player is told before, and the journal closes it; no other answer changes it.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Caps := preload("res://src/world/features/hollow_caps.gd")
const Guardian := preload("res://src/world/features/guardian.gd")
const TOWN_PEOPLE: Array[String] = ["elder", "child", "porter"]
const OLD_SAVE := "res://tests/fixtures/old_saves/ef2a50cc/farms_done.json"
## How far the talk with Antlermoth had come when the caps were decided.
const ASKED := "asked"
const NOT_ASKED := "not asked"
const ANSWERED := "answered"
## The listening lesson was learned, but nobody ever listened to Antlermoth itself.
const NEVER_HEARD := "never heard"
## Where the player would stand to listen to it.
const BESIDE_IT := Guardian.ASIDE + Vector2(0, 60)

var failures := 0
var main: Main
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.size = Vector2i(1280, 720)
	_test_rules()
	_folder = DirAccess.create_temp("nokomon_hollow_test")
	_path = _folder.get_current_dir().path_join("save.json")
	for goes: String in HollowDecision.ANSWERS:
		if FileAccess.file_exists(_path):
			DirAccess.remove_absolute(_path)
		await _start()
		var before := _what_is_said()
		await _test_learning()
		await _test_nothing_by_habit()
		await _test_answer(goes)
		await _test_changes(goes, before)
		if goes == HollowDecision.SLEEP:
			await _test_sign()
		await _test_restart(goes)
		main.free()
	await _test_talk(HollowDecision.LIGHT, ASKED)
	await _test_talk(HollowDecision.LIGHT, NOT_ASKED)
	await _test_talk(HollowDecision.LIGHT, ANSWERED)
	await _test_talk(HollowDecision.LIGHT, NEVER_HEARD)
	await _test_talk(HollowDecision.LEFT, ASKED)
	await _test_talk(HollowDecision.SLEEP, ASKED)
	await _test_old_save()
	_folder = null
	print("hollow decision: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- Rules --------------------------------------------------------------------


func _test_rules() -> void:
	var facts := WorldState.new()
	_expect(HollowDecision.made(facts) == HollowDecision.UNDECIDED, "nothing is decided at first")
	for damaged: Variant in ["through", "", 3, true]:
		facts = WorldState.new()
		facts.set_fact(HollowDecision.FACT, damaged)
		_expect(HollowDecision.made(facts) == HollowDecision.UNDECIDED, "a damaged save with %s is undecided" % damaged)
	facts = WorldState.new()
	for fact: StringName in [HollowDecision.GATHERER_HEARD, HollowDecision.DOCTOR_HEARD, HollowDecision.CROWN_SEEN]:
		facts.set_fact(fact, true)
	_expect(not HollowDecision.has_begun(facts) and not HollowDecision.is_open(facts), "nobody gathers there before the spring is open")
	facts.set_fact(&"guardian_calmed", true)
	_expect(not HollowDecision.is_open(facts), "nor while its water is undecided")
	facts.set_fact(WaterDecision.FACT, WaterDecision.POOL)
	_expect(HollowDecision.is_open(facts), "then whoever has heard and seen all can decide")
	for fact: StringName in [HollowDecision.GATHERER_HEARD, HollowDecision.DOCTOR_HEARD, HollowDecision.CROWN_SEEN]:
		facts.set_fact(fact, false)
		_expect(not HollowDecision.is_open(facts), "but not without %s" % fact)
		facts.set_fact(fact, true)
	_expect(HollowDecision.gatherer(facts, 0) == HollowDecision.HURT and HollowDecision.basket(facts, 0) == HollowDecision.EMPTY, "before, the gatherer is hurt and has nothing")
	var states := {
		HollowDecision.LIGHT: [HollowDecision.WELL, HollowDecision.FULL, false],
		HollowDecision.LEFT: [HollowDecision.GONE, HollowDecision.EMPTY, true],
		HollowDecision.SLEEP: [HollowDecision.WELL, HollowDecision.HALF, true],
	}
	for goes: String in HollowDecision.ANSWERS:
		var after := WorldState.decode(facts.encode())
		HollowDecision.make(after, goes, 5)
		var kept := WorldState.decode(after.encode())
		_expect(HollowDecision.made(kept) == goes, "a save keeps '%s'" % goes)
		_expect([HollowDecision.gatherer(kept, 5), HollowDecision.basket(kept, 5), HollowDecision.is_guardian_there(kept)] == states[goes], "gatherer, basket and Antlermoth after '%s'" % goes)
	var sleep := WorldState.new()
	HollowDecision.make(sleep, HollowDecision.SLEEP, 5)
	_expect(HollowDecision.is_sign_kept(sleep, 5 + HollowDecision.SIGN_DAYS), "a sign holds for some days")
	_expect(not HollowDecision.is_sign_kept(sleep, 6 + HollowDecision.SIGN_DAYS), "and then it has faded")
	_expect(HollowDecision.gatherer(sleep, 6 + HollowDecision.SIGN_DAYS) == HollowDecision.HURT and HollowDecision.basket(sleep, 6 + HollowDecision.SIGN_DAYS) == HollowDecision.EMPTY, "which costs more than the half")
	var damaged := WorldState.new()
	damaged.set_fact(HollowDecision.FACT, HollowDecision.SLEEP)
	damaged.set_fact(HollowDecision.SIGN_DAY, "yesterday")
	_expect(not HollowDecision.is_sign_kept(damaged, 5), "a damaged sign day is no sign")


# --- Learning both sides --------------------------------------------------------


func _test_learning() -> void:
	var facts := main.session.world_state
	_expect(_gatherer().visible and _gatherer().animation == &"hurt_down", "the gatherer stands by the clinic, with an arm in a sling")
	_expect(_guardian_is_there(), "Antlermoth is in the Hollow")
	var lines := await _use_patch()
	_expect(Caps.NEEDS_GATHERER in lines, "the caps lead to whoever cut them: %s" % [lines])
	lines = await _use(Caps.GATHERER + Vector2(0, 36))
	_expect(lines == Caps.GATHERER_NEED and facts.get_fact(HollowDecision.GATHERER_HEARD), "the gatherer tells of the caps: %s" % [lines])
	_expect(Caps.NEEDS_DOCTOR in await _use_patch(), "then they lead to the doctor")
	lines = await _see_doctor()
	_expect(Caps.DOCTOR_NEED[1] in lines and facts.get_fact(HollowDecision.DOCTOR_HEARD), "the doctor has a reason too: %s" % [lines])
	_expect(SaveStore.new(_path).load_save().world.get_fact(HollowDecision.DOCTOR_HEARD) == true, "and that is saved")
	# Antlermoth shows its reason only to a familiar that can listen.
	facts.set_fact(Familiar.LISTEN_FACT, false)
	_expect(Caps.NEEDS_LISTENING.replace("{name}", "Wick") in await _use_patch(), "a familiar that cannot listen does not understand it yet")
	_expect(not facts.get_fact(HollowDecision.CROWN_SEEN), "so nothing is seen")
	facts.set_fact(Familiar.LISTEN_FACT, true)
	lines = await _use_patch()
	_expect(lines.size() == Caps.CROWN.size() and lines[1] == Caps.CROWN[1], "Antlermoth shows what it guards, without a word: %s" % [lines])
	_expect(facts.get_fact(HollowDecision.CROWN_SEEN) and HollowDecision.is_open(facts), "now it can be decided")


# --- Deciding -------------------------------------------------------------------


## Neither pressing on nor leaving it decides anything.
func _test_nothing_by_habit() -> void:
	var facts := main.session.world_state
	await _use_patch(false)
	var options := await _read_to_options()
	var wanted := PackedStringArray(HollowDecision.ANSWERS.map(func(goes: String) -> String: return Caps.OPTIONS[goes]))
	wanted.append(Caps.LEAVE)
	_expect(options == wanted, "three answers and a way out: %s" % [options])
	await _press(KEY_F)
	_expect(_options()[0] == "Not yet", "the careful answer comes first")
	await _press(KEY_F)
	await _physics(3)
	_expect(HollowDecision.made(facts) == HollowDecision.UNDECIDED and main.world.player.input_enabled, "pressing on decides nothing")
	await _use_patch(false)
	await _choose(Caps.LEAVE)
	await _physics(3)
	_expect(HollowDecision.made(facts) == HollowDecision.UNDECIDED and main.world.player.input_enabled, "nor does leaving it")


func _test_answer(goes: String) -> void:
	var day := main.session.clock.day
	await _use_patch(false)
	var explained := " ".join(await _read_until_options())
	for cost in ["lanterns", "tallow", "every few days"]:
		_expect(explained.contains(cost), "every price is named before: %s" % cost)
	await _choose(Caps.OPTIONS[goes])
	await _choose(Caps.CONFIRM[goes][1])
	await _seconds(1.0)
	_expect(HollowDecision.made(main.session.world_state) == goes, "'%s' is decided" % goes)
	_expect(HollowDecision.made(SaveStore.new(_path).load_save().world) == goes, "and saved")
	_expect(_text() == Caps.WORK[goes].replace("{name}", "Wick"), "days go by: %s" % _text())
	_expect(main.session.clock.day >= day + Caps.DAYS[goes] - 1, "as many as it says")
	await _press(KEY_F)
	await _seconds(1.0)
	_expect(_text() == HollowDecision.familiar_line(goes, "Wick"), "the familiar has its say: %s" % _text())
	await _finish_talking()
	_expect(main.world.player.input_enabled, "and the player walks on")
	var lines := await _use_patch()
	if goes == HollowDecision.SLEEP:
		_expect(lines == PackedStringArray([Caps.DECIDED[goes]]), "the sign is fresh: %s" % [lines])
	else:
		_expect(lines == PackedStringArray([Caps.DECIDED[goes]]), "nobody is asked twice: %s" % [lines])


# --- What has changed -------------------------------------------------------------


func _what_is_said() -> Dictionary:
	var told := {}
	for id in TOWN_PEOPLE:
		told[id] = main.world.get_node("TownWater").lines_of(id)
	var caps := _caps()
	told["patch"] = caps._patch.texture
	told["basket"] = caps._basket.texture
	told["gatherer"] = [caps._gatherer.visible, caps._gatherer.animation]
	told["lanterns"] = caps._lanterns[0].visible
	told["journal"] = main.session.journal.decisions().size()
	told["antlermoth"] = _guardian_is_there()
	return told


func _test_changes(goes: String, before: Dictionary) -> void:
	var after := _what_is_said()
	for id in TOWN_PEOPLE:
		_expect(after[id] != before[id], "'%s': %s says something new" % [goes, id])
		_expect(main.world.get_node("TownWater").HOLLOW_LINES[id][goes] in after[id], "'%s': %s speaks of the caps" % [goes, id])
	_expect(after.patch != before.patch, "'%s': the caps look different" % goes)
	_expect(after.journal == before.journal + 1, "'%s' is one more page in the journal" % goes)
	var page: DecisionDefinition = main.session.journal.decisions()[-1]
	_expect(page.value == goes and not page.price.is_empty(), "'%s': the page names the price: %s" % [goes, page.price])
	match goes:
		HollowDecision.LIGHT:
			_expect(not after.antlermoth and after.lanterns, "lanterns hang, and Antlermoth has gone")
			_expect(after.gatherer == [true, &"idle_down"] and after.basket != before.basket, "the gatherer is well, with a full basket")
			_expect(main.world.get_node("Guardian").mark_over(Guardian.ASIDE + Vector2(0, 60)) == WorldFeature.NOBODY, "and nobody answers where it rested")
			_expect(not main.world.get_node("Guardian").blocks(Guardian.ASIDE), "nor stands in the way")
		HollowDecision.LEFT:
			_expect(after.antlermoth and not after.lanterns, "Antlermoth stays")
			_expect(not after.gatherer[0], "the gatherer has gone")
			_expect(await _use(Caps.BASKET + Vector2(0, 33)) == Caps.BASKET_GONE, "and has left a note in the basket")
		HollowDecision.SLEEP:
			_expect(after.antlermoth and not after.lanterns and _caps()._sign.visible, "Antlermoth stays, and the sign is on the root")
			_expect(after.gatherer == [true, &"idle_down"] and after.basket != before.basket, "the gatherer is well, with half a basket")
	if goes != HollowDecision.LEFT:
		var lines := await _use(Caps.GATHERER + Vector2(0, 36))
		_expect(lines == PackedStringArray(Caps.GATHERER_AFTER[goes]), "'%s': the gatherer tells of it: %s" % [goes, lines])
	var doctor := await _see_doctor()
	_expect(Caps.DOCTOR_AFTER[goes] in doctor, "'%s': and so does the doctor: %s" % [goes, doctor])


## The sign fades, and then the gatherer goes in alone. Making it again mends that.
func _test_sign() -> void:
	main.session.clock.day += HollowDecision.SIGN_DAYS + 1
	main.session.clock.turned.emit()
	await _physics(2)
	_expect(_gatherer().animation == &"hurt_down", "without the sign the gatherer is hurt again")
	_expect(_caps()._basket.texture == WorldArt.generated("cap_basket_empty") and not _caps()._sign.visible, "and has nothing")
	_expect(await _use(Caps.GATHERER + Vector2(0, 36)) == Caps.GATHERER_LAPSED, "and asks for it")
	_expect(Caps.DOCTOR_LAPSED in await _see_doctor(), "the doctor says so too")
	var lines := await _use_patch()
	_expect(lines == PackedStringArray([Caps.SIGN_FADED, Caps.SIGN_AGAIN.replace("{name}", "Wick")]), "at the root it is made again: %s" % [lines])
	_expect(_gatherer().animation == &"idle_down" and _caps()._sign.visible, "and the gatherer goes on")
	_expect(HollowDecision.is_sign_kept(SaveStore.new(_path).load_save().world, main.session.clock.day), "which is saved")


func _test_restart(goes: String) -> void:
	var said := _what_is_said()
	main.free()
	await _start()
	_expect(HollowDecision.made(main.session.world_state) == goes, "'%s' is still so after a restart" % goes)
	var now := _what_is_said()
	for what: String in said:
		_expect(now[what] == said[what], "'%s' after a restart: %s" % [goes, what])


# --- The talk with Antlermoth ----------------------------------------------------


## The caps are decided with the talk at `talk`: what the caps say before, and what is left of the
## talk after, also after a restart.
func _test_talk(goes: String, talk: String) -> void:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	await _start()
	var facts := main.session.world_state
	match talk:
		ASKED:
			# It asked, and the player showed it nothing yet.
			OldTalk.note_heard(OldTalk.ANTLERMOTH, facts, OldTalk.pictures(OldTalk.ANTLERMOTH, main.session))
		NOT_ASKED:
			# Heard only before the water was given away, when it asks nothing.
			OldTalk.note_heard(OldTalk.ANTLERMOTH, facts, [&"water_both", &"crown"] as Array[StringName])
		ANSWERED:
			OldTalk.note_heard(OldTalk.ANTLERMOTH, facts, OldTalk.pictures(OldTalk.ANTLERMOTH, main.session))
			OldTalk.keep_answer(facts, &"both")
		NEVER_HEARD:
			pass
	for fact: StringName in [HollowDecision.GATHERER_HEARD, HollowDecision.DOCTOR_HEARD, HollowDecision.CROWN_SEEN]:
		facts.set_fact(fact, true)
	main.session.save()
	var label := "'%s' with the question %s" % [goes, talk]
	var line_before := OldTalk.line(OldTalk.ANTLERMOTH, facts)
	_expect((OldTalk.is_asked(facts)) == (talk == ASKED), "%s: the question is open only if it was asked and not answered" % label)
	await _use_patch(false)
	var explained := await _read_until_options()
	var warned := Caps.UNANSWERED in explained
	_expect(warned == (talk == ASKED), "%s: the caps say before that it will not hear the answer: %s" % [label, explained])
	if warned:
		_expect(explained.find(Caps.UNANSWERED) == explained.find(Caps.EXPLANATION[1]) + 1, "%s: right after what the light costs" % label)
	await _choose(Caps.OPTIONS[goes])
	await _choose(Caps.CONFIRM[goes][1])
	await _seconds(1.0)
	await _finish_talking()
	_expect(HollowDecision.made(facts) == goes, "%s is decided" % label)
	_test_what_is_left(goes, talk, line_before, label)
	main.free()
	await _start()
	_expect(HollowDecision.made(main.session.world_state) == goes, "%s is still so after a restart" % label)
	_test_what_is_left(goes, talk, line_before, label + " after a restart")
	main.free()


func _test_what_is_left(goes: String, talk: String, line_before: String, label: String) -> void:
	var facts := main.session.world_state
	var listening := main.world.get_node("Listening")
	var line := OldTalk.line(OldTalk.ANTLERMOTH, facts)
	var replies := OldTalk.replies(OldTalk.ANTLERMOTH, facts)
	_expect(StoryGuide.step(main.session.party, facts) != StoryGuide.LISTEN, "%s: the guide does not lead to it" % label)
	if goes != HollowDecision.LIGHT:
		# Leaving the Hollow to it, or gathering while it sleeps, changes nothing about the talk.
		_expect(line == line_before, "%s: the journal says what it said before: %s" % [label, line])
		_expect(replies == OldTalk.REPLIES, "%s: it still asks" % label)
		_expect(listening._who_is_at(BESIDE_IT) == OldTalk.ANTLERMOTH, "%s: and can be listened to" % label)
		_expect(not listening._stone.visible, "%s: no stone before an answer" % label)
		return
	_expect(not line.contains("wait"), "%s: nothing says that it can wait: %s" % [label, line])
	_expect(replies.is_empty(), "%s: nobody can answer it any more" % label)
	_expect(listening._who_is_at(BESIDE_IT) == &"" and listening.mark_over(BESIDE_IT) == WorldFeature.NOBODY, "%s: no mark where it rested" % label)
	match talk:
		ASKED:
			_expect(line == OldTalk.UNANSWERED, "%s: the journal closes the talk: %s" % [label, line])
			_expect(OldTalk.is_understood(OldTalk.ANTLERMOTH, facts), "%s: in ink, for good" % label)
			_expect(not OldTalk.is_asked(facts), "%s: no question is open" % label)
			_expect(not listening._stone.visible, "%s: and no stone" % label)
		NOT_ASKED:
			_expect(not line.contains("asked") and line != line_before, "%s: the journal speaks of no question: %s" % [label, line])
			_expect(not OldTalk.is_asked(facts) and not listening._stone.visible, "%s: and there is no stone" % label)
		ANSWERED:
			_expect(line == line_before and OldTalk.answer(facts) == "both", "%s: the answer is kept: %s" % [label, line])
			_expect(listening._stone.visible, "%s: and so is the stone" % label)
		NEVER_HEARD:
			# Nothing in the journal may still send the player to a creature that is gone.
			_expect(line != line_before and not line.contains("asked") and not line.contains("listen"), "%s: the journal sends nobody to it: %s" % [label, line])
			_expect(OldTalk.is_known(OldTalk.ANTLERMOTH, facts), "%s: its page has its name, not a question mark" % label)
			_expect(OldTalk.is_understood(OldTalk.ANTLERMOTH, facts), "%s: in ink, for good" % label)
			_expect(OldTalk.heard(OldTalk.ANTLERMOTH, facts).is_empty() and not listening._stone.visible, "%s: nothing heard, and no stone" % label)


# --- An older game ----------------------------------------------------------------


## Whoever calmed Antlermoth in an older version is asked too, and loses nothing until then.
func _test_old_save() -> void:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	DirAccess.copy_absolute(ProjectSettings.globalize_path(OLD_SAVE), _path)
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await _settle()
	var facts := main.session.world_state
	_expect(facts.get_fact(&"guardian_calmed") and WaterDecision.made(facts) != WaterDecision.UNDECIDED, "the old game had calmed it and given the water away")
	_expect(HollowDecision.made(facts) == HollowDecision.UNDECIDED, "nothing is decided for it")
	_expect(_gatherer().visible and _guardian_is_there(), "the gatherer is there, and so is Antlermoth")
	for id in TOWN_PEOPLE:
		_expect(not main.world.get_node("TownWater").HOLLOW_LINES[id].values().any(func(line: String) -> bool: return line in main.world.get_node("TownWater").lines_of(id)), "%s says nothing of an answer that nobody gave" % id)
	_expect(Caps.NEEDS_GATHERER in await _use_patch(), "the caps ask the old game, too")
	await _use(Caps.GATHERER + Vector2(0, 36))
	await _see_doctor()
	facts.set_fact(Familiar.LISTEN_FACT, true)
	await _use_patch()
	_expect(HollowDecision.is_open(facts), "and it can decide like anybody")
	main.free()


# --- Helpers ----------------------------------------------------------------------


## The story is over: the water is given away, and the familiar listens.
func _start() -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	var facts := main.session.world_state
	facts.set_fact(&"familiar_name", "Wick")
	facts.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	for fact: StringName in [&"adaptation_glow", &"guardian_calmed", &"rival_beaten", Familiar.LISTEN_FACT]:
		facts.set_fact(fact, true)
	root.add_child(main)
	await _settle()


func _caps() -> Node:
	return main.world.get_node("HollowCaps")


func _gatherer() -> AnimatedSprite2D:
	return _caps()._gatherer


func _guardian_is_there() -> bool:
	return main.world.get_node("Guardian")._antlermoth.visible


## South of the caps, facing them. Reads all of it unless told not to.
func _use_patch(reads := true) -> PackedStringArray:
	return await _use(Caps.PATCH + Caps.PATCH_SIZE / 2.0 + Vector2(0, 48), reads)


func _use(place: Vector2, reads := true) -> PackedStringArray:
	for creature in main.world._creatures:
		creature.leave(1000.0)
	main.world.place_player(place)
	main.world.player.face("up")
	await _physics(3)
	var has_mark := main.world.mark_place() != WorldFeature.NOBODY
	await _press(KEY_F)
	_expect(has_mark == main.dialogue.visible, "a mark says whether anybody answers at %s" % place)
	return await _read_all() if reads else PackedStringArray()


## Inside the clinic, before the doctor.
func _see_doctor() -> PackedStringArray:
	main.session.heal_party()
	main.world.get_node("Clinic")._put_player(ClinicInside.at(Vector2(218, 276)), "up")
	await _physics(3)
	await _press(KEY_F)
	for tick in 60:
		if main.dialogue.visible:
			break
		await _physics(1)
	var lines := await _read_all()
	return lines


func _options() -> PackedStringArray:
	var result: PackedStringArray = []
	for button: Button in main.dialogue._options.get_children():
		result.append(button.text)
	return result


func _read_until_options() -> PackedStringArray:
	var lines: PackedStringArray = []
	for press in 12:
		if not main.dialogue.visible or not _options().is_empty():
			break
		lines.append(_text())
		await _press(KEY_F)
	return lines


func _read_to_options() -> PackedStringArray:
	await _read_until_options()
	return _options()


func _choose(option: String) -> void:
	var options := await _read_to_options()
	var index := options.find(option)
	_expect(index >= 0, "'%s' is offered: %s" % [option, options])
	for step in maxi(index, 0):
		await _press(KEY_S)
	await _press(KEY_F)


func _read_all() -> PackedStringArray:
	var lines: PackedStringArray = []
	for press in 20:
		if not main.dialogue.visible:
			break
		lines.append(_text())
		await _press(KEY_F)
	return lines


func _finish_talking() -> void:
	await _read_all()


func _text() -> String:
	return main.dialogue._message.text if main.dialogue.visible else ""


func _seconds(seconds: float) -> void:
	await _physics(ceili(seconds * 60))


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
	await _settle()


func _settle() -> void:
	await process_frame
	await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
