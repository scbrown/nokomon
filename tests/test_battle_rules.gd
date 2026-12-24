extends SceneTree

## The affinity table of VISION.md, typed out here so that the data is checked
## against it: affinity, its moves deal double damage to, it takes half from.
const TABLE := [
	["Water", "Fire, Earth, Ghost, Bug", "Fire, Bug, Fungus"],
	["Fire", "Plant, Ice, Bug, Beast", "Plant, Ice, Mystic, Electric"],
	["Earth", "Mystic, Poison, Electric", "Mystic, Poison, Electric, Air"],
	["Air", "Water, Fire", "Fire, Bug, Beast"],
	["Ghost", "Plant, Beast, Dragon, Ghost", "Poison, Beast, Fungus"],
	["Plant", "Water, Earth", "Electric, Water, Air"],
	["Ice", "Water, Earth, Air, Bug, Fungus, Dragon, Plant", "Ice"],
	["Mystic", "Ghost, Dragon, Mystic", "Dragon, Ice, Bug, Fungus"],
	["Poison", "Plant, Water, Ice, Mystic", "Ice, Fungus, Air"],
	["Bug", "Plant, Mystic, Air", "Mystic, Poison, Beast"],
	["Beast", "Mystic", "Bug, Ghost"],
	["Electric", "Air, Dragon", "Air, Fire"],
	["Fungus", "Plant, Bug, Ghost", "Bug, Fungus, Ghost, Air"],
	["Dragon", "Water, Fire, Earth, Beast, Dragon", "Fire, Bug, Ghost"],
]

var failures := 0


func _init() -> void:
	_test_every_affinity_pair()
	_test_known_matchups()
	_test_dual_affinities()
	_test_damage()
	_test_stages()
	_test_a_stage_is_worth_the_same_for_every_technique()
	_test_status_hp_loss()
	if failures == 0:
		print("Battle rules tests passed.")
	quit(1 if failures else 0)


func _test_every_affinity_pair() -> void:
	_expect(ContentCatalog.affinities().size() == TABLE.size(), "the catalog has the 14 affinities")
	var pairs := 0
	for attacking in TABLE:
		for defending in TABLE:
			var expected := 1.0
			if defending[0] in attacking[1].split(", "):
				expected *= 2.0
			if attacking[0] in defending[2].split(", "):
				expected *= 0.5
			var actual := BattleRules.effectiveness(StringName(attacking[0]), StringName(defending[0]))
			_expect(actual == expected, "%s on %s: expected %s, got %s" % [attacking[0], defending[0], expected, actual])
			pairs += 1
	_expect(pairs == 196, "all 14 x 14 pairs")


## Worked out by hand, so a mistake in the loop above cannot hide one.
func _test_known_matchups() -> void:
	_expect(BattleRules.effectiveness(&"Plant", &"Water") == 2.0, "Plant is strong against Water")
	_expect(BattleRules.effectiveness(&"Electric", &"Plant") == 0.5, "Plant takes half from Electric")
	_expect(BattleRules.effectiveness(&"Air", &"Plant") == 0.5, "Plant takes half from Air")
	_expect(BattleRules.effectiveness(&"Water", &"Plant") == 0.5, "Plant takes half from Water")
	_expect(BattleRules.effectiveness(&"Plant", &"Air") == 1.0, "Air does not resist Plant")
	_expect(BattleRules.effectiveness(&"Plant", &"Electric") == 1.0, "Electric does not resist Plant")
	_expect(BattleRules.effectiveness(&"Bug", &"Air") == 1.0, "strength and resistance cancel out")
	_expect(BattleRules.effectiveness(&"Water", &"Fire") == 2.0, "Water is strong against Fire")
	_expect(BattleRules.effectiveness(&"Air", &"Earth") == 0.5, "Earth takes half from Air")
	_expect(BattleRules.effectiveness(&"", &"Earth") == 1.0, "no affinity is neutral")


func _test_dual_affinities() -> void:
	var defender := _definition(&"Ghost", 10, 11)
	defender.secondary_affinity = &"Bug"
	_expect(defender.affinity_label() == "Ghost / Bug", "dual affinities have a readable label")
	_expect(BattleRules.effectiveness_against(&"Ghost", defender) == 2.0, "2 x 1")
	_expect(BattleRules.effectiveness_against(&"Fungus", defender) == 2.0, "Ghost cancels out, Bug takes double")
	_expect(BattleRules.effectiveness_against(&"Poison", defender) == 0.25, "0.5 x 0.5")
	_expect(BattleRules.effectiveness_against(&"Water", defender) == 4.0, "2 x 2")
	_expect(BattleRules.effectiveness_against(&"Plant", defender) == 1.0, "1 x 1")
	for attacking in ContentCatalog.affinities():
		for first in ContentCatalog.affinities():
			for second in ContentCatalog.affinities():
				defender.affinity = first.id
				defender.secondary_affinity = second.id
				_expect(
					BattleRules.effectiveness_against(attacking.id, defender)
					== BattleRules.effectiveness(attacking.id, first.id) * BattleRules.effectiveness(attacking.id, second.id),
					"%s on %s/%s multiplies" % [attacking.id, first.id, second.id]
				)


func _test_damage() -> void:
	var attacker := CreatureInstance.new(_definition(&"Plant", 13, 10), 5)
	var defender := CreatureInstance.new(_definition(&"Water", 10, 11), 4)
	_expect(BattleRules.technique_damage(8, attacker, defender, 2.0) == 22, "(8 + 18 - 15) x 2")
	_expect(BattleRules.technique_damage(8, attacker, defender, 1.0, 1.5) == 17, "one attack stage adds half to 11")
	_expect(BattleRules.technique_damage(8, attacker, defender, 1.0, 2.0 / 3.0) == 7, "one stage down takes a third off")
	_expect(BattleRules.technique_damage(8, attacker, defender, 1.0, 1.0, 1.5) == 7, "one defense stage takes a third off 11")
	_expect(BattleRules.technique_damage(8, attacker, defender, 1.0, 1.0, 2.0) == 6, "two take off half")
	_expect(BattleRules.technique_damage(8, attacker, defender, 1.0, 1.0, 2.0 / 3.0) == 17, "one stage down adds half")
	_expect(BattleRules.technique_damage(1, attacker, defender, 0.1) == 1, "a hit always deals 1")
	_expect(defender.receive_damage(999) == defender.max_hp(), "damage cannot remove more than current HP")
	_expect(defender.current_hp == 0, "HP cannot fall below zero")


func _test_stages() -> void:
	var expected := {-9: 0.4, -3: 0.4, -2: 0.5, -1: 2.0 / 3.0, 0: 1.0, 1: 1.5, 2: 2.0, 3: 2.5, 9: 2.5}
	for stage: int in expected:
		_expect(is_equal_approx(BattleRules.stage_factor(stage), expected[stage]), "stage %d" % stage)


## Weak or strong, a technique keeps the same share of its damage, whether the
## stage is the attacker's or the defender's. Only rounding differs.
func _test_a_stage_is_worth_the_same_for_every_technique() -> void:
	var attacker := CreatureInstance.new(_definition(&"Plant", 11, 10), 5)
	var defender := CreatureInstance.new(_definition(&"Water", 10, 12), 5)
	for power in range(2, 15):
		var plain := BattleRules.technique_damage(power, attacker, defender, 2.0)
		for stage in range(-BattleRules.MAX_STAGE, BattleRules.MAX_STAGE + 1):
			var factor := BattleRules.stage_factor(stage)
			var by_attack := BattleRules.technique_damage(power, attacker, defender, 2.0, factor)
			var by_defense := BattleRules.technique_damage(power, attacker, defender, 2.0, 1.0, factor)
			_expect(absf(by_attack - plain * factor) <= 0.5, "power %d at attack stage %d: %d of %d" % [power, stage, by_attack, plain])
			_expect(absf(by_defense - plain / factor) <= 0.5, "power %d at defense stage %d: %d of %d" % [power, stage, by_defense, plain])
	# The case that showed the fault: 16 damage became 2 at stage -3.
	var weak := BattleRules.technique_damage(9, attacker, defender, 2.0)
	_expect(weak == 16, "a weak technique: %d" % weak)
	_expect(BattleRules.technique_damage(9, attacker, defender, 2.0, BattleRules.stage_factor(-3)) == 6, "keeps two fifths at stage -3")


func _test_status_hp_loss() -> void:
	var scorched := ContentCatalog.status(&"scorched")
	var poisoned := ContentCatalog.status(&"poisoned")
	_expect(BattleRules.status_hp_loss(scorched, 36, 1) == 3, "Scorched takes exactly 1/12")
	_expect(BattleRules.status_hp_loss(scorched, 36, 5) == 3, "Scorched does not grow")
	_expect(BattleRules.status_hp_loss(scorched, 5, 1) == 1, "at least 1")
	var losses := []
	for turn in range(1, 7):
		losses.append(BattleRules.status_hp_loss(poisoned, 48, turn))
	_expect(losses == [3, 6, 9, 12, 12, 12], "Poisoned grows from 1/16 to 4/16: %s" % [losses])
	_expect(BattleRules.status_hp_loss(ContentCatalog.status(&"rooted"), 48, 1) == 0, "Rooted takes nothing")


func _definition(affinity: StringName, attack: int, defense: int) -> CreatureDefinition:
	var result := CreatureDefinition.new()
	result.species_name = "Test"
	result.affinity = affinity
	result.base_max_hp = 30
	result.attack = attack
	result.defense = defense
	return result


func _expect(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)
