extends SceneTree
## Corin's full match after the three decisions: whom he brings, how many, at what level, when
## he asks, and that a fair party of the same level wins it about as often as it loses, with the
## real engine, see tests/fixtures/battle_player.gd.

const BattlePlayer := preload("res://tests/fixtures/battle_player.gd")
const DrawnParty := preload("res://tests/fixtures/drawn_party.gd")
const Style := BattlePlayer.Style

## For each of the eighteen ways the story can go.
const BATTLES := 20
## Of them, so many are played once more by somebody who presses anything.
const CARELESS := 6
const LEVELS: Array[int] = [10, 12, 14]
## A full match is long, but not for its own sake: so many turns at most, on the whole.
const MOST_TURNS := 90

var failures := 0


func _init() -> void:
	_test_when_he_asks()
	_test_lineup()
	_test_numbers_and_level()
	_test_old_saves()
	_test_balance()
	print("full match: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _decided(water: String, path: String, hollow: String) -> WorldState:
	var world_state := WorldState.new()
	if not water.is_empty():
		world_state.set_fact(WaterDecision.FACT, water)
	if not path.is_empty():
		world_state.set_fact(PathDecision.FACT, path)
	if not hollow.is_empty():
		world_state.set_fact(HollowDecision.FACT, hollow)
	return world_state


func _test_when_he_asks() -> void:
	_expect(not FullMatch.is_open(_decided(WaterDecision.TOWN, PathDecision.LANE, "")), "not before the Hollow is decided")
	_expect(not FullMatch.is_open(_decided(WaterDecision.TOWN, "", HollowDecision.SLEEP)), "not before the old path is decided")
	_expect(not FullMatch.is_open(_decided("", PathDecision.LANE, HollowDecision.SLEEP)), "not before the water is given")
	var world_state := _decided(WaterDecision.POOL, PathDecision.THROUGH, HollowDecision.LEFT)
	_expect(FullMatch.is_open(world_state), "open after all three")
	_expect(FullMatch.asks_today(world_state, 7), "he asks on the first day")
	FullMatch.note_asked(world_state, 7)
	_expect(not FullMatch.asks_today(world_state, 7), "once in a day")
	_expect(FullMatch.asks_today(world_state, 8), "and again on another day")
	world_state.set_fact(FullMatch.WON, true)
	_expect(not FullMatch.asks_today(world_state, 9), "never again once it is won")
	var damaged := world_state.encode()
	damaged[String(FullMatch.ASKED_DAY)] = "a damaged save"
	damaged[String(FullMatch.WON)] = false
	_expect(FullMatch.asks_today(WorldState.decode(damaged), 9), "a damaged day counts as never asked")


func _test_lineup() -> void:
	var seen := {}
	for water: String in [WaterDecision.TOWN, WaterDecision.POOL]:
		for path: String in PathDecision.ANSWERS:
			for hollow: String in HollowDecision.ANSWERS:
				var lineup := FullMatch.lineup(_decided(water, path, hollow))
				var names := lineup.map(func(creature: EncounterCreature) -> String: return creature.given_name)
				_expect(lineup.size() == FullMatch.MOST, "%s/%s/%s: six" % [water, path, hollow])
				var path_three := ContentCatalog.encounter(StringName("corin_" + path)).creatures
				var first_three := lineup.slice(0, 3).map(func(creature: EncounterCreature) -> StringName: return creature.species)
				for creature in path_three:
					_expect(first_three.has(creature.species), "%s: the old path's three begin it" % path)
				_expect(lineup[2].species == path_three[0].species, "%s: whom it brought comes third" % path)
				_expect(names.has("Plumb") and names.has("Clinker"), "%s: both of his old friends come back" % water)
				for creature in lineup:
					_expect(ContentCatalog.creature(creature.species) != null, "%s is a species" % creature.species)
				var grown: StringName = lineup[3].species
				_expect(grown == (&"kilnvole" if water == WaterDecision.TOWN else &"mirewarden"), "%s: who grew with the water" % water)
				seen[", ".join(names)] = true
				var line := FullMatch.valley_line(_decided(water, path, hollow))
				_expect(line.length() > 40 and line[0] == line[0].to_upper(), "a line about the valley: %s" % line)
	_expect(seen.size() == 18, "every way the story goes gives him another six: %d" % seen.size())
	_expect(FullMatch.lineup(_decided(WaterDecision.TOWN, PathDecision.LANE, "")).is_empty(), "nobody while it is not open")


func _test_numbers_and_level() -> void:
	var world_state := _decided(WaterDecision.TOWN, PathDecision.AROUND, HollowDecision.LIGHT)
	for fit: int in [1, 2, 3, 4, 5, 6]:
		var party: Array[CreatureInstance] = []
		for index in fit:
			party.append(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 13))
		# Fainted ones do not count.
		var tired := CreatureInstance.new(ContentCatalog.creature(&"ampust"), 30)
		tired.current_hp = 0
		party.append(tired)
		var match_encounter := FullMatch.encounter(world_state, party)
		_expect(match_encounter.creatures.size() == clampi(fit, 4, 6), "%d fit: he brings %d" % [fit, match_encounter.creatures.size()])
		_expect(match_encounter.creatures.all(func(creature: EncounterCreature) -> bool: return creature.level == 13), "at the level of the fit ones")
		_expect(match_encounter.kind == BattleState.Kind.RIVAL, "it is a rival's battle")
		_expect(match_encounter.create_party(fit).size() == match_encounter.creatures.size(), "nobody else joins")
	var weak: Array[CreatureInstance] = [CreatureInstance.new(ContentCatalog.creature(&"mossling"), 3)]
	_expect(FullMatch.encounter(world_state, weak).creatures[0].level == FullMatch.LOWEST_LEVEL, "he has travelled: never below his own level")
	var names := FullMatch.names(FullMatch.encounter(world_state, weak))
	_expect(names == "Lantern, Datum, Fathom and Clinker", "he names them: %s" % names)


## A save from before the full match has no facts for it, and loads as one in which he has not asked.
func _test_old_saves() -> void:
	var old := SaveData.new()
	old.region = ContentCatalog.REGIONS[0]
	old.party.append(CreatureInstance.new(ContentCatalog.creature(&"ampust"), 12))
	old.world.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	old.world.set_fact(PathDecision.FACT, PathDecision.LANE)
	old.world.set_fact(HollowDecision.FACT, HollowDecision.SLEEP)
	var read := SaveData.decode(JSON.parse_string(JSON.stringify(old.encode())))
	_expect(read.problem == SaveData.Problem.NONE, "an old save still loads: %s" % read.problem)
	var world_state := read.world
	_expect(FullMatch.asks_today(world_state, 1) and not FullMatch.is_won(world_state), "and he asks in it")


## Six against six at the same level, played sensibly: won about as often as lost, in every
## way the story goes; and somebody who presses anything mostly loses.
func _test_balance() -> void:
	print("| Water | Path | Hollow | Won, sensible | Turns | Switches | Won, random |")
	print("| --- | --- | --- | --- | --- | --- | --- |")
	var all_won := 0
	var all_battles := 0
	var all_turns := 0
	var random_won := 0
	var unending := 0
	var all_careless := 0
	var by_path := {}
	for water: String in [WaterDecision.TOWN, WaterDecision.POOL]:
		for path: String in PathDecision.ANSWERS:
			for hollow: String in HollowDecision.ANSWERS:
				var world_state := _decided(water, path, hollow)
				var won := 0
				var turns := 0
				var switches := 0
				var won_randomly := 0
				for battle_seed in BATTLES:
					var random := RandomNumberGenerator.new()
					random.seed = battle_seed
					var level: int = LEVELS[battle_seed % LEVELS.size()]
					var party := _drawn(random, level)
					var match_encounter := FullMatch.encounter(world_state, party)
					var player := BattlePlayer.new(Style.SENSIBLE, random)
					var result := player.play(party, match_encounter.create_party(party.size()), match_encounter.kind)
					unending += int(result.is_empty())
					won += int(result == &"won")
					turns += player.turns
					switches += player.switches
					if battle_seed < CARELESS:
						var careless := BattlePlayer.new(Style.RANDOM, random)
						var other := _drawn(random, level)
						won_randomly += int(careless.play(other, match_encounter.create_party(other.size()), match_encounter.kind) == &"won")
				all_won += won
				all_turns += turns
				all_battles += BATTLES
				random_won += won_randomly
				all_careless += CARELESS
				print("| %s | %s | %s | %d %% | %d | %.1f | %d %% |" % [
					water, path, hollow, roundi(100.0 * won / BATTLES), roundi(float(turns) / BATTLES),
					float(switches) / BATTLES, roundi(100.0 * won_randomly / CARELESS),
				])
				by_path[path] = by_path.get(path, 0) + won
	var share := float(all_won) / all_battles
	print("\nSix against six at the same level, sensible: won %d %% in %d battles, %d turns on the whole; pressing anything: %d %%." % [
		roundi(100.0 * share), all_battles, roundi(float(all_turns) / all_battles), roundi(100.0 * random_won / all_careless)])
	for path: String in by_path:
		var path_share: float = by_path[path] / (6.0 * BATTLES)
		_expect(path_share >= 0.3 and path_share <= 0.75, "%s: no answer makes him far harder or easier: %.2f" % [path, path_share])
	_expect(unending <= all_battles * 0.03, "nearly every one ends: %d do not" % unending)
	_expect(share >= 0.35 and share <= 0.65, "a fair party wins between 35 and 65 percent: %.2f" % share)
	_expect(float(all_turns) / all_battles <= MOST_TURNS, "not long for its own sake")
	_expect(float(random_won) / all_careless <= share - 0.2, "choices matter")


## Six as a player could have them: Ampust and five others, all at `level`.
func _drawn(random: RandomNumberGenerator, level: int) -> Array[CreatureInstance]:
	var party := DrawnParty.draw(random, FullMatch.MOST, &"corin_lane")
	for creature in party:
		var grown := CreatureInstance.new(creature.definition, level)
		party[party.find(creature)] = grown
	return party


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
