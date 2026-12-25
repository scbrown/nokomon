extends SceneTree
## Proves that every move is the best one somewhere, and that none is always the best.
##
## For each move it goes through duels in a fixed order: from the level at which the creature
## learns the move, with the moves that it knows by then, from the starts that matter for it,
## against everybody in the catalog. In each, DuelSearch looks at every line of play. The move
## is worth its place if in one duel no line without it gets a result as good and as soon, not
## even one that waits a turn. In that duel no other move is enough alone; so if every move
## has one, none is always the best.
## Nothing here is random, so there is no seed for the answer to hang on.
##
## Other creatures are in test_move_balance_farm.gd and its like, so that they run at the same time.

const DuelSearch := preload("res://tests/fixtures/duel_search.gd")
## At which a wild creature is met or joins.
const LOWEST_LEVEL := 5
## So many levels are tried for each move, from the one at which it is learned.
const LEVELS := 3
## My HP, the opponent's HP, and my status, as another battle or another creature left them.
const STARTS: Array[Array] = [[1.0, 1.0, &""], [1.0, 0.5, &""], [0.5, 1.0, &""], [0.5, 0.5, &""]]
## The opponent is nearly beaten, so even duels between two that heal are soon searched.
const SHORT_STARTS: Array[Array] = [[1.0, 0.25, &""]]
## Tried first for a move that ends a status, and for one that heals.
const ILL_STARTS: Array[Array] = [[0.5, 0.5, &"scorched"], [0.5, 0.5, &"poisoned"]]
const HURT_STARTS: Array[Array] = [[0.5, 0.25, &""]]
## A duel that takes more turns to search is put off, then left out: only a finished search
## proves anything.
const FEW_TURNS: Array[int] = [100, 200]
const MORE_TURNS: Array[int] = [400, 800, 1600]
const MOST_TURNS: Array[int] = [400, 800, 1600, 3200, 6400]

var failures := 0
## [level, start, foe] -> its DuelSearch, for one species.
var _duels: Dictionary[Array, DuelSearch] = {}


func _init() -> void:
	_test_every_field_is_known()
	print("| Creature | Move | Power | Best against | At level | HP at the start | Result | Without it |")
	print("| --- | --- | --- | --- | --- | --- | --- | --- |")
	for id in _measured():
		_measure(ContentCatalog.creature(id))
	print("move balance: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Whose moves are looked at.
func _measured() -> Array[StringName]:
	return [
		&"ampust", &"brackenewt", &"cindervole", &"gloamoth", &"mossling", &"srmimilghel",
		&"kilnvole", &"mirewarden", &"mossbarrow",
	]


func _measure(species: CreatureDefinition) -> void:
	_duels.clear()
	for id: StringName in species.learnset:
		var move := ContentCatalog.move(id)
		var proof := _proof(species, id)
		print("| %s | %s | %s | %s |" % [
			species.species_name, move.display_name, "Instinct" if move.is_instinct else str(move.power),
			proof if not proof.is_empty() else "nobody | - | - | - | -",
		])
		_expect(not proof.is_empty(), "%s is the best move of %s in some duel" % [id, species.id])


## The first duel in which nothing does as well as this move, as cells of the table, or empty.
func _proof(species: CreatureDefinition, id: StringName, levels := LEVELS) -> String:
	var move := ContentCatalog.move(id)
	var first := maxi(species.learnset[id], _lowest_level(species))
	for level in range(first, first + levels):
		for stage: Array in [
			[_own_starts(move), FEW_TURNS + MORE_TURNS], [STARTS, FEW_TURNS],
			[SHORT_STARTS, FEW_TURNS + MOST_TURNS], [STARTS, MORE_TURNS],
		]:
			var proof := _proof_at(species, move, level, stage[0], stage[1])
			if not proof.is_empty():
				return proof
	return ""


func _proof_at(species: CreatureDefinition, move: MoveDefinition, level: int, starts: Array[Array], budgets: Array[int]) -> String:
	var foes := _foes(species.moves_by(level), move)
	for most_turns in budgets:
		for start in starts:
			for foe in foes:
				var proof := _proof_against(_duel(species, foe, level, start), move.id, most_turns)
				if not proof.is_empty():
					return "%s | %d | %d %%, %d %%%s | %s" % [
						foe.species_name, level, start[0] * 100, start[1] * 100,
						"" if start[2].is_empty() else ", " + ContentCatalog.status(start[2]).display_name, proof,
					]
	return ""


## The best result, and the best without this move if that is worse, or empty.
func _proof_against(duel: DuelSearch, move: StringName, most_turns: int) -> String:
	var best := duel.best(most_turns)
	if not best.is_proved or not best.line.has(move):
		return ""
	var without := duel.best_without(move, best, most_turns)
	if not without.is_proved or without.score >= best.score:
		return ""
	return "%.2f in %d | %s" % [
		best.score, best.line.size(), "%.2f" % without.score if without.score > -INF else "not so soon",
	]


## The starts that are made for this move.
func _own_starts(move: MoveDefinition) -> Array[Array]:
	var starts: Array[Array] = []
	if move.has_effect(MoveEffect.Kind.CLEANSE):
		starts.append_array(ILL_STARTS)
	if move.has_effect(MoveEffect.Kind.HEAL):
		starts.append_array(HURT_STARTS)
	return starts


func _duel(species: CreatureDefinition, foe: CreatureDefinition, level: int, start: Array) -> DuelSearch:
	var key := [level, start, foe.id]
	if not _duels.has(key):
		_duels[key] = DuelSearch.new(species, foe, level, species.moves_by(level), start[0], start[1], start[2])
	return _duels[key]


## One that has evolved is never of a lower level than that.
func _lowest_level(species: CreatureDefinition) -> int:
	for other in ContentCatalog.creatures():
		if other.evolves_to == species.id:
			return maxi(LOWEST_LEVEL, other.evolution_level)
	return LOWEST_LEVEL


## Everybody. First come those against whom this move is likely to matter, so that a proof is
## found early: for a technique those whom it suits better than the others, for an Instinct
## those with whom the duel is short. The order changes no answer.
func _foes(known: Array[StringName], move: MoveDefinition) -> Array[CreatureDefinition]:
	var ranks: Dictionary[CreatureDefinition, float] = {}
	for foe in ContentCatalog.creatures():
		var hardest := 1.0
		for id in known:
			var other := ContentCatalog.move(id)
			if other != move:
				hardest = maxf(hardest, other.power * BattleRules.effectiveness_against(other.affinity, foe))
		if move.is_instinct:
			ranks[foe] = hardest / foe.base_max_hp
		else:
			ranks[foe] = move.power * BattleRules.effectiveness_against(move.affinity, foe) / hardest
	var foes: Array[CreatureDefinition] = ranks.keys()
	foes.sort_custom(func(one: CreatureDefinition, other: CreatureDefinition) -> bool:
		return ranks[one] > ranks[other] if ranks[one] != ranks[other] else String(one.id) < String(other.id)
	)
	return foes


func _test_every_field_is_known() -> void:
	var fighter := BattleFighter.new(CreatureInstance.new(ContentCatalog.creature(&"ampust"), LOWEST_LEVEL))
	_expect(DuelSearch.knows_every_field(fighter), "DuelSearch knows all that a BattleFighter remembers")


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
