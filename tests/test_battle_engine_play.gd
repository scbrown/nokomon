extends SceneTree
## Whole battles between mixed parties with seeded choices. Each is played twice,
## and from some turn on a third time by a copy that went through JSON.

const BATTLES := 200
const MOST_TURNS := 200

var failures := 0
var _results := {}
var _longest := 0
var _copies := 0


func _init() -> void:
	for battle_seed in BATTLES:
		var first := _play(battle_seed, true)
		_expect(first == _play(battle_seed, false), "battle %d: the same input gives the same events" % battle_seed)
	for result: StringName in [&"won", &"lost", &"withdrawn", &"befriended"]:
		_expect(_results.get(result, 0) > 0, "some battle is %s" % result)
	_expect(_copies > BATTLES / 2, "most battles were continued from a copy")
	_expect(BattleState.from_dict(_with_unknown_species()) == null, "a battle with an unknown species is refused")
	print("battle play: %s, longest %d turns, %d copies, %d failure(s)" % [_results, _longest, _copies, failures])
	quit(1 if failures else 0)


## Play to the end and return everything that happened, as text.
func _play(battle_seed: int, check: bool) -> String:
	var random := RandomNumberGenerator.new()
	random.seed = battle_seed
	var kind: BattleState.Kind = battle_seed % 3 as BattleState.Kind
	var parties: Array[Array] = [_party(random), _party(random)]
	var battle := BattleState.create(parties[0], parties[1], kind)
	var copy_at := random.randi_range(0, 8)
	var copy: BattleState = null
	var story := str(battle.opening_events())
	var turns := 0
	var steps := 0
	while battle.result().is_empty() and turns < MOST_TURNS:
		if steps == copy_at and check:
			copy = BattleState.from_dict(JSON.parse_string(JSON.stringify(battle.to_dict())))
			_expect(copy.enemy_intent() == battle.enemy_intent(), "battle %d: the copy intends the same" % battle_seed)
			_copies += 1
		steps += 1
		var intent := battle.enemy_intent()
		var events: Array[BattleEvent]
		var copied_events: Array[BattleEvent]
		if battle.needs_replacement():
			var able := range(parties[0].size()).filter(func(index: int) -> bool: return not parties[0][index].is_fainted())
			var index: int = able[random.randi_range(0, able.size() - 1)]
			events = battle.replace_fainted(index)
			if copy != null:
				copied_events = copy.replace_fainted(index)
		else:
			var action := _choice(battle, random)
			events = battle.submit(action)
			if copy != null:
				copied_events = copy.submit(action)
			turns += 1
		story += str(events)
		if check:
			_check(battle_seed, battle, parties, events, intent)
		if copy != null:
			_expect(str(copied_events) == str(events), "battle %d: the copy goes on in the same way" % battle_seed)
			# JSON.stringify() sorts the keys, which the copy may hold in another order.
			_expect(
				JSON.stringify(copy.to_dict()) == JSON.stringify(battle.to_dict()),
				"battle %d: and stays the same" % battle_seed
			)
	if check:
		_expect(not battle.result().is_empty(), "battle %d ends within %d turns" % [battle_seed, MOST_TURNS])
		_results[battle.result()] = _results.get(battle.result(), 0) + 1
		_longest = maxi(_longest, turns)
	return story


func _check(battle_seed: int, battle: BattleState, parties: Array[Array], events: Array[BattleEvent], intent: StringName) -> void:
	_expect(not events.is_empty(), "battle %d: every turn has events" % battle_seed)
	for party in parties:
		for creature: CreatureInstance in party:
			_expect(
				creature.current_hp >= 0 and creature.current_hp <= creature.max_hp(),
				"battle %d: %s has %d HP" % [battle_seed, creature.nickname, creature.current_hp]
			)
	for event in events:
		if event.kind == &"move" and event.side == 1:
			_expect(event.data.kind == intent, "battle %d: %s was announced as %s" % [battle_seed, event, intent])
	var is_open := battle.result().is_empty() and not battle.needs_replacement()
	_expect(battle.available_actions(0).is_empty() != is_open, "battle %d: there is a choice exactly when one is needed" % battle_seed)


## Moves twice as often as the rest; leaving only now and then, to see full battles.
func _choice(battle: BattleState, random: RandomNumberGenerator) -> BattleAction:
	var actions := battle.available_actions(0)
	var moves := actions.filter(func(action: BattleAction) -> bool: return action.kind == BattleAction.Kind.MOVE)
	if random.randi_range(0, 2) > 0:
		return moves[random.randi_range(0, moves.size() - 1)]
	var action := actions[random.randi_range(0, actions.size() - 1)]
	if action.kind == BattleAction.Kind.WITHDRAW and random.randi_range(0, 3) > 0:
		return moves[0]
	return action


## One to six creatures of any species, some of them hurt or with a status.
func _party(random: RandomNumberGenerator) -> Array[CreatureInstance]:
	var species := ContentCatalog.creatures()
	var party: Array[CreatureInstance] = []
	for place in random.randi_range(1, 6):
		var definition := species[random.randi_range(0, species.size() - 1)]
		var creature := CreatureInstance.new(definition, random.randi_range(1, 14))
		if random.randi_range(0, 3) == 0:
			creature.current_hp = random.randi_range(1 if place == 0 else 0, creature.max_hp())
			creature.status = [&"scorched", &"poisoned"][random.randi_range(0, 1)]
		party.append(creature)
	return party


func _with_unknown_species() -> Dictionary:
	var mossling := ContentCatalog.creature(&"mossling")
	var battle := BattleState.create(
		[CreatureInstance.new(mossling, 3)], [CreatureInstance.new(mossling, 3)], BattleState.Kind.WILD
	)
	var data := battle.to_dict()
	data["creatures"]["party"][0]["species"] = "no_such_creature"
	return data


func _expect(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error("FAIL: " + message)
