extends SceneTree
## Nothing in the data is out of a player's reach, and every description says what
## the engine does. Both are worked out from the data, so new content is checked too.

const Checks := preload("res://workbench/creature_checks.gd")
const Keepsakes := preload("res://src/world/features/keepsakes.gd")
const Milliner := preload("res://src/world/features/milliner.gd")
const Rival := preload("res://src/world/features/rival.gd")
const Guardian := preload("res://src/world/features/guardian.gd")
const Pond := preload("res://src/world/features/pond.gd")
const Fen := preload("res://src/world/features/fen.gd")

var failures := 0
## Species that can travel with the player.
var friends := Checks.friends()
## Species that can only be battled.
var opponents := Checks.opponents()


func _init() -> void:
	_test_creatures()
	_test_encounters()
	_test_moves_and_traits()
	_test_items()
	_test_move_descriptions()
	_test_status_descriptions()
	_test_trait_descriptions()
	print("reach: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_creatures() -> void:
	for creature in ContentCatalog.creatures():
		for problem in Checks.meeting(creature):
			_expect(false, "%s: %s" % [creature.id, problem])
	_expect(friends.size() == ContentCatalog.creatures().size() - 1, "everybody but the guardian can be a friend: %s" % [friends])
	for condition in ContentCatalog.recruitment_conditions():
		_expect(friends.any(func(id: StringName) -> bool: return condition in [ContentCatalog.creature(id).recruitment, ContentCatalog.creature(id).observation]), "%s is used" % condition.id)
	for adaptation in ContentCatalog.adaptations():
		_expect(ContentCatalog.spawns().any(func(spawn: SpawnDefinition) -> bool: return ContentCatalog.creature(spawn.creature).adaptation_id == adaptation.id) or adaptation.id in [&"swim", &"reveal", &"listen"], "%s can be learned" % adaptation.id)
	# These teachers are no wild ones, and always there: the old Mirewarden of the ice pond,
	# and the guardian once it is calm.
	_expect(ContentCatalog.creature(Pond.SPECIES).adaptation_id == &"swim", "and swimming at the pond")
	# And this one counts at the old graves, whether the player has one or not.
	_expect(ContentCatalog.creature(Fen.SPECIES).adaptation_id == &"reveal", "and showing who was here at the graves")
	_expect(ContentCatalog.creature(Guardian.SPECIES).adaptation_id == &"listen", "and listening from the guardian")


## As the design page says.
func _test_encounters() -> void:
	for encounter in ContentCatalog.encounters():
		for creature in encounter.creatures + encounter.against_full_party:
			var carried := CreatureInstance.new(ContentCatalog.creature(creature.species), creature.level)
			_expect(creature.moves.is_empty() or carried.equip(creature.moves), "%s knows what it carries" % creature.given_name)
		_expect(encounter.id in [Rival.ENCOUNTER, Guardian.ENCOUNTER] or encounter.id in Rival.ENCOUNTERS_AGAIN.values(), "somebody starts %s" % encounter.id)
	var described := func(id: StringName) -> Array:
		return ContentCatalog.encounter(id).creatures.map(func(creature: EncounterCreature) -> Array: return [creature.species, creature.level])
	_expect(described.call(Rival.ENCOUNTER) == [[&"gloamoth", 6], [&"cindervole", 3], [&"srmimilghel", 7]], "the rival's three")
	for goes: String in Rival.ENCOUNTERS_AGAIN:
		var newcomer: StringName = {PathDecision.THROUGH: &"ringram", PathDecision.AROUND: &"levinback", PathDecision.LANE: &"galewit"}[goes]
		_expect(described.call(Rival.ENCOUNTERS_AGAIN[goes]) == [[newcomer, 9 if goes == PathDecision.LANE else 8], [&"gloamoth", 8], [&"srmimilghel", 8]], "his three after '%s'" % goes)
	_expect(described.call(Guardian.ENCOUNTER) == [[&"antlermoth", 13]], "the guardian")


## A friend learns a move sooner or later; an opponent has it at its level.
func _test_moves_and_traits() -> void:
	var moves := {}
	var traits := {}
	for id in friends:
		traits[ContentCatalog.creature(id).trait_id] = true
		for move_id in ContentCatalog.creature(id).learnset:
			moves[move_id] = true
	for encounter in ContentCatalog.encounters():
		for creature in encounter.create_party():
			traits[creature.definition.trait_id] = true
			for move_id in creature.equipped_moves:
				moves[move_id] = true
	var statuses := {}
	for move in ContentCatalog.moves():
		_expect(moves.has(move.id), "%s can be seen" % move.id)
		for effect in move.effects:
			statuses[effect.status] = true
	for value in ContentCatalog.creature_traits():
		_expect(traits.has(value.id), "%s can be seen" % value.id)
	for status in ContentCatalog.statuses():
		_expect(statuses.has(status.id), "%s can be given" % status.id)


func _test_items() -> void:
	var found := Keepsakes.KEEPSAKES.map(func(keepsake: Dictionary) -> StringName: return keepsake.item)
	found.append_array(Milliner.FINDS.keys())
	# The milliner makes each piece from something that is found once.
	for piece in Millinery.PIECES:
		_expect(found.has(Millinery.PIECES[piece].material), "%s can be made" % piece)
		_expect(InventoryScreen.STARTING_QUANTITIES.has(Millinery.PIECES[piece].get("also", &"copper_scrap")), "%s: the rest is there from the start" % piece)
		found.append(piece)
	for item in ContentCatalog.items():
		_expect(InventoryScreen.STARTING_QUANTITIES.has(item.id) != found.has(item.id), "%s is there from the start or found once" % item.id)
	# What lies somewhere was where its text says; a present names who gives it.
	var words := {&"straw_boater": "on the fence", &"brass_bell_collar": "between the roots"}
	for keepsake: Dictionary in Keepsakes.KEEPSAKES:
		var description := ContentCatalog.item(keepsake.item).description
		var word: String = keepsake.get("person", words.get(keepsake.item, "?"))
		_expect(description.contains(word), "%s and '%s': %s" % [keepsake.item, word, description])
		_expect(keepsake.has("person") or keepsake.lines[0].contains(word), "%s is found there" % keepsake.item)
	# So do a material and what is made of it.
	var origins := {&"bottle_glass": "end of the rails", &"marsh_marigold": "shore of the pool", &"empty_cocoon": "moth grove", &"shed_antler": "from the Hollow"}
	for piece in Millinery.PIECES:
		var material: StringName = Millinery.PIECES[piece].material
		for id: StringName in [piece, material]:
			_expect(ContentCatalog.item(id).description.contains(origins[material]), "%s is from the %s" % [id, origins[material]])


## Each effect is named, and nothing is promised that no effect does.
func _test_move_descriptions() -> void:
	for move in ContentCatalog.moves():
		var text := move.description.to_lower()
		var stats: Array[String] = []
		var statuses: Array[String] = []
		for effect in move.effects:
			match effect.kind:
				MoveEffect.Kind.STAGE:
					stats.append(effect.stat)
					var words := ["raise"] if effect.amount > 0.0 else ["lower", "drop", "slower"]
					_expect(words.any(text.contains), "%s: %s" % [move.id, words])
				MoveEffect.Kind.STATUS:
					statuses.append(effect.status)
				MoveEffect.Kind.HEAL:
					_expect(text.contains("three turns") == (effect.turns == 3) and effect.turns in [0, 3], "%s heals over time" % move.id)
					_expect(text.contains("half its health") == (effect.amount == 0.5), "%s heals so much" % move.id)
				MoveEffect.Kind.COUNTER:
					var factor: String = {1.5: "half as hard again", 2.0: "twice as hard", 3.0: "three times as hard"}[effect.amount]
					_expect(text.contains(factor), "%s: %s" % [move.id, factor])
				MoveEffect.Kind.HURRY:
					_expect(text.contains("next technique comes before anything else"), "%s hurries" % move.id)
				MoveEffect.Kind.WELCOME:
					_expect(text.contains("whoever comes in next recovers"), "%s helps the next one" % move.id)
				MoveEffect.Kind.PUNISH_SWITCH:
					_expect(effect.amount == 2.0 and text.contains("twice as hard if the opponent is switching"), "%s punishes" % move.id)
		for stat: String in ["attack", "defense", "speed"]:
			var is_named := text.contains(stat) or (stat == "speed" and text.contains("slower"))
			_expect(is_named == stats.has(stat), "%s and %s: %s" % [move.id, stat, text])
		for status in ContentCatalog.statuses():
			_expect(move.description.contains(status.display_name) == statuses.has(String(status.id)), "%s and %s: %s" % [move.id, status.id, text])
		_expect(text.contains("health") == move.has_effect(MoveEffect.Kind.HEAL), "%s and health: %s" % [move.id, text])
		_expect(text.contains("ends its status") == move.has_effect(MoveEffect.Kind.CLEANSE), "%s and its status: %s" % [move.id, text])
		_expect(text.contains("soften") == move.has_effect(MoveEffect.Kind.GUARD), "%s and guarding: %s" % [move.id, text])
		var is_fast := not move.is_instinct and move.priority > 0
		_expect(text.contains("strikes first") == is_fast and (is_fast or not text.contains("quick")), "%s and its priority: %s" % [move.id, text])


func _test_status_descriptions() -> void:
	for status in ContentCatalog.statuses():
		var text := status.description
		for case: Array in [
			["for three turns", status.turns == 3],
			["next turn", status.turns == 1],
			["misses", status.misses_turn],
			["Instinct", status.blocks_instinct],
			["cannot switch out or withdraw", status.blocks_switch],
			["Loses", status.hp_loss > 0],
			["a twelfth", status.hp_loss_of == 12],
			["more the longer", status.hp_loss_growth > 0],
			["attack is weaker", status.attack_factor < 1.0],
			["slow", status.speed_factor < 1.0],
			["Electric", status.weak_to == &"Electric"],
			["Puts out burns", status.ends.has(&"scorched")],
		]:
			_expect(text.contains(case[0]) == case[1], "%s: '%s'" % [status.id, case[0]])


func _test_trait_descriptions() -> void:
	for value in ContentCatalog.creature_traits():
		var text := value.description
		_expect((text.contains("when little health is left") or text.contains("When badly worn down")) == (value.hp_at_most < 1.0), "%s: when it works" % value.id)
		match value.hook:
			TraitDefinition.Hook.DAMAGE_DEALT:
				_expect(value.amount > 1.0 and text.contains("Its %s techniques" % value.affinity), "%s: stronger" % value.id)
			TraitDefinition.Hook.DAMAGE_TAKEN:
				_expect(value.amount < 1.0 and text.contains("takes less damage"), "%s: less damage" % value.id)
			TraitDefinition.Hook.STATUS_IMMUNITY:
				_expect(text.contains("never " + ContentCatalog.status(value.status).display_name), "%s: immune" % value.id)
			TraitDefinition.Hook.ENTER:
				if value.on_self:
					_expect(value.amount > 0.0 and text.contains("raises its %s when it enters" % value.stat), "%s: on entering" % value.id)
					continue
				_expect(value.amount < 0.0 and text.contains("lower the %s of the creature it faces when it enters" % value.stat), "%s: on entering" % value.id)
			TraitDefinition.Hook.TURN_END:
				_expect(text.contains("recovers a little health at the end of each turn"), "%s: each turn" % value.id)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
