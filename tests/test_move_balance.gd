extends SceneTree
## Looks for moves that are always best or never worth a turn. Each creature may
## use everything it can learn and battles each of the first forms of its
## list alone. A search
## finds the best line of play it can, with all its moves and then without each
## one. A move is worth something if the result is worse without it. The creatures of
## the farmland are in test_move_balance_farm.gd, so that both run at the same time.

const LEVEL := 9
const SPECIES: Array[StringName] = [&"ampust", &"brackenewt", &"cindervole", &"gloamoth", &"mossling", &"srmimilghel"]
const EVOLVED: Array[StringName] = [&"kilnvole", &"mirewarden", &"mossbarrow"]
const TRIES := 45
## No move may take more of the turns than this.
const MOST_SHARE := 0.65
const LONGEST := 14

var failures := 0
var _random := RandomNumberGenerator.new()


func _init() -> void:
	_random.seed = 1
	print("| Creature | Move | Power | Share of the turns | Used against | Lost without it |")
	print("| --- | --- | --- | --- | --- | --- |")
	for id in _measured():
		_measure(ContentCatalog.creature(id))
	print("move balance: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Whose moves are looked at.
func _measured() -> Array[StringName]:
	return SPECIES + EVOLVED


func _foes() -> Array[StringName]:
	return SPECIES


func _measure(species: CreatureDefinition) -> void:
	var moves := species.moves_by(20)
	var turns: Dictionary[StringName, int] = {}
	var foes: Dictionary[StringName, int] = {}
	var lost: Dictionary[StringName, float] = {}
	var all_turns := 0
	for foe in _foes():
		var best := _best_line(species, foe, moves, [])
		var line: Array[StringName] = best.line
		for move in line:
			turns[move] = turns.get(move, 0) + 1
			all_turns += 1
		for move in moves:
			if not line.has(move):
				continue
			foes[move] = foes.get(move, 0) + 1
			var others := moves.filter(func(other: StringName) -> bool: return other != move)
			var without := _best_line(species, foe, others, line)
			lost[move] = lost.get(move, 0.0) + maxf(0.0, best.score - without.score) / _foes().size()
	for id in moves:
		var move := ContentCatalog.move(id)
		var share := float(turns.get(id, 0)) / all_turns
		print("| %s | %s | %s | %d %% | %d of %d | %.2f |" % [
			species.species_name, move.display_name, "Instinct" if move.is_instinct else str(move.power),
			roundi(share * 100), foes.get(id, 0), _foes().size(), lost.get(id, 0.0)
		])
		_expect(foes.get(id, 0) > 0, "%s is worth a turn of %s against somebody" % [id, species.id])
		_expect(share <= MOST_SHARE, "%s is not all that %s does: %.2f" % [id, species.id, share])


## Tries some lines of play, then changes the best one step by step. `known` is a
## good line with a move that is no longer there.
func _best_line(species: CreatureDefinition, foe: StringName, moves: Array[StringName], known: Array) -> Dictionary:
	var best := {"score": -INF, "line": [] as Array[StringName]}
	for attempt in TRIES:
		var plan: Array[StringName] = []
		for turn in LONGEST:
			if attempt < moves.size():
				plan.append(moves[attempt])
			elif attempt == moves.size() and turn < known.size() and moves.has(known[turn]):
				plan.append(known[turn])
			elif attempt > moves.size() * 2 and turn < best.line.size() and _random.randf() > 0.25:
				plan.append(best.line[turn])
			else:
				plan.append(moves[_random.randi_range(0, moves.size() - 1)])
		var result := _play(species, foe, moves, plan)
		if result.score > best.score:
			best = result
	return best


## 1 for a win without a scratch, 0 for a draw of strength, -1 for a loss without
## an answer; and the moves that were used.
func _play(species: CreatureDefinition, foe: StringName, moves: Array[StringName], plan: Array[StringName]) -> Dictionary:
	var me := CreatureInstance.new(species, LEVEL)
	# More than it could equip, so that no choice of four hides a move.
	me.known_moves = moves
	me.equipped_moves = moves
	var other := CreatureInstance.new(ContentCatalog.creature(foe), LEVEL)
	var battle := BattleState.create([me], [other], BattleState.Kind.RIVAL)
	var line: Array[StringName] = []
	while battle.result().is_empty() and line.size() < LONGEST:
		var move := plan[line.size()]
		if battle.submit(BattleAction.use_move(move)).is_empty():
			move = battle.available_actions(BattleState.PLAYER)[0].move_id
			battle.submit(BattleAction.use_move(move))
		line.append(move)
	var score := float(me.current_hp) / me.max_hp() - float(other.current_hp) / other.max_hp()
	# Holding out for ever wins nothing.
	return {"score": score if not battle.result().is_empty() else -1.0, "line": line}


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
