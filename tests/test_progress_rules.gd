extends SceneTree
## EXP, levels, moves and evolution. Every number is worked out by hand from
## docs/book/src/making/progress.md, "Progress".

const WILD := BattleState.Kind.WILD
const RIVAL := BattleState.Kind.RIVAL
const GUARDIAN := BattleState.Kind.GUARDIAN

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_needed()
	_test_award()
	_test_share()
	_test_levels()
	_test_moves()
	_test_evolution()
	print("progress rules: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_needed() -> void:
	_same(_creature("mossling", 1).experience_to_next_level(), 420, "Mossling leaves level 1")
	_same(_creature("mossling", 7).experience_to_next_level(), 1920, "420 + 6 * 250")
	_same(_creature("ampust", 5).experience_to_next_level(), 1620, "620 + 4 * 250")
	for definition in ContentCatalog.creatures():
		_expect(definition.base_exp >= 420 and definition.base_exp <= 800, "%s base EXP" % definition.id)


func _test_award() -> void:
	var one: Array[CreatureInstance] = [_creature("mossling", 5)]
	var two: Array[CreatureInstance] = [_creature("mossling", 5), _creature("gloamoth", 6)]
	_same(ProgressRules.award(one, WILD), 850, "wild: 5 * 170")
	_same(ProgressRules.award(one, RIVAL), 1275, "rival: 850 * 1.5")
	_same(ProgressRules.award(one, GUARDIAN), 1700, "guardian: 850 * 2")
	_same(ProgressRules.award(two, RIVAL), 2805, "two of the rival's: 11 * 170 * 1.5")


func _test_share() -> void:
	var fighter := _creature("ampust", 5)
	var watcher := _creature("mossling", 5)
	var fainted := _creature("cindervole", 5)
	fainted.current_hp = 0
	var fainted_fighter := _creature("gloamoth", 5)
	fainted_fighter.current_hp = 0
	var friend := _creature("brackenewt", 4)
	var party: Array[CreatureInstance] = [fighter, watcher, fainted, fainted_fighter, friend]
	var fighters: Array[CreatureInstance] = [fighter, fainted_fighter]
	var opponents: Array[CreatureInstance] = [friend]
	var gains := ProgressRules.share(party, fighters, opponents, WILD)
	_same(gains.size(), 4, "the new friend is left out")
	_same(friend.experience, 0, "and gets nothing for itself")
	_same(fighter.experience, 680, "a fighter gets all of 4 * 170")
	_same(watcher.experience, 340, "the rest of the party half")
	_same(fainted.experience, 0, "a fainted one nothing")
	_same(fainted_fighter.experience, 0, "even if it fought")


func _test_levels() -> void:
	# One short of a level, then exactly at it.
	var creature := _creature("mossling", 5)
	creature.current_hp = 20
	var gain := ProgressRules.gain(creature, 1419)
	_same([creature.level, creature.experience, creature.current_hp, gain.levels()], [5, 1419, 20, 0], "1419 of 1420")
	gain = ProgressRules.gain(creature, 1)
	_same([creature.level, creature.experience, creature.current_hp, gain.levels()], [6, 0, 22, 1], "exactly 1420")

	# Three levels at once. Leaving 4, 5 and 6 takes 1170 + 1420 + 1670 = 4260.
	creature = _creature("mossling", 4)
	creature.current_hp = 10
	creature.experience = 100
	gain = ProgressRules.gain(creature, 4260)
	_same([creature.level, creature.experience], [7, 100], "three levels and the 100 it had")
	_same([creature.current_hp, creature.max_hp(), gain.hp], [16, 42, 6], "2 HP for each level")
	_same(gain.new_moves, [&"ivy_snare", &"moss_poultice"] as Array[StringName], "moves from level 6 and 7")
	var steps := []
	for step in gain.steps:
		steps.append([step.level, step.from, step.to, step.needed])
	_same(steps, [[4, 100, 1170, 1170], [5, 0, 1420, 1420], [6, 0, 1670, 1670], [7, 0, 100, 1920]], "steps")

	# The rules give a fainted creature no EXP; if it levels it stays fainted.
	creature = _creature("mossling", 5)
	creature.current_hp = 0
	gain = ProgressRules.gain(creature, 1420)
	_same([creature.level, creature.current_hp, gain.hp], [6, 0, 0], "fainted stays fainted")


func _test_moves() -> void:
	var creature := _creature("mossling", 5)
	ProgressRules.gain(creature, 1420 + 1670)
	var first: Array[StringName] = [&"leaf_flick", &"burr_toss", &"stump_bump", &"dew_rest"]
	_same(creature.equipped_moves, first, "full places are not touched")
	_expect(creature.known_moves.has(&"ivy_snare") and creature.known_moves.has(&"moss_poultice"), "but both are known")
	_same(ProgressRules.replaceable_moves(creature, &"ivy_snare"), first.slice(0, 3), "a technique for a technique")
	_same(ProgressRules.replaceable_moves(creature, &"moss_poultice"), first.slice(3), "an Instinct for the Instinct")
	_expect(ProgressRules.replace_move(creature, &"burr_toss", &"ivy_snare"), "replace a technique")
	_expect(ProgressRules.replace_move(creature, &"dew_rest", &"moss_poultice"), "replace the Instinct")
	var changed: Array[StringName] = [&"leaf_flick", &"ivy_snare", &"stump_bump", &"moss_poultice"]
	_same(creature.equipped_moves, changed, "each in the old one's place")
	_expect(creature.known_moves.has(&"burr_toss"), "the old one is still known")
	_expect(not ProgressRules.replace_move(creature, &"leaf_flick", &"dew_rest"), "no second Instinct")
	_expect(not ProgressRules.replace_move(creature, &"burr_toss", &"dew_rest"), "nothing to replace")
	_expect(not ProgressRules.replace_move(creature, &"leaf_flick", &"barrow_slam"), "not an unknown move")
	_same(creature.equipped_moves, changed, "a refused change changes nothing")

	# With a free place the move is equipped at once.
	creature = _creature("mossling", 5)
	creature.equip([&"leaf_flick", &"dew_rest"])
	ProgressRules.gain(creature, 1420)
	_same(creature.equipped_moves, [&"leaf_flick", &"ivy_snare", &"dew_rest"] as Array[StringName], "a free place is used")


func _test_evolution() -> void:
	_expect(ProgressRules.next_form(_creature("mossling", 6)) == null, "not before level 7")
	_expect(ProgressRules.next_form(_creature("ampust", 50)) == null, "Ampust has no other form")
	var creature := _creature("mossling", 8, "Button")
	creature.current_hp = 33
	creature.experience = 40
	creature.status = &"poisoned"
	creature.wear(&"copper_goggles")
	creature.wear(&"green_neckerchief")
	var worn := creature.cosmetics.duplicate()
	var equipped := creature.equipped_moves.duplicate()
	var known := creature.known_moves.duplicate()
	var form := ProgressRules.next_form(creature)
	_same(form.id, &"mossbarrow", "from level 7")
	_same(ProgressRules.next_form(_creature("mossling", 7)), form, "at once")
	var evolution := ProgressRules.evolve(creature, form)
	_same([creature.definition.id, creature.nickname, creature.level], [&"mossbarrow", "Button", 8], "species, name, level")
	# 33 of 28 + 16 = 44 is 3/4; 3/4 of 38 + 16 = 54 is 40.5.
	_same([creature.current_hp, creature.max_hp()], [41, 54], "the share of HP")
	_same([creature.experience, creature.status], [40, &"poisoned"], "EXP and status")
	_same(creature.cosmetics, worn, "cosmetics")
	_expect(evolution.taken_off.is_empty(), "nothing taken off")
	_same(creature.equipped_moves, equipped, "equipped moves")
	_same(creature.known_moves, known + ([&"barrow_slam"] as Array[StringName]), "known moves and the new form's own")
	_same(evolution.new_moves, [&"barrow_slam"] as Array[StringName], "reported as new")
	_expect(ProgressRules.next_form(creature) == null, "Mossbarrow is fully grown")

	# Evolving later, it does not miss what the new form learned earlier.
	creature = _creature("mossling", 11)
	evolution = ProgressRules.evolve(creature, ProgressRules.next_form(creature))
	_same(evolution.new_moves, [&"barrow_slam", &"old_growth"] as Array[StringName], "moves up to level 11")
	_same(creature.nickname, "Mossbarrow", "one without a name goes by its species")
	_same(creature.current_hp, creature.max_hp(), "full HP stays full")

	creature = _creature("mossling", 8)
	creature.current_hp = 0
	ProgressRules.evolve(creature, ProgressRules.next_form(creature))
	_same(creature.current_hp, 0, "fainted stays fainted")
	creature = _creature("brackenewt", 9)
	creature.current_hp = 1
	ProgressRules.evolve(creature, ContentCatalog.creature(&"mossbarrow"))
	_same(creature.current_hp, 1, "1 of 52 is still 1 of 56")

	# Every real creature can wear something, so an invented form without
	# attachment points stands in for one that cannot.
	var bare: CreatureDefinition = ContentCatalog.creature(&"mossbarrow").duplicate()
	bare.id = &"bare"
	creature = _creature("mossling", 8)
	creature.wear(&"copper_goggles")
	evolution = ProgressRules.evolve(creature, bare)
	_same(evolution.taken_off, [&"copper_goggles"] as Array[StringName], "taken off")
	_expect(creature.cosmetics.is_empty(), "and no longer worn")


func _creature(id: StringName, level: int, given_name := "") -> CreatureInstance:
	return CreatureInstance.new(ContentCatalog.creature(id), level, given_name)


func _same(actual: Variant, expected: Variant, label: String) -> void:
	_expect(actual == expected, "%s: %s, not %s" % [label, expected, actual])


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
