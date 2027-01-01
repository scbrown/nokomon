extends SceneTree
## Corin's full match, six against six at the same level, with the real engine and a player who
## plays sensibly, see tests/fixtures/battle_player.gd: won about as often as lost, all together
## and whichever answer was given to the old path; and somebody who presses anything mostly
## loses. Its own file, because it plays more than a thousand matches.

const BattlePlayer := preload("res://tests/fixtures/battle_player.gd")
const DrawnParty := preload("res://tests/fixtures/drawn_party.gd")
const Style := BattlePlayer.Style

## For each of the eighteen ways the story can go, each with parties of its own.
const BATTLES := 60
## Fixed, and other than those with which the lineups were chosen.
const FIRST_SEED := 20000
const SEEDS_PER_WAY := 1000
## Of them, so many are played once more by somebody who presses anything.
const CARELESS := 6
const LEVELS: Array[int] = [10, 12, 14]
## Won by a sensible player, all together and by each answer to the old path.
const WON := Vector2(0.42, 0.60)
const WON_BY_PATH := Vector2(0.35, 0.65)
## A full match is long, but not for its own sake: so many turns at most, on the whole. Measured
## with thirteen first seeds, 20000 to 260000, 14040 battles: 83.7 turns. One battle differs
## from the next by about 34 turns, so the mean of the 1080 here moves by 1.0 (standard
## deviation) from one first seed to another; it was between 82.4 and 85.8. The seeds are fixed,
## but any change of the battles deals them anew, so that much is chance. 90 is six times that
## above the mean: chance alone does not reach it, nor does it together with a change that adds
## three turns. One that adds ten is over it with nearly any seeds. If this fails, matches have
## become longer: look for the reason, and measure again before changing the number.
const MOST_TURNS := 90
## At most this share may still be going after BattlePlayer.MOST_TURNS.
const MOST_UNENDING := 0.03

var failures := 0


func _init() -> void:
	_test_balance()
	print("full match balance: %d failure(s)" % failures)
	quit(1 if failures else 0)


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
	var way := 0
	for water: String in [WaterDecision.TOWN, WaterDecision.POOL]:
		for path: String in PathDecision.ANSWERS:
			for hollow: String in HollowDecision.ANSWERS:
				var world_state := WorldState.new()
				world_state.set_fact(WaterDecision.FACT, water)
				world_state.set_fact(PathDecision.FACT, path)
				world_state.set_fact(HollowDecision.FACT, hollow)
				var won := 0
				var turns := 0
				var switches := 0
				var won_randomly := 0
				for battle in BATTLES:
					var random := RandomNumberGenerator.new()
					random.seed = FIRST_SEED + way * SEEDS_PER_WAY + battle
					var level: int = LEVELS[battle % LEVELS.size()]
					var party := _drawn(random, level)
					var match_encounter := FullMatch.encounter(world_state, party)
					var player := BattlePlayer.new(Style.SENSIBLE, random)
					var result := player.play(party, match_encounter.create_party(party.size()), match_encounter.kind)
					unending += int(result.is_empty())
					won += int(result == &"won")
					turns += player.turns
					switches += player.switches
					if battle < CARELESS:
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
				way += 1
	var share := float(all_won) / all_battles
	print("\nSix against six at the same level, sensible: won %d %% in %d battles, %.1f turns on the whole, %d without an end; pressing anything: %d %%." % [
		roundi(100.0 * share), all_battles, float(all_turns) / all_battles, unending, roundi(100.0 * random_won / all_careless)])
	for path: String in by_path:
		var path_share: float = by_path[path] / (6.0 * BATTLES)
		print("%s: %d %%" % [path, roundi(100.0 * path_share)])
		_expect(path_share >= WON_BY_PATH.x and path_share <= WON_BY_PATH.y, "%s: no answer makes him far harder or easier: %.2f" % [path, path_share])
	_expect(unending <= all_battles * MOST_UNENDING, "nearly every one ends: %d do not" % unending)
	_expect(share >= WON.x and share <= WON.y, "a fair party wins between %d and %d percent: %.2f" % [roundi(WON.x * 100), roundi(WON.y * 100), share])
	var mean_turns := float(all_turns) / all_battles
	_expect(mean_turns <= MOST_TURNS, "not long for its own sake: %.1f turns, at most %d" % [mean_turns, MOST_TURNS])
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
