extends SceneTree
## Plays the rival's and the guardian's battle a few hundred times with the real
## engine and prints how often the player wins. The parties are drawn from a
## seed: Ampust, whom every player has, and other species a player can have met,
## in any order, each at a level that players bring along by then (see
## test_route_balance.gd).

const BATTLES := 200
const LEVELS: Dictionary[StringName, Array] = {
	&"corin_vale": [5, 7], &"hollow_guardian": [7, 9],
	&"corin_through": [8, 10], &"corin_around": [8, 10], &"corin_lane": [8, 10],
}
const STARTER := &"ampust"
const OTHERS: Array[StringName] = [&"brackenewt", &"cindervole", &"gloamoth", &"mossling", &"srmimilghel", &"sparchin", &"lambcap", &"galewit", &"frazel"]

## What everybody has left who comes from other battles without a rest.
const WORN_HP := 0.4
## How the party comes to the battle.
enum Arrival { RESTED, WORN, TENDED }

const BattlePlayer := preload("res://tests/fixtures/battle_player.gd")
const Style := BattlePlayer.Style

var failures := 0
## In every party, if it is not empty.
var _always: StringName


func _init() -> void:
	print("| Party | Player | Rival won, level 5 to 7 | Turns | Guardian won, level 7 to 9 | Turns |")
	print("| --- | --- | --- | --- | --- | --- |")
	var wins := {}
	for row: Array in [
		[1, Style.SENSIBLE], [2, Style.SENSIBLE], [3, Style.SENSIBLE], [4, Style.SENSIBLE],
		[3, Style.HEEDLESS], [3, Style.RANDOM],
	]:
		var cells := []
		for id: StringName in [&"corin_vale", &"hollow_guardian"]:
			var share := _play_many(ContentCatalog.encounter(id), row[0], row[1], cells)
			wins[[id, row[0], row[1]]] = share
		print("| %d | %s | %s |" % [row[0], Style.find_key(row[1]).to_lower(), " | ".join(cells)])
	for id: StringName in [&"corin_vale", &"hollow_guardian"]:
		var three: float = wins[[id, 3, Style.SENSIBLE]]
		_expect(three >= 0.6 and three <= 0.8, "%s: three win about two times in three" % id)
		_expect(wins[[id, 4, Style.SENSIBLE]] >= three, "%s: four win at least as often" % id)
		_expect(wins[[id, 2, Style.SENSIBLE]] < three, "%s: two win less often" % id)
		_expect(wins[[id, 1, Style.SENSIBLE]] <= 0.1, "%s: one creature alone usually loses" % id)
		_expect(wins[[id, 3, Style.RANDOM]] <= three - 0.4, "%s: choices matter" % id)
	_expect(
		wins[[&"hollow_guardian", 3, Style.HEEDLESS]] <= wins[[&"hollow_guardian", 3, Style.SENSIBLE]] - 0.15,
		"heeding the guardian's sign helps"
	)
	_test_advantage()
	_test_tending()
	_test_after_the_old_path()
	for id: StringName in [&"drovewyrm", &"hodmadross", &"tarrier"]:
		_test_rare_friend(id)
	print("encounter balance: %d failure(s)" % failures)
	quit(1 if failures else 0)


## One against one at the same level: a player with the better affinity wins often, but not always.
func _test_advantage() -> void:
	var won := 0
	var duels := 0
	for level: int in [5, 8, 11]:
		for strong in ContentCatalog.creatures():
			for weak in ContentCatalog.creatures():
				# The guardian is far stronger than anybody of its level.
				if strong == weak or strong.id == &"antlermoth" or weak.id == &"antlermoth":
					continue
				var mine := CreatureInstance.new(strong, level)
				var theirs := CreatureInstance.new(weak, level)
				if BattlePlayer.advantage(mine, theirs) < 2.0 * BattlePlayer.advantage(theirs, mine):
					continue
				var player := BattlePlayer.new(Style.SENSIBLE, RandomNumberGenerator.new())
				won += int(player.play([mine], [theirs], BattleState.Kind.RIVAL) == &"won")
				duels += 1
	var share := float(won) / maxi(duels, 1)
	print("\nThe better affinity wins %d of %d duels at the same level." % [won, duels])
	_expect(duels >= 100, "there are advantages: %d" % duels)
	_expect(share >= 0.6 and share <= 0.9, "an advantage matters, but does not decide alone: %.2f" % share)


## Whom the answer about the old path has brought to Corin makes no answer the wrong one.
func _test_after_the_old_path() -> void:
	var shares: Array[float] = []
	for id: StringName in [&"corin_through", &"corin_around", &"corin_lane"]:
		var cells := []
		shares.append(_play_many(ContentCatalog.encounter(id), 3, Style.SENSIBLE, cells))
		print("%s, three at level 8 to 10: %s" % [id, " | ".join(cells)])
		_expect(shares[-1] >= 0.55 and shares[-1] <= 0.9, "%s: three win more often than not" % id)
	_expect(shares.max() - shares.min() <= 0.2, "no answer makes him much harder: %s" % [shares])


## Friends who tend each other on the way are worth having, but are no way around a rest.
func _test_tending() -> void:
	print("\n| Three creatures, sensible | Rival won | Turns | Guardian won | Turns |")
	print("| --- | --- | --- | --- | --- |")
	var wins := {}
	for arrival: Arrival in [Arrival.RESTED, Arrival.WORN, Arrival.TENDED]:
		var cells := []
		for id: StringName in [&"corin_vale", &"hollow_guardian"]:
			wins[[id, arrival]] = _play_many(ContentCatalog.encounter(id), 3, Style.SENSIBLE, cells, arrival)
		print("| %s | %s |" % [Arrival.find_key(arrival).to_lower(), " | ".join(cells)])
	for id: StringName in [&"corin_vale", &"hollow_guardian"]:
		_expect(wins[[id, Arrival.TENDED]] >= wins[[id, Arrival.WORN]], "%s: tending does not hurt" % id)
		_expect(wins[[id, Arrival.TENDED]] <= wins[[id, Arrival.RESTED]] - 0.1, "%s: a rest is still better than tending" % id)


## Whoever has found one of those that no hint names has a strong friend, but no way
## around the others.
func _test_rare_friend(friend: StringName) -> void:
	print("\n| Three creatures, one of them %s | Rival won | Turns | Guardian won | Turns |" % ContentCatalog.creature(friend).species_name)
	print("| --- | --- | --- | --- | --- |")
	var cells := []
	_always = friend
	for id: StringName in [&"corin_vale", &"hollow_guardian"]:
		var share := _play_many(ContentCatalog.encounter(id), 3, Style.SENSIBLE, cells)
		_expect(share >= 0.25 and share <= 0.8, "%s: no easier than with others: %.2f" % [id, share])
	_always = &""
	print("| sensible | %s |" % " | ".join(cells))


## The share of battles won. Adds that and the usual length to `cells`.
func _play_many(
	encounter: EncounterDefinition, size: int, style: Style, cells: Array, arrival := Arrival.RESTED
) -> float:
	var won := 0
	var turns := 0
	for battle_seed in BATTLES:
		var random := RandomNumberGenerator.new()
		random.seed = battle_seed
		var player := BattlePlayer.new(style, random)
		var party := _party(random, size, LEVELS[encounter.id])
		if arrival != Arrival.RESTED:
			for creature in party:
				creature.current_hp = ceili(creature.max_hp() * WORN_HP)
		if arrival == Arrival.TENDED:
			BattlePlayer.tend_each_other(party)
		var result := player.play(party, encounter.create_party(size), encounter.kind)
		_expect(not result.is_empty(), "%s, battle %d ends" % [encounter.id, battle_seed])
		won += int(result == &"won")
		turns += player.turns
	cells.append("%d %%" % roundi(100.0 * won / BATTLES))
	cells.append("%d" % roundi(float(turns) / BATTLES))
	return float(won) / BATTLES


func _party(random: RandomNumberGenerator, size: int, levels: Array) -> Array[CreatureInstance]:
	var species := OTHERS.duplicate()
	while species.size() > size - 1:
		species.remove_at(random.randi_range(0, species.size() - 1))
	if not _always.is_empty():
		species[0] = _always
	species.insert(random.randi_range(0, species.size()), STARTER)
	var party: Array[CreatureInstance] = []
	for id: StringName in species:
		party.append(CreatureInstance.new(ContentCatalog.creature(id), random.randi_range(levels[0], levels[1])))
	return party


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
