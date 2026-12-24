extends SceneTree
## Readiness against the real engine: parties as they come along the way battle the
## rival and the guardian. Those it calls ready mostly win even when they strike with
## anything, and the others mostly lose then, whatever their number and level.

const RouteBalance := preload("res://tests/test_route_balance.gd")
const Style := RouteBalance.Style

const ROUTES := 8
const MEETINGS := 11

var failures := 0


func _init() -> void:
	_test_rules()
	_test_number_needed()
	for id: StringName in [&"corin_vale", &"hollow_guardian"]:
		_compare(ContentCatalog.encounter(id))
	print("readiness: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_rules() -> void:
	var corin := ContentCatalog.encounter(&"corin_vale")
	var facts := WorldState.new()
	var low := _party([&"mossling", &"brackenewt"], 4)
	var high := _party([&"mossling", &"brackenewt"], 12)
	_expect(Readiness.of(low, facts, corin) == Readiness.WEAK, "two at level 4 are weak")
	_expect(Readiness.of(high, facts, corin) == Readiness.READY, "two at level 12 are ready")
	# What they can do counts, not the level alone.
	var good := _party([&"ampust", &"brackenewt", &"srmimilghel"], 7)
	var bad := _party([&"mossling", &"mossling", &"mossling"], 7)
	_expect(Readiness.margin(good, corin.create_party()) > Readiness.margin(bad, corin.create_party()), "a good match counts")

	for creature in high:
		creature.current_hp = 1
	_expect(Readiness.of(high, facts, corin) == Readiness.TIRED, "hurt, but strong")
	_expect(high.all(func(creature: CreatureInstance) -> bool: return creature.current_hp == 1), "asking changes nobody")
	_expect(Readiness.margin([] as Array[CreatureInstance], corin.create_party()) == -100, "nobody at all")

	# A defeat asks for more, a second one with less does not take it back.
	Readiness.note_defeat(facts, corin, 40)
	Readiness.note_defeat(facts, corin, -60)
	_expect(Readiness.needed_margin(facts, corin) == 40 + Readiness.AFTER_DEFEAT, "stronger than last time")
	_expect(WorldState.decode(facts.encode()).get_fact(Readiness.lost_fact(corin)) == 40, "a save keeps it")
	Readiness.note_defeat(facts, corin, 100)
	_expect(Readiness.needed_margin(facts, corin) == Readiness.MOST_NEEDED, "but there is a limit")
	var weak_defeat := WorldState.new()
	Readiness.note_defeat(weak_defeat, corin, -100)
	_expect(Readiness.needed_margin(weak_defeat, corin) == corin.ready_margin, "and never less than at first")


## The number that Corin and the familiar name is enough, and one less is not.
func _test_number_needed() -> void:
	var corin := ContentCatalog.encounter(&"corin_vale")
	var facts := WorldState.new()
	var numbers := {}
	for level in range(3, 9):
		var two := _party([&"mossling", &"brackenewt"], level)
		if Readiness.of(two, facts, corin) == Readiness.READY:
			continue
		var number := Readiness.number_needed(two, facts, corin, 5)
		numbers[number] = level
		for size in range(3, 6):
			var many := _party([&"mossling", &"brackenewt", &"mossling", &"brackenewt", &"mossling"].slice(0, size), level)
			var is_ready := Readiness.of(many, facts, corin) == Readiness.READY
			if number == 0 or size < number:
				_expect(not is_ready, "%d at level %d are not enough" % [size, level])
			elif size == number:
				_expect(is_ready, "%d at level %d are enough" % [size, level])
	print("friends needed, with the highest level of two: %s" % numbers)
	_expect(numbers.has(0) and numbers.size() > 1, "sometimes more help, sometimes only practice: %s" % numbers)

	var newcomer := _party([&"mossling"], 3)
	var blow := Readiness.one_blow(newcomer, _party([&"cindervole"], 14))
	_expect(blow.size() == 2 and blow[1] == newcomer[0], "one blow is enough")
	_expect(Readiness.one_blow(_party([&"mossling"], 20), _party([&"cindervole"], 3)).is_empty(), "or not")


func _compare(encounter: EncounterDefinition) -> void:
	var battles := {true: 0, false: 0}
	var won := {true: 0, false: 0}
	for size: int in [2, 3, 4, 5, 6]:
		for route_seed in ROUTES:
			var route := RouteBalance.Route.new(route_seed * 11 + size, Style.SENSIBLE, size)
			for count in MEETINGS:
				if count == 2 or (count == 0 and size == 2 and route_seed % 2 == 0):
					route.clear_the_pool()
				route.meet_someone()
				if route.party.size() < 2 or count % 2 == 0:
					continue
				var now := route.rehearsal()
				if encounter.kind == BattleState.Kind.GUARDIAN:
					var corin := ContentCatalog.encounter(&"corin_vale")
					now.grow(now.party, corin.create_party(), corin.kind)
					now.rest()
				now.shuffle()
				now.player = RouteBalance.BattlePlayer.new(Style.CARELESS, now.random)
				var is_ready := Readiness.of(now.party, WorldState.new(), encounter) == Readiness.READY
				battles[is_ready] += 1
				won[is_ready] += int(now.battle(encounter.create_party(now.party.size()), encounter.kind) == &"won")
	print("%s: ready %d of %d won, not ready %d of %d" % [encounter.id, won[true], battles[true], won[false], battles[false]])
	_expect(won[true] >= battles[true] * 0.75, "%s: who is ready wins" % encounter.id)
	_expect(won[false] <= battles[false] * 0.35, "%s: who is not mostly loses" % encounter.id)
	_expect(battles[true] >= 40 and battles[false] >= 40, "%s: both happen" % encounter.id)


func _party(species: Array, level: int) -> Array[CreatureInstance]:
	var party: Array[CreatureInstance] = []
	for id: StringName in species:
		party.append(CreatureInstance.new(ContentCatalog.creature(id), level))
	return party


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
