extends SceneTree
## Plays the rival's and the guardian's battle a few hundred times with the real
## engine and prints how often the player wins. The parties are drawn from a
## seed: Ampust, whom every player has, and other species a player can have met,
## each at level 6 to 8, in any order.

const BATTLES := 200
const MOST_TURNS := 200
const LEVELS := [6, 8]
const STARTER := &"ampust"
const OTHERS: Array[StringName] = [&"brackenewt", &"cindervole", &"gloamoth", &"mossling", &"srmimilghel"]

## How the player chooses.
enum Player {
	## Sends in whoever suits, heals and guards when low, and holds back when
	## the guardian waits for a blow.
	SENSIBLE,
	## The same, but strikes the guardian while it waits.
	HEEDLESS,
	## Presses anything.
	RANDOM,
}

var failures := 0


func _init() -> void:
	print("| Party, level 6 to 8 | Player | Rival won | Turns | Guardian won | Turns |")
	print("| --- | --- | --- | --- | --- | --- |")
	var wins := {}
	for row: Array in [
		[1, Player.SENSIBLE], [2, Player.SENSIBLE], [3, Player.SENSIBLE], [4, Player.SENSIBLE],
		[3, Player.HEEDLESS], [3, Player.RANDOM],
	]:
		var cells := []
		for id: StringName in [&"corin_vale", &"hollow_guardian"]:
			var share := _play_many(ContentCatalog.encounter(id), row[0], row[1], cells)
			wins[[id, row[0], row[1]]] = share
		print("| %d | %s | %s |" % [row[0], Player.find_key(row[1]).to_lower(), " | ".join(cells)])
	for id: StringName in [&"corin_vale", &"hollow_guardian"]:
		var three: float = wins[[id, 3, Player.SENSIBLE]]
		_expect(three >= 0.75 and three <= 0.95, "%s: three win most of the time, but not always" % id)
		_expect(wins[[id, 4, Player.SENSIBLE]] >= three, "%s: four win at least as often" % id)
		_expect(wins[[id, 2, Player.SENSIBLE]] < three, "%s: two win less often" % id)
		_expect(wins[[id, 1, Player.SENSIBLE]] <= 0.1, "%s: one creature alone usually loses" % id)
		_expect(wins[[id, 3, Player.RANDOM]] <= three - 0.25, "%s: choices matter" % id)
	_expect(
		wins[[&"hollow_guardian", 3, Player.HEEDLESS]] <= wins[[&"hollow_guardian", 3, Player.SENSIBLE]] - 0.05,
		"heeding the guardian's sign helps"
	)
	print("encounter balance: %d failure(s)" % failures)
	quit(1 if failures else 0)


## The share of battles won. Adds that and the usual length to `cells`.
func _play_many(encounter: EncounterDefinition, size: int, player: Player, cells: Array) -> float:
	var won := 0
	var turns := 0
	for battle_seed in BATTLES:
		var random := RandomNumberGenerator.new()
		random.seed = battle_seed
		var party := _party(random, size)
		var battle := BattleState.create(party, encounter.create_party(), encounter.kind)
		var turn := 0
		while battle.result().is_empty() and turn < MOST_TURNS:
			if battle.needs_replacement():
				battle.replace_fainted(_best_partner(battle, party))
				continue
			battle.submit(_choose(battle, party, player, random))
			turn += 1
		_expect(not battle.result().is_empty(), "%s, battle %d ends" % [encounter.id, battle_seed])
		won += int(battle.result() == &"won")
		turns += turn
	cells.append("%d %%" % roundi(100.0 * won / BATTLES))
	cells.append("%d" % roundi(float(turns) / BATTLES))
	return float(won) / BATTLES


func _party(random: RandomNumberGenerator, size: int) -> Array[CreatureInstance]:
	var species := OTHERS.duplicate()
	while species.size() > size - 1:
		species.remove_at(random.randi_range(0, species.size() - 1))
	species.insert(random.randi_range(0, species.size()), STARTER)
	var party: Array[CreatureInstance] = []
	for id: StringName in species:
		party.append(CreatureInstance.new(ContentCatalog.creature(id), random.randi_range(LEVELS[0], LEVELS[1])))
	return party


func _choose(
	battle: BattleState, party: Array[CreatureInstance], player: Player, random: RandomNumberGenerator
) -> BattleAction:
	var actions := battle.available_actions(BattleState.PLAYER)
	if player == Player.RANDOM:
		return actions[random.randi_range(0, actions.size() - 1)]
	var me := battle.active(BattleState.PLAYER)
	var foe := battle.active(BattleState.OPPONENT)
	var partner := _best_partner(battle, party)
	for action in actions:
		if action.kind == BattleAction.Kind.SWITCH and action.party_index == partner:
			var is_better := _advantage(party[partner], foe) >= 2.0 * _advantage(me, foe)
			if is_better and me.current_hp * 3 > me.max_hp():
				return action
	return BattleAction.use_move(_best_move(battle, actions, player))


## Strikes with whatever takes the most HP, and uses the Instinct when that helps,
## but not twice in a row.
func _best_move(battle: BattleState, actions: Array[BattleAction], player: Player) -> StringName:
	var me := battle._fighter(BattleState.PLAYER)
	var foe := battle._fighter(BattleState.OPPONENT)
	var best: StringName
	var best_worth := -1.0
	var instinct: StringName
	for action in actions:
		if action.kind != BattleAction.Kind.MOVE:
			continue
		var move := ContentCatalog.move(action.move_id)
		if move.is_instinct:
			instinct = move.id
			continue
		var worth := float(_damage(move, me, foe))
		if worth < foe.creature.current_hp:
			for effect in move.effects:
				worth += OpponentChoice.EFFECT_WORTH if OpponentChoice._hinders(effect, foe) else 0.0
		if worth > best_worth:
			best = move.id
			best_worth = worth
	if instinct.is_empty() or best_worth >= foe.creature.current_hp:
		return best
	var waits := foe.creature.definition.id == &"antlermoth" and battle.enemy_intent() == OpponentChoice.GUARD
	if waits:
		return instinct if player == Player.SENSIBLE else best
	if me.last_move != instinct and _instinct_helps(ContentCatalog.move(instinct), me, foe):
		return instinct
	return best


## Heals from half HP down, ends a status that takes HP, hinders whoever can be
## hindered, and raises its own stages once while it is healthy.
func _instinct_helps(move: MoveDefinition, me: BattleFighter, foe: BattleFighter) -> bool:
	var is_low := me.is_hp_at_most(OpponentChoice.LOW_HP)
	var status := me.status_definition()
	for effect in move.effects:
		match effect.kind:
			MoveEffect.Kind.HEAL:
				if is_low and me.heal_turns == 0:
					return true
			MoveEffect.Kind.CLEANSE:
				if status != null and status.hp_loss > 0:
					return true
			MoveEffect.Kind.STATUS:
				if OpponentChoice._hinders(effect, foe):
					return true
			MoveEffect.Kind.STAGE:
				if effect.on_self and not is_low and me.stage(effect.stat) == 0:
					return true
	return false


func _damage(move: MoveDefinition, user: BattleFighter, target: BattleFighter) -> int:
	return BattleRules.technique_damage(
		move.power, user.creature, target.creature,
		BattleRules.effectiveness_against(move.affinity, target.creature.definition),
		user.attack_factor(), target.defense_factor()
	)


## The one on the bench that suits best, or -1.
func _best_partner(battle: BattleState, party: Array[CreatureInstance]) -> int:
	var best := -1
	for index in party.size():
		if party[index].is_fainted() or party[index] == battle.active(BattleState.PLAYER):
			continue
		var foe := battle.active(BattleState.OPPONENT)
		if best < 0 or _advantage(party[index], foe) > _advantage(party[best], foe):
			best = index
	return best


## The best technique against `foe`, compared with its best against this one, by
## affinity alone.
func _advantage(creature: CreatureInstance, foe: CreatureInstance) -> float:
	return _best_effect(creature, foe) / _best_effect(foe, creature)


func _best_effect(attacker: CreatureInstance, target: CreatureInstance) -> float:
	var best := 0.0
	for affinity in attacker.definition.affinities():
		best = maxf(best, BattleRules.effectiveness_against(affinity, target.definition))
	return best


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
