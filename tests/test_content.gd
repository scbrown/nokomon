extends SceneTree
## Checks all authored content: IDs, references and the rules every move,
## creature and status must keep. Those of a creature are in workbench/creature_checks.gd,
## where the workbench reads them too.

const Checks := preload("res://workbench/creature_checks.gd")
const FIRST_SIX: Array[StringName] = [
	&"ampust", &"brackenewt", &"cindervole", &"gloamoth", &"mossling", &"srmimilghel"
]

var folders: Dictionary[String, Script] = {
	"adaptations": AdaptationDefinition,
	"affinities": AffinityDefinition,
	"creatures": CreatureDefinition,
	"decisions": DecisionDefinition,
	"encounters": EncounterDefinition,
	"items": InventoryItemDefinition,
	"moves": MoveDefinition,
	"recruitment": RecruitmentCondition,
	"spawns": SpawnDefinition,
	"spirits": SpiritDefinition,
	"statuses": StatusDefinition,
	"tempers": TemperDefinition,
	"traits": TraitDefinition,
}
var failures := 0


func _init() -> void:
	_test_files()
	_test_affinities()
	_test_moves()
	_test_statuses()
	_test_traits()
	_test_recruitment()
	_test_creatures()
	_test_evolutions()
	_test_encounters()
	_test_items()
	_test_spawns()
	print("content: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Every file is found, has the right class and an ID like its file name, which
## also makes IDs unique within a folder.
func _test_files() -> void:
	for folder in folders:
		var files := DirAccess.get_files_at("res://src/data/" + folder)
		_expect(not files.is_empty(), "%s has content" % folder)
		var found := ContentCatalog._folder(folder)
		_expect(found.size() == files.size(), "%s: %d files, %d found" % [folder, files.size(), found.size()])
		for file in files:
			var resource: Resource = load("res://src/data/%s/%s" % [folder, file])
			_expect(resource.get_script() == folders[folder], "%s/%s has the right class" % [folder, file])
			_expect(Checks.has_id_of_its_file(resource), "%s/%s has the ID of its file" % [folder, file])
			_expect(found.get(resource.id) == resource, "%s/%s is in the catalog" % [folder, file])
			if "display_name" in resource:
				_expect(not resource.display_name.is_empty(), "%s/%s has a name" % [folder, file])
			if "description" in resource:
				_expect(not resource.description.is_empty(), "%s/%s has a description" % [folder, file])
	_expect(ContentCatalog.REGIONS.has(ExplorationWorld.REGION_ID), "the world's region is in the catalog")
	_expect(ContentCatalog.move(&"no_such_move") == null, "an unknown ID gives null")


func _test_affinities() -> void:
	for affinity in ContentCatalog.affinities():
		for other in affinity.strong_against + affinity.resists:
			_expect(ContentCatalog.affinity(other) != null, "%s names the affinity %s" % [affinity.id, other])


func _test_moves() -> void:
	var kinds := {}
	var healing := 0
	for move in ContentCatalog.moves():
		_expect(ContentCatalog.affinity(move.affinity) != null, "%s has an affinity" % move.id)
		if move.is_instinct:
			_expect(move.power == 0, "the Instinct %s deals no damage" % move.id)
			_expect(not move.effects.is_empty(), "the Instinct %s does something" % move.id)
			_expect(not move.has_effect(MoveEffect.Kind.PUNISH_SWITCH), "the Instinct %s strikes nobody" % move.id)
		else:
			_expect(move.power > 0, "the technique %s deals damage" % move.id)
		healing += int(move.has_effect(MoveEffect.Kind.HEAL))
		for effect in move.effects:
			kinds[effect.kind] = true
			_test_effect(move, effect)
	_expect(kinds.size() == MoveEffect.Kind.size(), "every kind of effect is used")
	_expect(healing >= 2, "at least two moves heal")


func _test_effect(move: MoveDefinition, effect: MoveEffect) -> void:
	match effect.kind:
		MoveEffect.Kind.STAGE:
			_expect(effect.stat in ["attack", "defense", "speed"], "%s changes a statistic" % move.id)
			_expect(effect.amount in [-3.0, -2.0, -1.0, 1.0, 2.0, 3.0], "%s changes whole stages" % move.id)
		MoveEffect.Kind.STATUS:
			_expect(ContentCatalog.status(effect.status) != null, "%s gives a status" % move.id)
		MoveEffect.Kind.HEAL:
			_expect(effect.amount > 0.0 and effect.amount <= 1.0, "%s heals a part of HP" % move.id)
		MoveEffect.Kind.GUARD:
			_expect(effect.amount >= 0.0 and effect.amount < 1.0, "%s lowers damage" % move.id)
			_expect(move.priority > 0, "%s guards before the blow" % move.id)
		MoveEffect.Kind.COUNTER:
			_expect(effect.amount > 1.0, "%s strengthens the next technique" % move.id)
			_expect(move.priority > 0, "%s is ready before the blow" % move.id)
		MoveEffect.Kind.PUNISH_SWITCH:
			_expect(effect.amount > 1.0, "%s punishes a switch" % move.id)
		MoveEffect.Kind.HURRY:
			_expect(move.is_instinct, "%s makes the next technique ready, not itself" % move.id)
			_expect(move.priority < BattleRules.HURRY_PRIORITY, "%s is not faster than that" % move.id)
		MoveEffect.Kind.WELCOME:
			_expect(effect.amount > 0.0 and effect.amount <= 1.0, "%s heals a part of HP" % move.id)


func _test_statuses() -> void:
	_expect(ContentCatalog.statuses().size() == 6, "six statuses")
	for status in ContentCatalog.statuses():
		_expect(status.hp_loss <= status.hp_loss_most and status.hp_loss_of > 0, "%s has a limit" % status.id)
		_expect(status.weak_to.is_empty() or ContentCatalog.affinity(status.weak_to) != null, "%s names an affinity" % status.id)
		for other in status.ends:
			_expect(ContentCatalog.status(other) != null, "%s ends the status %s" % [status.id, other])
	# The table in docs/book/src/making/battle-rules.md.
	var scorched := ContentCatalog.status(&"scorched")
	_expect(scorched.attack_factor == 0.75 and scorched.lasts_after_battle, "Scorched")
	_expect(ContentCatalog.status(&"poisoned").lasts_after_battle, "Poisoned")
	var soaked := ContentCatalog.status(&"soaked")
	_expect(soaked.speed_factor == 0.5 and soaked.weak_to == &"Electric" and soaked.weak_factor == 1.5, "Soaked")
	_expect(soaked.ends == [&"scorched"] and not soaked.lasts_after_battle, "Soaked ends Scorched")
	var rooted := ContentCatalog.status(&"rooted")
	_expect(rooted.blocks_switch and rooted.turns == 3 and not rooted.lasts_after_battle, "Rooted")
	var dazed := ContentCatalog.status(&"dazed")
	_expect(dazed.blocks_instinct and dazed.turns == 3 and not dazed.lasts_after_battle, "Dazed")
	var drowsy := ContentCatalog.status(&"drowsy")
	_expect(drowsy.misses_turn and drowsy.turns == 1 and not drowsy.lasts_after_battle, "Drowsy")


func _test_traits() -> void:
	for value in ContentCatalog.creature_traits():
		_expect(value.affinity.is_empty() or ContentCatalog.affinity(value.affinity) != null, "%s names an affinity" % value.id)
		if value.hook == TraitDefinition.Hook.STATUS_IMMUNITY:
			_expect(ContentCatalog.status(value.status) != null, "%s names a status" % value.id)
		else:
			_expect(value.amount != 0.0 and value.hp_at_most > 0.0, "%s does something" % value.id)


func _test_recruitment() -> void:
	for condition in ContentCatalog.recruitment_conditions():
		_expect(not condition.hint.is_empty(), "%s has a hint" % condition.id)
		match condition.kind:
			RecruitmentCondition.Kind.CALM_THEN_TREAT:
				_expect(condition.calm_hp > 0.0 and condition.calm_hp < 1.0, "%s has a limit" % condition.id)
			RecruitmentCondition.Kind.OBSERVE:
				_expect(condition.seconds > 0.0, "%s takes time" % condition.id)
			RecruitmentCondition.Kind.HELP:
				_expect(not condition.fact.is_empty() and condition.fact_count > 0, "%s names a fact" % condition.id)


func _test_creatures() -> void:
	for creature in ContentCatalog.creatures():
		for problem in Checks.missing_files(creature.resource_path) + Checks.words(creature) + Checks.numbers(creature):
			_expect(false, "%s: %s" % [creature.id, problem])
	for id in FIRST_SIX:
		_expect(ContentCatalog.creature(id) != null, "%s is still there" % id)
	# The owner of the game made these two and said what they are.
	_expect(ContentCatalog.creature(&"ampust").affinities() == [&"Ghost", &"Bug"], "Ampust is Ghost and Bug")
	_expect(ContentCatalog.creature(&"srmimilghel").affinities() == [&"Earth"], "Srmimilghel is Earth")
	_expect(ContentCatalog.creature(&"gloamoth").adaptation_id == &"glow", "Gloamoth teaches the glow")
	_expect(ContentCatalog.adaptation(&"glow").fact() == &"adaptation_glow", "the fact of the glow")
	_expect(ContentCatalog.creature(&"cindervole").adaptation_id == &"burrow", "Cindervole teaches digging")
	_expect(ContentCatalog.adaptation(&"burrow").fact() == Familiar.BURROW_FACT, "the fact of digging")
	_expect(ContentCatalog.creature(&"mirewarden").adaptation_id == &"swim", "Mirewarden teaches swimming")
	_expect(ContentCatalog.adaptation(&"swim").fact() == Familiar.SWIM_FACT, "the fact of swimming")
	_expect(ContentCatalog.creature(&"mossbarrow").adaptation_id == &"move", "Mossbarrow teaches moving things")
	_expect(ContentCatalog.adaptation(&"move").fact() == Familiar.MOVE_FACT, "the fact of moving things")
	_expect(ContentCatalog.creature(&"ampust").adaptation_id == &"reveal", "Ampust teaches to show who was here")
	_expect(ContentCatalog.adaptation(&"reveal").fact() == Familiar.REVEAL_FACT, "the fact of showing")
	_expect(ContentCatalog.creature(&"galewit").adaptation_id == &"glide", "Galewit teaches gliding")
	_expect(ContentCatalog.adaptation(&"glide").fact() == Familiar.GLIDE_FACT, "the fact of gliding")
	_expect(ContentCatalog.creature(&"antlermoth").adaptation_id == &"listen", "Antlermoth teaches listening")
	_expect(ContentCatalog.adaptation(&"listen").fact() == Familiar.LISTEN_FACT, "the fact of listening")
	_expect(ContentCatalog.creature(&"brackenewt").recruitment.kind == RecruitmentCondition.Kind.HELP, "Brackenewt wants help")
	_expect(ContentCatalog.creature(&"brackenewt").recruitment.fact == &"pool_snags_cleared", "with its pool")


func _test_evolutions() -> void:
	var evolutions := {}
	for creature in ContentCatalog.creatures():
		for problem in Checks.growth(creature):
			_expect(false, "%s: %s" % [creature.id, problem])
		if not creature.evolves_to.is_empty():
			evolutions[creature.id] = [creature.evolves_to, creature.evolution_level]
	_expect(evolutions == {
		&"mossling": [&"mossbarrow", 7],
		&"cindervole": [&"kilnvole", 8],
		&"brackenewt": [&"mirewarden", 8],
		&"lambcap": [&"ringram", 7],
		&"sparchin": [&"levinback", 8],
	}, "the evolutions of the design page: %s" % evolutions)


func _test_encounters() -> void:
	for encounter in ContentCatalog.encounters():
		_expect(encounter.creatures.size() in range(1, 7), "%s has one to six creatures" % encounter.id)
		for creature in encounter.creatures:
			_expect(ContentCatalog.creature(creature.species) != null, "%s names the creature %s" % [encounter.id, creature.species])
			_expect(creature.level >= 1, "%s has a level" % creature.species)


func _test_items() -> void:
	var order := ContentCatalog.items().map(func(item: InventoryItemDefinition) -> StringName: return item.id)
	_expect(order == [
		&"field_journal", &"wayfinder_compass", &"signal_whistle", &"railway_pass", &"clinic_letter",
		&"moss_biscuit", &"honeyed_seed", &"copper_goggles", &"green_neckerchief", &"straw_boater",
		&"bowler_hat", &"brass_bell_collar", &"knitted_scarf",
		&"railway_spectacles", &"marigold_wreath", &"moth_silk_ribbon", &"antler_badge",
		&"copper_scrap", &"ghostcap_spores", &"bottle_glass", &"marsh_marigold", &"empty_cocoon", &"shed_antler",
	], "the satchel keeps its order: %s" % [order])


func _test_spawns() -> void:
	for spawn in ContentCatalog.spawns():
		_expect(ContentCatalog.creature(spawn.creature) != null, "%s is a creature" % spawn.id)
		_expect(not spawn.roams or spawn.home.has_area(), "%s has a home" % spawn.id)
		_expect(spawn.return_seconds > 0, "%s stays away for a while" % spawn.id)
		_expect(spawn.after.is_empty() or ContentCatalog.spawn(spawn.after) != null, "%s follows another spawn" % spawn.id)
		_expect(spawn.after != spawn.id, "%s does not wait for itself" % spawn.id)
		var span := spawn.highest_level - spawn.lowest_level
		_expect(spawn.lowest_level >= 1 and span >= 0 and span <= 2, "%s has a small range of levels" % spawn.id)
		# The farms are open from the start and lie the other way, so nobody hunts there.
		var at_farms := ExplorationWorld.is_at_farms(spawn.position)
		_expect(not at_farms or ContentCatalog.creature(spawn.creature).behavior != "aggressive", "%s hunts nobody at the farms" % spawn.id)
		# Whoever comes later is stronger, and so is whoever lives nearer to the Hollow.
		for other in ContentCatalog.spawns():
			var come_together := other.after.is_empty() == spawn.after.is_empty() and _comes_always(other) == _comes_always(spawn)
			come_together = come_together and at_farms == ExplorationWorld.is_at_farms(other.position) and not at_farms
			if come_together and other.position.x > spawn.position.x + 100:
				_expect(other.lowest_level >= spawn.lowest_level, "%s is not weaker than %s" % [other.id, spawn.id])
			if other.id == spawn.after:
				_expect(spawn.lowest_level > other.lowest_level, "%s is stronger than %s" % [spawn.id, other.id])
	_expect(ContentCatalog.spawn(&"mossling").highest_level < ContentCatalog.spawn(&"gloamoth").lowest_level, "the path is easier than the grove")
	_expect(ContentCatalog.spawns().any(func(spawn: SpawnDefinition) -> bool: return spawn.always_another), "there is always somebody to meet")


## Whoever needs the night or the rain is stronger than the others who live there.
func _comes_always(spawn: SpawnDefinition) -> bool:
	return spawn.comes == SpawnDefinition.Comes.ALWAYS


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
