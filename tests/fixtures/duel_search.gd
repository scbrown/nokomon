extends RefCounted
## Finds the best result one creature can get against another, over every line of play
## of any length. Nothing is tried at random and nothing is left out: the opponent's
## choice depends only on what is on the field, so a duel has a limited number of
## positions, and each is looked at once. So the answer does not hang on a seed, and
## "nothing else does as well" is proved, not guessed.
##
## A result is 1 for a win without a scratch, 0 for a draw of strength, -1 for a loss
## without an answer: the part of its HP that the winner has left. A line that never ends
## has no result.

## What a fighter remembers between two turns. _key() has to know all of it, or it takes two
## different positions for one; see knows_every_field().
const KNOWN_FIELDS: Array[String] = [
	"status_turns_left", "status_hp_turns", "seen_blocking", "stages", "last_move", "instincts_used",
	"heal_amount", "heal_turns", "heal_cause", "charge", "is_hurrying", "is_new",
]
## The ID of a move that does nothing. It is only for this search and no content.
const WAIT := &"wait"
const NO_LIMIT := 1 << 40
const ME := BattleState.PLAYER
const FOE := BattleState.OPPONENT


## A position between two turns.
class Position:
	extends RefCounted
	var battle: BattleState
	## Everything that the rest of the duel depends on, but for my HP.
	var key: Array
	var my_hp := 0
	## The result, once the duel is over.
	var is_over := false
	var score := 0.0
	## Move -> the Position after it, filled when it is first asked for.
	var next: Dictionary[StringName, Position] = {}


## Every move that may be used, more than a creature could equip.
var moves: Array[StringName] = []
## How many turns were played to find the answers.
var turns_played := 0
## What was asked, and its answer.
var _answers: Dictionary[Array, Dictionary] = {}
var _start: Position
## [key, my HP] -> Position, shared by all searches of this duel.
var _positions: Dictionary[Array, Position] = {}
var _max_hp := 1
## My trait works only when I am hurt, so more HP is not always better.
var _hp_matters := false
var _heals_by_trait := false


## Each side starts with this part of its HP, and I perhaps with a status from the battle before.
func _init(
	species: CreatureDefinition, foe: CreatureDefinition, level: int, known_moves: Array[StringName],
	my_part := 1.0, foe_part := 1.0, my_status := &""
) -> void:
	moves = known_moves
	var me := CreatureInstance.new(species, level)
	if ContentCatalog.move(WAIT) == null:
		var wait := MoveDefinition.new()
		wait.id = WAIT
		ContentCatalog._folder("moves")[WAIT] = wait
	me.known_moves = moves
	me.equipped_moves = moves + ([WAIT] as Array[StringName])
	_max_hp = me.max_hp()
	var its_trait := ContentCatalog.creature_trait(species.trait_id)
	if its_trait != null:
		_hp_matters = its_trait.hp_at_most < 1.0
		_heals_by_trait = its_trait.hook == TraitDefinition.Hook.TURN_END
	me.current_hp = roundi(_max_hp * my_part)
	me.status = my_status
	var other := CreatureInstance.new(foe, level)
	other.current_hp = roundi(other.max_hp() * foe_part)
	_start = _position(BattleState.create([me], [other], BattleState.Kind.RIVAL))


## Positions lead back to each other, which would keep them for ever.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for position: Position in _positions.values():
			position.next.clear()


## Nobody comes in or goes back in a duel, so what BattleState keeps for that does not matter.
## False when a fighter has learned to remember something that this search does not know of.
static func knows_every_field(fighter: BattleFighter) -> bool:
	return fighter.to_dict().keys() == KNOWN_FIELDS


## The best result, and the shortest line to it: the first in the order of the moves, if
## there are several. `is_proved` is false when the search took more than `most_turns`, and
## then it is only the best so far. The score is -INF when no line ends within `longest` turns.
func best(most_turns := NO_LIMIT, longest := NO_LIMIT) -> Dictionary:
	return _ask(moves, 1.0, most_turns, longest)


## Whether a result as good as this one of best(), and as soon, can be had without the move.
## Then the score is as high, otherwise it is the best that comes as soon. Waiting is
## allowed instead: a move that does nothing is not worth a turn, even where striking is wrong.
func best_without(move: StringName, than: Dictionary, most_turns := NO_LIMIT) -> Dictionary:
	return _ask(_others(move), than.score, most_turns, than.line.size())


func _others(move: StringName) -> Array[StringName]:
	return moves.filter(func(other: StringName) -> bool: return other != move) + ([WAIT] as Array[StringName])


## Like _search(), but no question is searched twice.
func _ask(allowed: Array[StringName], enough: float, most_turns: int, longest: int) -> Dictionary:
	var question := [allowed, enough, longest]
	if not _answers.has(question) or (not _answers[question].is_proved and _answers[question].most_turns < most_turns):
		_answers[question] = _search(allowed, enough, most_turns, longest)
		_answers[question].most_turns = most_turns
	return _answers[question]


## The best result with these moves. It stops at one that is good enough.
func _search(allowed: Array[StringName], enough: float, most_turns: int, longest: int) -> Dictionary:
	var last_turn := turns_played + most_turns
	var can_heal := _heals_by_trait or allowed.any(func(move: StringName) -> bool:
		return ContentCatalog.move(move).effects.any(func(effect: MoveEffect) -> bool:
			return effect.on_self and effect.kind == MoveEffect.Kind.HEAL
		)
	)
	var best_score := -INF
	var best_end: Position
	# Position -> how it was reached: [Position, move].
	var reached: Dictionary[Position, Array] = {_start: []}
	# The most HP with which a position was reached that is otherwise the same. With less
	# there is nothing to gain: neither the opponent nor any rule but such a trait looks at it.
	var most_hp: Dictionary[Array, int] = {_start.key: _start.my_hp}
	var layer: Array[Position] = [_start]
	var length := 0
	while not layer.is_empty() and length < longest:
		length += 1
		var later: Array[Position] = []
		for position in layer:
			if turns_played > last_turn:
				return {"score": best_score, "line": _line(reached, best_end), "is_proved": false}
			if most_hp[position.key] > position.my_hp:
				continue
			# Who cannot heal wins with no more than it has now.
			if not can_heal and float(position.my_hp) / _max_hp <= best_score:
				continue
			for move in allowed:
				var after := _after(position, move)
				if after == null or reached.has(after):
					continue
				if after.is_over:
					if after.score > best_score:
						best_score = after.score
						best_end = after
						reached[after] = [position, move]
						if best_score >= enough:
							return {"score": best_score, "line": _line(reached, best_end), "is_proved": true}
				elif most_hp.get(after.key, 0) < after.my_hp:
					most_hp[after.key] = after.my_hp
					reached[after] = [position, move]
					later.append(after)
		layer = later
	return {"score": best_score, "line": _line(reached, best_end), "is_proved": true}


func _line(reached: Dictionary[Position, Array], end: Position) -> Array[StringName]:
	var line: Array[StringName] = []
	while end != null and not reached[end].is_empty():
		line.push_front(reached[end][1])
		end = reached[end][0]
	return line


## Null if the move cannot be used now.
func _after(position: Position, move: StringName) -> Position:
	if not position.next.has(move):
		var battle := _copy(position.battle)
		var is_played := not battle.submit(BattleAction.use_move(move)).is_empty()
		turns_played += 1
		position.next[move] = _position(battle) if is_played else null
	return position.next[move]


func _position(battle: BattleState) -> Position:
	var me := battle.active(ME)
	var foe := battle.active(FOE)
	var position := Position.new()
	position.my_hp = me.current_hp
	if not battle.result().is_empty():
		position.is_over = true
		position.score = float(me.current_hp) / me.max_hp() - float(foe.current_hp) / foe.max_hp()
		return position
	position.key = _key(battle)
	var known: Array = [position.key, position.my_hp]
	if not _positions.has(known):
		position.battle = battle
		_positions[known] = position
	return _positions[known]


func _key(battle: BattleState) -> Array:
	var me := battle._fighter(ME)
	var foe := battle._fighter(FOE)
	var key := [
		me.creature.current_hp if _hp_matters else 0, foe.creature.current_hp,
		# The opponent never repeats an Instinct, and uses only so many.
		foe.last_move, mini(foe.instincts_used, OpponentChoice.MOST_INSTINCTS), me.seen_blocking.size(),
	]
	for fighter: BattleFighter in [me, foe]:
		var status := fighter.status_definition()
		# A loss that has stopped growing is the same however long it has lasted.
		var growth := 0
		if status != null and status.hp_loss_growth > 0:
			growth = mini(fighter.status_hp_turns, status.hp_loss_most)
		key.append_array([
			fighter.creature.status, fighter.status_turns_left, growth,
			fighter.stage("attack"), fighter.stage("defense"), fighter.stage("speed"),
			fighter.heal_turns, fighter.heal_amount if fighter.heal_turns > 0 else 0.0, fighter.charge,
			fighter.is_hurrying,
		])
	return key


## Like BattleState.from_dict(), without the way through a save.
static func _copy(battle: BattleState) -> BattleState:
	var copy := BattleState.new()
	copy._kind = battle._kind
	for side in [ME, FOE]:
		var fighter := battle._fighter(side)
		var creature := CreatureInstance.new(fighter.creature.definition, fighter.creature.level)
		creature.known_moves = fighter.creature.known_moves
		creature.equipped_moves = fighter.creature.equipped_moves
		creature.current_hp = fighter.creature.current_hp
		creature.status = fighter.creature.status
		copy._parties[side].append(BattleFighter.from_dict(fighter.to_dict(), creature))
	return copy
