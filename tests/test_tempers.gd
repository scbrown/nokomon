extends SceneTree
## The tempers: from the same position they choose differently, in whole battles one can tell
## them apart, what the Field Journal says about each is true for every species that has it,
## and the intent that is shown stays what happens. Prints the numbers for the design page.

const BattlePlayer := preload("res://tests/fixtures/battle_player.gd")
const CAREFUL := &"careful"
const FIERCE := &"fierce"
const PLAYFUL := &"playful"
const STUBBORN := &"stubborn"
const HP: Array[float] = [1.0, 0.8, 0.6, 0.4, 0.2]
## Of the positions, how many two tempers must at least answer differently.
const DIFFERENT := 0.15
## Against whom the positions are: one that much hurts, one that little hurts, one in between.
const FOES: Array[StringName] = [&"mossling", &"cindervole", &"brackenewt", &"srmimilghel", &"gloamoth", &"ampust"]
const OPPONENT := BattleState.OPPONENT

var failures := 0
var _tempers: Array[StringName] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for temper in ContentCatalog.tempers():
		_tempers.append(temper.id)
	_test_everybody_has_one()
	_test_one_position()
	_test_same_positions()
	_test_whole_battles()
	_test_words()
	_test_intent()
	_test_stance()
	print("tempers: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_everybody_has_one() -> void:
	_expect(_tempers == ([CAREFUL, FIERCE, PLAYFUL, STUBBORN] as Array[StringName]), "four tempers: %s" % [_tempers])
	for id in _tempers:
		var species := ContentCatalog.creatures().filter(func(one: CreatureDefinition) -> bool: return one.temper == id)
		print("%s: %s" % [id, ", ".join(species.map(func(one: CreatureDefinition) -> String: return one.species_name))])
		_expect(species.size() >= 3, "%s: at least three species" % id)
	for creature in ContentCatalog.creatures():
		_expect(ContentCatalog.temper(creature.temper) != null, "%s has a temper" % creature.id)


## A snail with four fifths of its HP that has just used Shell Roll, against a Brackenewt.
## Whatever its temper, it could do something else.
func _test_one_position() -> void:
	var chosen := {}
	for temper in _tempers:
		var me := _fighter(&"hodmadross", temper, 9, 0.8)
		me.last_move = &"shell_roll"
		chosen[temper] = _choose(me, BattleFighter.new(CreatureInstance.new(ContentCatalog.creature(&"brackenewt"), 9)))
	print("one position: %s" % chosen)
	var different := {}
	for move: StringName in chosen.values():
		different[move] = true
	_expect(different.size() == _tempers.size(), "four tempers, four moves: %s" % chosen)


## Every species in many positions, once with each temper and otherwise the same.
func _test_same_positions() -> void:
	var positions := 0
	var differ := {}
	var kinds := {}
	for temper in _tempers:
		kinds[temper] = {}
	for species in ContentCatalog.creatures():
		for level: int in [5, 12]:
			for foe_id in FOES:
				for hp in HP:
					for last: int in [-1, 0, 1, 2, 3]:
						positions += 1
						var chosen := {}
						for temper in _tempers:
							var me := _fighter(species.id, temper, level, hp)
							me.last_move = me.creature.equipped_moves[last] if last >= 0 else &""
							chosen[temper] = _choose(me, BattleFighter.new(CreatureInstance.new(ContentCatalog.creature(foe_id), level)))
							var kind := OpponentChoice.kind_of(ContentCatalog.move(chosen[temper]))
							kinds[temper][kind] = kinds[temper].get(kind, 0) + 1
						for pair in _pairs():
							differ[pair] = differ.get(pair, 0) + int(chosen[pair[0]] != chosen[pair[1]])
	print("\n%d positions, each with every temper" % positions)
	for pair: Array in differ:
		var share := float(differ[pair]) / positions
		print("%s and %s choose differently in %d %%" % [pair[0], pair[1], roundi(100.0 * share)])
		_expect(share >= DIFFERENT, "%s are really different: %.2f" % [pair, share])
	_print_kinds(kinds, positions)
	_expect(kinds[CAREFUL].get(&"guard", 0) > kinds[STUBBORN].get(&"guard", 0), "the careful guard more than the stubborn")
	_expect(kinds[FIERCE][&"strike"] > kinds[CAREFUL][&"strike"], "the fierce strike more than the careful")


## Every species against a sensible player, once with each temper: what somebody who only
## looks on can count.
func _test_whole_battles() -> void:
	var kinds := {}
	var turns := {}
	var repeats := {}
	var strikes := {}
	for temper in _tempers:
		kinds[temper] = {}
		var used: Array = []
		for species in ContentCatalog.creatures():
			for foe_id in FOES:
				used.append(_watch(species.id, temper, foe_id))
		for moves: Array in used:
			for index in moves.size():
				var kind := OpponentChoice.kind_of(ContentCatalog.move(moves[index]))
				kinds[temper][kind] = kinds[temper].get(kind, 0) + 1
				turns[temper] = turns.get(temper, 0) + 1
				if index > 0 and kind == OpponentChoice.STRIKE and not ContentCatalog.move(moves[index - 1]).is_instinct:
					strikes[temper] = strikes.get(temper, 0) + 1
					repeats[temper] = repeats.get(temper, 0) + int(moves[index] == moves[index - 1])
	print("\nWhole battles against a sensible player")
	var again := {}
	for temper in _tempers:
		again[temper] = float(repeats[temper]) / strikes[temper]
		print("%s: %d turns, the same blow twice in %d %%, %s" % [temper, turns[temper], roundi(100.0 * again[temper]), _shares(kinds[temper], turns[temper])])
	_expect(again[STUBBORN] >= 0.85, "the stubborn keep to a blow: %.2f" % again[STUBBORN])
	_expect(again[PLAYFUL] <= 0.45, "the playful like a change: %.2f" % again[PLAYFUL])
	_expect(kinds[FIERCE].get(&"guard", 0) < kinds[STUBBORN].get(&"guard", 0), "the fierce hardly guard")
	_expect(kinds[STUBBORN].get(&"guard", 0) < kinds[CAREFUL].get(&"guard", 0), "the careful often do")


## The moves of the opponent in one battle against somebody of the same level.
func _watch(id: StringName, temper: StringName, foe_id: StringName) -> Array[StringName]:
	var player := BattlePlayer.new(BattlePlayer.Style.SENSIBLE, RandomNumberGenerator.new())
	var party: Array[CreatureInstance] = [CreatureInstance.new(ContentCatalog.creature(foe_id), 8)]
	var battle := BattleState.create(party, [_fighter(id, temper, 8, 1.0).creature], BattleState.Kind.RIVAL)
	var result: Array[StringName] = []
	while battle.result().is_empty() and result.size() < BattlePlayer.MOST_TURNS:
		for event in battle.submit(player._choose(battle, party, false)):
			if event.side == OPPONENT and event.kind == &"move":
				result.append(event.data.move)
	return result


## What the journal says about a temper is true for each species that has it.
func _test_words() -> void:
	for species in ContentCatalog.creatures():
		for level: int in [5, 12]:
			for foe_id in FOES:
				for hp in HP:
					var me := _fighter(species.id, species.temper, level, hp)
					var move := ContentCatalog.move(_choose(me, BattleFighter.new(CreatureInstance.new(ContentCatalog.creature(foe_id), level))))
					var what := "%s, level %d, with %.1f of its HP: %s" % [species.id, level, hp, move.id]
					var has_guard := me.creature.equipped_moves.any(func(id: StringName) -> bool: return _guards(ContentCatalog.move(id)))
					match species.temper:
						CAREFUL:
							_expect(hp > 0.5 or move.is_instinct or _hinders_somebody(move) or not _is_even_match(me, foe_id), "hinders once it is hurt: " + what)
							_expect(hp > 0.75 or not has_guard or move.is_instinct, "guards early: " + what)
						FIERCE:
							_expect(not _guards(move), "never guards: " + what)
							_expect(hp > 0.5 or not move.is_instinct, "only strikes once it is hurt: " + what)
						PLAYFUL:
							_expect(hp > 0.5 or not move.is_instinct, "the game is over: " + what)
						STUBBORN:
							_expect(hp <= 0.5 or not (_guards(move) or OpponentChoice.kind_of(move) == OpponentChoice.RECOVER), "does not stop early: " + what)


static func _hinders_somebody(move: MoveDefinition) -> bool:
	return move.effects.any(func(effect: MoveEffect) -> bool: return not effect.on_self)


## Whether none of its techniques works better or worse than usual against this one. Nobody
## leaves out a blow that does double harm.
static func _is_even_match(me: BattleFighter, foe_id: StringName) -> bool:
	return me.creature.equipped_moves.all(func(id: StringName) -> bool:
		var move := ContentCatalog.move(id)
		return move.is_instinct or BattleRules.effectiveness_against(move.affinity, ContentCatalog.creature(foe_id)) == 1.0
	)


static func _guards(move: MoveDefinition) -> bool:
	return OpponentChoice.kind_of(move) == OpponentChoice.GUARD and (
		move.has_effect(MoveEffect.Kind.GUARD) or move.has_effect(MoveEffect.Kind.COUNTER)
	)


## The same position gives the same move, also out of a save, and it is of the kind that was shown.
func _test_intent() -> void:
	for species in ContentCatalog.creatures():
		for kind: BattleState.Kind in [BattleState.Kind.WILD, BattleState.Kind.RIVAL]:
			var friend := CreatureInstance.new(ContentCatalog.creature(&"mirewarden"), 9)
			var battle := BattleState.create([friend], [CreatureInstance.new(species, 9)], kind)
			while battle.result().is_empty():
				var move := battle._opponent_action().move_id
				var shown := battle.enemy_intent()
				var again := BattleState.from_dict(JSON.parse_string(JSON.stringify(battle.to_dict())))
				_expect(again._opponent_action().move_id == move and battle._opponent_action().move_id == move, "%s: always %s" % [species.id, move])
				for event in battle.submit(battle.available_actions(BattleState.PLAYER)[0]):
					if event.side == OPPONENT and event.kind == &"move":
						_expect(event.data.move == move and event.data.kind == shown, "%s does what it showed: %s" % [species.id, move])


## A creature without a drawn stance, as a new one is at first, breathes as fast as its temper.
func _test_stance() -> void:
	var moved := {}
	var drawn := {}
	for temper in _tempers:
		moved[temper] = _movements(&"gloamoth", temper, false)
		for id: StringName in [&"levinback", &"gloamoth"]:
			drawn.get_or_add(id, {})[_movements(id, temper)] = true
	for id: StringName in drawn:
		_expect(drawn[id].size() == 1, "a drawn stance keeps its own time: %s %s" % [id, drawn[id].keys()])
	print("\nMovements in ten seconds of waiting: %s" % moved)
	_expect(moved[FIERCE] > moved[PLAYFUL] and moved[PLAYFUL] > moved[CAREFUL] and moved[CAREFUL] > moved[STUBBORN], "each at its own pace: %s" % moved)
	_expect(moved[FIERCE] <= 40, "and nobody flickers: %d" % moved[FIERCE])


## How often its picture changes while it waits for ten seconds.
func _movements(id: StringName, temper: StringName, has_stance := true) -> int:
	var actor := BattleActor.new(OPPONENT, Vector2.ZERO)
	root.add_child(actor)
	var creature := _fighter(id, temper, 5, 1.0).creature
	if not has_stance:
		creature.definition.battle_motion = null
	actor.stand(creature)
	var frame := actor.portrait._frame
	var result := 0
	for step in 600:
		actor.portrait._process(1.0 / 60.0)
		result += int(actor.portrait._frame != frame)
		frame = actor.portrait._frame
	actor.free()
	return result


# --- Helpers ---


## One of this species as if all of them had this temper.
func _fighter(id: StringName, temper: StringName, level: int, hp: float) -> BattleFighter:
	var definition: CreatureDefinition = ContentCatalog.creature(id).duplicate()
	definition.temper = temper
	var creature := CreatureInstance.new(definition, level)
	creature.current_hp = maxi(1, floori(creature.max_hp() * hp))
	return BattleFighter.new(creature)


func _choose(me: BattleFighter, foe: BattleFighter) -> StringName:
	return OpponentChoice.choose(me, foe, me.creature.equipped_moves)


func _pairs() -> Array:
	var result := []
	for first in _tempers.size():
		for second in range(first + 1, _tempers.size()):
			result.append([_tempers[first], _tempers[second]])
	return result


func _print_kinds(kinds: Dictionary, whole: int) -> void:
	for temper: StringName in kinds:
		print("%s: %s" % [temper, _shares(kinds[temper], whole)])


func _shares(counts: Dictionary, whole: int) -> String:
	var parts: PackedStringArray = []
	for kind: StringName in [&"strike", &"guard", &"hinder", &"recover"]:
		parts.append("%s %d %%" % [kind, roundi(100.0 * counts.get(kind, 0) / whole)])
	return ", ".join(parts)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
