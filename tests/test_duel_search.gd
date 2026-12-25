extends SceneTree
## DuelSearch leaves out positions that it has seen, or that cannot get better. This plays
## short duels in every possible way with nothing left out, and compares.

const DuelSearch := preload("res://tests/fixtures/duel_search.gd")
## Species, foe, level, my HP, the foe's HP, my status, turns: a creature that heals, one
## whose trait works when it is hurt, statuses that grow, a guard and a counter, a loss.
const DUELS: Array[Array] = [
	[&"mossling", &"brackenewt", 7, 1.0, 0.5, &"", 4],
	[&"mossling", &"cindervole", 7, 0.5, 0.5, &"scorched", 4],
	[&"cindervole", &"mossling", 6, 0.5, 1.0, &"", 4],
	[&"ampust", &"hodmadross", 10, 1.0, 0.25, &"poisoned", 3],
	[&"ampust", &"brackenewt", 9, 1.0, 1.0, &"", 4],
	[&"gloamoth", &"drovewyrm", 5, 1.0, 0.5, &"", 4],
	[&"srmimilghel", &"sparchin", 5, 0.5, 0.5, &"", 4],
]

var failures := 0


func _init() -> void:
	for duel in DUELS:
		_compare(duel)
	print("duel search: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _compare(duel: Array) -> void:
	var species := ContentCatalog.creature(duel[0])
	var moves := species.moves_by(duel[2])
	var label := "%s against %s" % [duel[0], duel[1]]
	var search := DuelSearch.new(species, ContentCatalog.creature(duel[1]), duel[2], moves, duel[3], duel[4], duel[5])
	var best := search.best(DuelSearch.NO_LIMIT, duel[6])
	_expect(best.is_proved, label + ": the search ends")
	# All moves, then without each one but with waiting, as test_move_balance.gd asks.
	var all := {}
	_play_all(duel, moves + ([DuelSearch.WAIT] as Array[StringName]), [] as Array[StringName], all)
	_expect(is_equal_approx(best.score, _most(all, DuelSearch.WAIT)), "%s: %.3f, really %.3f" % [label, best.score, _most(all, DuelSearch.WAIT)])
	_expect(all.has(best.line) or best.line.is_empty(), label + ": the line that it names is a duel")
	_expect(all.get(best.line, -INF) == best.score, label + ": and has that result")
	for move in moves:
		var without: float = search.best_without(move, {"score": 1.0, "line": range(duel[6])}).score
		_expect(without == _most(all, move), "%s without %s: %.3f, really %.3f" % [label, move, without, _most(all, move)])
	print("%s: %d ways to the end, best %.2f with %s" % [label, all.size(), best.score, ", ".join(best.line)])


## Every line that ends, with its result. Each is played from the start.
func _play_all(duel: Array, moves: Array[StringName], line: Array[StringName], all: Dictionary) -> void:
	var battle := _start(duel, moves)
	for move in line:
		if battle.submit(BattleAction.use_move(move)).is_empty():
			return
	if not battle.result().is_empty():
		var me := battle.active(BattleState.PLAYER)
		var foe := battle.active(BattleState.OPPONENT)
		all[line] = float(me.current_hp) / me.max_hp() - float(foe.current_hp) / foe.max_hp()
	elif line.size() < duel[6]:
		for move in moves:
			_play_all(duel, moves, line + ([move] as Array[StringName]), all)


func _start(duel: Array, moves: Array[StringName]) -> BattleState:
	var me := CreatureInstance.new(ContentCatalog.creature(duel[0]), duel[2])
	me.equipped_moves = moves
	me.current_hp = roundi(me.max_hp() * duel[3])
	me.status = duel[5]
	var foe := CreatureInstance.new(ContentCatalog.creature(duel[1]), duel[2])
	foe.current_hp = roundi(foe.max_hp() * duel[4])
	return BattleState.create([me], [foe], BattleState.Kind.RIVAL)


## The best result of the lines without this move.
func _most(all: Dictionary, barred: StringName) -> float:
	var most := -INF
	for line: Array[StringName] in all:
		if not line.has(barred):
			most = maxf(most, all[line])
	return most


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
