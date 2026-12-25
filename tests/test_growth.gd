extends SceneTree
## How each species grows with its levels: one rule in CreatureDefinition, a shape of its own
## for every species, and the same sum for all.

const Checks := preload("res://workbench/creature_checks.gd")
const Maker := preload("res://workbench/creature_maker.gd")
const NumbersPage := preload("res://workbench/pages/numbers_page.gd")
const LAST_LEVEL := 20
## Where the level is used for a statistic. Each goes through the rule.
const USERS: Array[String] = [
	"res://src/data/creature_instance.gd", "res://src/battle/battle_rules.gd",
	"res://src/battle/engine/battle_fighter.gd", "res://src/game/readiness.gd",
	"res://workbench/pages/numbers_page.gd",
]

var failures := 0


func _init() -> void:
	_test_the_rule()
	_test_same_start_grows_apart()
	_test_every_species()
	_test_evolved_forms()
	_test_every_place_uses_the_rule()
	_test_nothing_is_saved()
	_test_old_health()
	_test_words()
	_test_workbench()
	print("growth: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_the_rule() -> void:
	_expect(CreatureDefinition.gained([20, 10, 10, 10], 7) == [14, 7, 7, 7], "even: two health and one of each other a level")
	_expect(CreatureDefinition.gained([18, 11, 10, 11], 5) == [9, 6, 5, 5], "9, 5.5, 5, 5.5: the point left goes to the first of the largest parts")
	_expect(CreatureDefinition.gained([22, 9, 11, 8], 3) == [7, 3, 3, 2], "6.6, 2.7, 3.3, 2.4: the largest parts left get the two points over")
	for species in ContentCatalog.creatures():
		var before: Array[int] = [0, 0, 0, 0]
		for level in range(1, 101):
			var now := CreatureDefinition.gained(species.growth(), level)
			_expect(now.reduce(func(sum: int, part: int) -> int: return sum + part, 0) == 5 * level, "%s gains five at level %d" % [species.id, level])
			for index in now.size():
				_expect(now[index] >= before[index], "%s never loses at level %d: %s, %s" % [species.id, level, before, now])
			before = now
	var plain := CreatureDefinition.new()
	_expect(plain.growth() == CreatureDefinition.EVEN_GROWTH and plain.growth_sum() == CreatureDefinition.GROWTH_SUM, "a new definition grows evenly")
	_expect(plain.max_hp_at(5) == plain.base_max_hp + 10 and plain.speed_at(5) == plain.speed + 5, "two health and one of the others a level, as before")
	var mossling := ContentCatalog.creature(&"mossling")
	_expect(mossling.max_hp_at(9) == mossling.max_hp_at(9) and mossling.speed_at(9) == mossling.speed_at(9), "the same level, the same numbers")
	for level in range(1, LAST_LEVEL):
		_expect(mossling.attack_at(level + 1) >= mossling.attack_at(level), "never less at a higher level")


## Mossling and Cindervole begin with the same numbers. One grows hardier, the other quicker,
## further apart with every ten levels, and both gain the same in all.
func _test_same_start_grows_apart() -> void:
	var moss := ContentCatalog.creature(&"mossling")
	var cinder := ContentCatalog.creature(&"cindervole")
	_expect([moss.base_max_hp, moss.attack, moss.defense, moss.speed] == [cinder.base_max_hp, cinder.attack, cinder.defense, cinder.speed], "the same base")
	_expect(_apart(moss, cinder, 1) == [0, 0, 0, 0], "at level 1 they are alike: %s" % [_apart(moss, cinder, 1)])
	var distance := func(level: int) -> int:
		return _apart(moss, cinder, level).reduce(func(sum: int, part: int) -> int: return sum + absi(part), 0)
	_expect(distance.call(LAST_LEVEL) >= 4 and distance.call(50) > distance.call(LAST_LEVEL), "and then grow apart: %d, %d" % [distance.call(LAST_LEVEL), distance.call(50)])
	var old := _apart(moss, cinder, LAST_LEVEL)
	_expect(old[0] > 0 and old[3] < 0, "Mossling has more health, Cindervole more speed: %s" % [old])
	_expect(_gained(moss, LAST_LEVEL) == _gained(cinder, LAST_LEVEL), "and they have gained the same")
	var them: Array[CreatureInstance] = [CreatureInstance.new(moss, 15), CreatureInstance.new(cinder, 15)]
	_expect(them[0].max_hp() > them[1].max_hp() and them[0].speed() < them[1].speed(), "as creatures in a party, too")
	_expect(FieldJournal.growth_words(moss) != FieldJournal.growth_words(cinder), "and the journal says it differently")


func _test_every_species() -> void:
	var shapes := {}
	for species in ContentCatalog.creatures():
		_expect(species.growth_sum() == CreatureDefinition.GROWTH_SUM, "%s grows %d in ten levels" % [species.id, species.growth_sum()])
		_expect(species.growth().all(func(value: int) -> bool: return value > 0), "%s grows in everything" % species.id)
		_expect(species.growth() != CreatureDefinition.EVEN_GROWTH, "%s has a shape of its own" % species.id)
		_expect(_gained(species, LAST_LEVEL) == _gained(ContentCatalog.creature(&"mossling"), LAST_LEVEL), "%s gains as much as anybody" % species.id)
		shapes[species.growth()] = true
	_expect(shapes.size() >= 10, "they do not all grow alike: %d shapes" % shapes.size())
	var antlermoth := ContentCatalog.creature(&"antlermoth")
	var galewit := ContentCatalog.creature(&"galewit")
	_expect(antlermoth.hp_growth > 20 and antlermoth.speed_growth < 10, "the guardian grows in health, not speed")
	_expect(galewit.speed_growth > 10 and galewit.hp_growth < 20, "the bird in speed")


func _test_evolved_forms() -> void:
	var forms := 0
	for species in ContentCatalog.creatures():
		if species.evolves_to.is_empty():
			continue
		var form := ContentCatalog.creature(species.evolves_to)
		forms += 1
		_expect(Checks.keeps_shape(species, form), "%s grows as %s does, only more so: %s, %s" % [form.id, species.id, form.growth(), species.growth()])
	_expect(forms == 5, "five evolve")
	var flat := CreatureDefinition.new()
	var pointed := CreatureDefinition.new()
	pointed.hp_growth = 26
	pointed.speed_growth = 4
	_expect(Checks.keeps_shape(flat, pointed) and not Checks.keeps_shape(pointed, flat), "a form may not grow flatter")
	var other := CreatureDefinition.new()
	other.hp_growth = 14
	other.speed_growth = 16
	_expect(not Checks.keeps_shape(pointed, other), "nor the other way")


## A species with an odd growth, so that the old rule would give other numbers everywhere.
func _test_every_place_uses_the_rule() -> void:
	var odd := CreatureDefinition.new()
	odd.id = &"odd"
	odd.hp_growth = 5
	odd.attack_growth = 25
	odd.defense_growth = 3
	odd.speed_growth = 17
	var level := 8
	var one := CreatureInstance.new(odd, level)
	var other := CreatureInstance.new(odd, level)
	_expect(one.max_hp() == odd.base_max_hp + 4 and one.current_hp == one.max_hp(), "health: %d" % one.max_hp())
	_expect(one.attack() == odd.attack + 20 and one.defense() == odd.defense + 2 and one.speed() == odd.speed + 14, "attack, defense, speed")
	_expect(BattleRules.technique_damage(5, one, other) == 5 + one.attack() - other.defense(), "a blow")
	_expect(int(BattleFighter.new(one).speed()) == one.speed(), "the order in battle")
	_expect(Readiness._speed(one) == one.speed(), "readiness for a battle")
	_expect(NumbersPage.numbers_at(odd, level) == [one.max_hp(), one.attack(), one.defense(), one.speed()], "the workbench")
	var old_rule := RegEx.create_from_string("level \\* 2|definition\\.(attack|defense|speed) \\+|\\.(attack|defense|speed) \\+ [a-z_.]*level")
	for path in USERS:
		var found := old_rule.search(FileAccess.get_file_as_string(path))
		_expect(found == null, "%s grows by its own rule: %s" % [path, found.get_string() if found != null else ""])


func _test_nothing_is_saved() -> void:
	var mossling := CreatureInstance.new(ContentCatalog.creature(&"mossling"), 6)
	var saved := SaveData._encode_creature(mossling)
	_expect(not saved.keys().any(func(key: String) -> bool: return key.contains("growth") or key in ["attack", "defense", "speed", "max_hp"]), "a save keeps no statistic: %s" % [saved.keys()])
	# Health saved under the old rule can be more than the new rule gives at that level.
	saved["hp"] = 999
	var into: Array[CreatureInstance] = []
	_expect(SaveData.new()._decode_creature(JSON.parse_string(JSON.stringify(saved)), into) == SaveData.Problem.NONE, "an old one loads")
	_expect(into.size() == 1 and into[0].current_hp == mossling.max_hp(), "with no more health than the new most: %s" % [into])


## A save of version 2 was made when every level gave two HP: who had that much had all of it.
func _test_old_health() -> void:
	var galewit := ContentCatalog.creature(&"galewit")
	var mirewarden := ContentCatalog.creature(&"mirewarden")
	var old := {"party": [
		{"species": "galewit", "level": 9, "hp": galewit.base_max_hp + 18},
		{"species": "mirewarden", "level": 12, "hp": mirewarden.base_max_hp + 24},
		{"species": "mirewarden", "level": 12, "hp": 7},
	], "sanctuary": [{"species": "galewit", "level": 9, "hp": 3}, "not a creature"]}
	var now := SaveMigrations.upgrade(old, 2, 3)
	var health: Array = now.party.map(func(creature: Dictionary) -> int: return creature.hp)
	_expect(health == [galewit.max_hp_at(9), mirewarden.max_hp_at(12), 7], "all of it stays all of it, whether that is less or more now: %s" % [health])
	_expect(now.sanctuary[0].hp == 3 and now.version == 3, "and less stays as it was")
	_expect(SaveMigrations.upgrade({"party": "broken"}, 2, 3).party == "broken", "a damaged one does not stop it")


func _test_words() -> void:
	_expect(FieldJournal.growth_words(CreatureDefinition.new()) == "It grows evenly.", "an even one")
	var words := {}
	for species in ContentCatalog.creatures():
		var said := FieldJournal.growth_words(species)
		_expect(said.begins_with("It grows ") and said.contains(" rather than ") and not said.contains("1") and not said.contains("2"), "%s: %s" % [species.id, said])
		words[said] = true
	_expect(FieldJournal.growth_words(ContentCatalog.creature(&"galewit")) == "It grows quick rather than hardy.", "Galewit")
	_expect(FieldJournal.growth_words(ContentCatalog.creature(&"antlermoth")) == "It grows hardy rather than quick.", "Antlermoth")
	_expect(words.size() >= 5, "not all say the same: %s" % [words.keys()])
	_expect(FieldJournal.growth_line(ContentCatalog.creature(&"galewit")) == "Grows quick, not hardy", "and short, beside a heading")
	for species in ContentCatalog.creatures():
		_expect(FieldJournal.growth_line(species).length() <= 34, "%s: short: %s" % [species.id, FieldJournal.growth_line(species)])


func _test_workbench() -> void:
	var wrong := ContentCatalog.creature(&"mossling").duplicate() as CreatureDefinition
	wrong.speed_growth += 3
	_expect(Checks.numbers(wrong).any(func(problem: String) -> bool: return problem.contains("growth comes to 53")), "the workbench refuses a wrong sum: %s" % [Checks.numbers(wrong)])
	wrong.speed_growth = 0
	wrong.hp_growth += 3
	_expect(Checks.numbers(wrong).any(func(problem: String) -> bool: return problem.contains("speed_growth has to be more than 0")), "and a statistic that does not grow")
	_expect(Checks.numbers(ContentCatalog.creature(&"mossling")).is_empty(), "but not a right one")
	var young := ContentCatalog.creature(&"lambcap").duplicate() as CreatureDefinition
	var form := ContentCatalog.creature(&"ringram").duplicate() as CreatureDefinition
	form.speed_growth = young.speed_growth + 1
	form.hp_growth = young.hp_growth - 1
	_expect(not Checks.keeps_shape(young, form), "nor a form that grows unlike its line")

	var folder := DirAccess.create_temp("nokomon_growth_test")
	var path := folder.get_current_dir().path_join("mossling.tres")
	var text := FileAccess.get_file_as_string("res://src/data/creatures/mossling.tres")
	FileAccess.open(path, FileAccess.WRITE).store_string(text)
	_expect(Maker.write_growth(path, [20, 10, 10, 11]) == ERR_INVALID_PARAMETER, "a wrong sum is not written")
	_expect(FileAccess.get_file_as_string(path) == text, "and the file is as it was")
	_expect(Maker.write_growth(path, [24, 9, 11, 6]) == OK, "a right one is written")
	var written := FileAccess.get_file_as_string(path)
	_expect(written.contains("hp_growth = 24\nattack_growth = 9\ndefense_growth = 11\nspeed_growth = 6\n"), "in place of the old")
	var growth_line := RegEx.create_from_string("(?m)^[a-z]+_growth = \\d+\n")
	_expect(written.count("hp_growth") == 1 and growth_line.sub(written, "", true) == growth_line.sub(text, "", true), "once, and the rest is as it was")
	var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as CreatureDefinition
	_expect(loaded != null and loaded.growth() == [24, 9, 11, 6] and loaded.id == &"mossling", "and Godot reads it")


func _apart(one: CreatureDefinition, other: CreatureDefinition, level: int) -> Array[int]:
	return [
		one.max_hp_at(level) - other.max_hp_at(level), one.attack_at(level) - other.attack_at(level),
		one.defense_at(level) - other.defense_at(level), one.speed_at(level) - other.speed_at(level),
	]


## Points gained from the base by `level`, at ten levels at a time so that nothing is lost to
## rounding.
func _gained(species: CreatureDefinition, level: int) -> int:
	var at := level - level % 10
	return species.max_hp_at(at) - species.base_max_hp + species.attack_at(at) - species.attack + (
		species.defense_at(at) - species.defense + species.speed_at(at) - species.speed
	)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
