extends SceneTree
## Plays the way through the prototype with the real engine and the real EXP, from
## Ampust alone to Antlermoth. Every route is drawn from a seed: who is met first
## and who joins. The first table shows what so many wild battles are worth, the
## second what whole play-throughs come to.

const BattlePlayer := preload("res://tests/fixtures/battle_player.gd")
const Style := BattlePlayer.Style

const ROUTES := 30
const MOST_WILD := 16
const GOOD_ODDS := 2.0 / 3.0
const START_LEVEL := 5
const SLUGGISH := 60

# To turn a play-through into minutes. The first is about what a line and its motion
# take on the battle screen; the others are estimates.
const EVENT_SECONDS := 1.2
const CHOICE_SECONDS := 6.0
## Finding a creature and reaching it, and the summary afterwards.
const MEETING_SECONDS := 50.0
const CLINIC_SECONDS := 60.0
const TENDING_SECONDS := 8.0
## The opening, the townspeople, the pool, the glow, Corin's story and the sluice.
const STORY_SECONDS := 20.0 * 60.0


## One way through the game.
class Route:
	extends RefCounted
	var party: Array[CreatureInstance] = []
	var player: BattlePlayer
	var random := RandomNumberGenerator.new()
	var style: Style
	## How many creatures travel along at most. With a full party of six everybody
	## else is befriended, too, and goes to the sanctuary.
	var size: int
	var levels: Dictionary[StringName, int] = {}
	var meetings: Dictionary[StringName, int] = {}
	var befriended: Array[StringName] = []
	var last_met: StringName
	var wild_battles := 0
	var lost := 0
	var rests := 0
	var tended := 0
	var seconds := 0.0
	## After how many battles the first new move and the first evolution came; -1 before.
	var first_move := -1
	var first_evolution := -1
	var battles := 0

	func _init(route_seed: int, route_style: Style, route_size: int) -> void:
		random.seed = route_seed
		style = route_style
		size = route_size
		player = BattlePlayer.new(style, random)
		party.append(CreatureInstance.new(ContentCatalog.creature(&"ampust"), START_LEVEL))
		for spawn in _on_the_way():
			levels[spawn.id] = spawn.lowest_level
			meetings[spawn.id] = 0

	## The lane west of the town is a detour, which takes a player longer.
	static func _on_the_way() -> Array[SpawnDefinition]:
		return ContentCatalog.spawns().filter(func(spawn: SpawnDefinition) -> bool: return not ExplorationWorld.is_in_lane(spawn.position))

	## Brackenewt joins at the pool without a battle. The one who leads gets the EXP
	## of a fighter.
	func clear_the_pool() -> void:
		if party.size() < size:
			var newt := CreatureInstance.new(ContentCatalog.creature(&"brackenewt"), levels[&"brackenewt"])
			grow([party[0]], [newt], BattleState.Kind.WILD)
			party.append(newt)

	## Meet whoever was met least, the nearest to the town first, but not always.
	## False when nobody is left.
	func meet_someone() -> bool:
		var here := _on_the_way().filter(func(spawn: SpawnDefinition) -> bool:
			# Nobody has to wait for the night or the rain to win.
			return spawn.roams and spawn.comes == SpawnDefinition.Comes.ALWAYS and (spawn.always_another or not befriended.has(spawn.id)) and (spawn.after.is_empty() or befriended.has(spawn.after))
		)
		if here.is_empty():
			return false
		here.sort_custom(func(one: SpawnDefinition, other: SpawnDefinition) -> bool:
			var ranks := [one, other].map(func(spawn: SpawnDefinition) -> float:
				return spawn.position.x + 10000.0 * meetings[spawn.id] + 1000000.0 * int(spawn.id == last_met)
			)
			return ranks[0] < ranks[1]
		)
		var spawn: SpawnDefinition = here[1 if here.size() > 1 and random.randf() < 0.3 else 0]
		var wild := CreatureInstance.new(ContentCatalog.creature(spawn.creature), levels[spawn.id])
		var wants_friend := party.size() < size or size == GameSession.MAX_PARTY_SIZE
		var opponents: Array[CreatureInstance] = [wild]
		if style == Style.SENSIBLE:
			_lead_against(wild)
		seconds += MEETING_SECONDS
		wild_battles += 1
		meetings[spawn.id] += 1
		last_met = spawn.id
		match battle(opponents, BattleState.Kind.WILD, wants_friend):
			&"befriended":
				befriended.append(spawn.id)
				if party.size() < size:
					party.append(wild)
			&"won":
				levels[spawn.id] = mini(levels[spawn.id] + 1, spawn.highest_level)
		# A sensible player lets friends tend each other, and walks back to the clinic in time.
		if style == Style.SENSIBLE:
			var times := BattlePlayer.tend_each_other(party)
			tended += times
			seconds += times * TENDING_SECONDS
		if style == Style.SENSIBLE and party.any(func(creature: CreatureInstance) -> bool:
			return creature.current_hp * 2 < creature.max_hp()
		):
			rest()
		return true

	func battle(opponents: Array[CreatureInstance], kind: BattleState.Kind, wants_friend := false) -> StringName:
		var result := player.play(party, opponents, kind, wants_friend)
		battles += 1
		seconds += player.events * EVENT_SECONDS + player.turns * CHOICE_SECONDS
		if result == &"won" or result == &"befriended":
			grow(player.fought, opponents, kind)
		elif result == &"lost":
			lost += 1
			rest()
		return result

	func grow(fighters: Array[CreatureInstance], opponents: Array[CreatureInstance], kind: BattleState.Kind) -> void:
		for gain in ProgressRules.share(party, fighters, opponents, kind):
			var creature := gain.creature
			var form := ProgressRules.next_form(creature) if gain.levels() > 0 else null
			var new_moves := gain.new_moves
			if form != null:
				first_evolution = battles if first_evolution < 0 else first_evolution
				new_moves += ProgressRules.evolve(creature, form).new_moves
			if not new_moves.is_empty() and first_move < 0:
				first_move = battles
			# The careless keep what they have.
			if style == Style.SENSIBLE and not new_moves.is_empty():
				_equip_the_best(creature)

	## The three techniques with the most power, counting an effect as the opponent
	## does, and the latest Instinct.
	func _equip_the_best(creature: CreatureInstance) -> void:
		var instincts: Array[StringName] = []
		var techniques: Array[StringName] = []
		var worth: Dictionary[StringName, float] = {}
		for id in creature.known_moves:
			var move := ContentCatalog.move(id)
			(instincts if move.is_instinct else techniques).append(id)
			var hinders := move.effects.any(func(effect: MoveEffect) -> bool:
				return not effect.on_self and effect.kind in [MoveEffect.Kind.STAGE, MoveEffect.Kind.STATUS]
			)
			# On a tie the one it has known for longer.
			worth[id] = move.power + (OpponentChoice.EFFECT_WORTH if hinders else 0.0) - 0.01 * worth.size()
		techniques.sort_custom(func(one: StringName, other: StringName) -> bool: return worth[one] > worth[other])
		creature.equip(techniques.slice(0, CreatureInstance.MAX_TECHNIQUES) + instincts.slice(-1))

	func rest() -> void:
		rests += 1
		seconds += CLINIC_SECONDS
		for creature in party:
			creature.heal()

	func average_level() -> float:
		return party.reduce(func(sum: int, creature: CreatureInstance) -> int: return sum + creature.level, 0) / float(party.size())

	## The same party, rested, for a battle that leaves no trace here.
	func rehearsal() -> Route:
		var result := Route.new(0, style, size)
		result.random = random
		result.player = BattlePlayer.new(style, random)
		result.party.clear()
		for creature in party:
			var copy := CreatureInstance.new(creature.definition, creature.level)
			copy.known_moves = creature.known_moves.duplicate()
			copy.equipped_moves = creature.equipped_moves.duplicate()
			copy.experience = creature.experience
			result.party.append(copy)
		return result

	## Whoever suits best goes first; among equals the one that has the least EXP.
	func _lead_against(wild: CreatureInstance) -> void:
		party.sort_custom(func(one: CreatureInstance, other: CreatureInstance) -> bool:
			var ranks := [one, other].map(func(creature: CreatureInstance) -> float:
				return BattlePlayer.advantage(creature, wild) - creature.level * 0.01 - 100.0 * int(creature.is_fainted())
			)
			return ranks[0] > ranks[1]
		)


var failures := 0


func _init() -> void:
	var needed := {}
	for style: Style in [Style.SENSIBLE, Style.CARELESS]:
		for size in [2, 3]:
			needed[[style, size]] = _print_odds(style, size)
	for size in [2, 3]:
		var sensible: Array = needed[[Style.SENSIBLE, size]]
		var careless: Array = needed[[Style.CARELESS, size]]
		_expect(sensible[0] >= 5 and sensible[0] <= 9, "%d creatures are ready for Corin after %d wild battles" % [size, sensible[0]])
		_expect(sensible[1] >= 5 and sensible[1] <= 11, "%d creatures are ready for Antlermoth after %d" % [size, sensible[1]])
		_expect(careless[0] >= sensible[0] + 3 and careless[1] >= sensible[1] + 3, "choices matter with %d: %s" % [size, careless])
	_print_play_throughs()
	print("route balance: %d failure(s)" % failures)
	quit(1 if failures else 0)


## What the party is worth after each wild battle. Returns how many it takes until
## Corin and then Antlermoth are won two times in three.
func _print_odds(style: Style, size: int) -> Array[int]:
	var name: String = Style.find_key(style).to_lower()
	print("\n%d creatures, %s\n" % [size, name])
	print("| Wild battles | Ampust's level | Average level | Corin won | then Antlermoth won |")
	print("| --- | --- | --- | --- | --- |")
	var needed: Array[int] = [MOST_WILD + 1, MOST_WILD + 1]
	var routes: Array[Route] = []
	for route_seed in ROUTES:
		routes.append(Route.new(route_seed, style, size))
		if route_seed % 2 == 0:
			routes[-1].clear_the_pool()
	for count in range(1, MOST_WILD + 1):
		var leader := 0.0
		var average := 0.0
		for route in routes:
			route.meet_someone()
			for creature in route.party:
				if creature.definition.id == &"ampust":
					leader += float(creature.level) / ROUTES
			average += route.average_level() / ROUTES
		var odds: Array[float] = [_odds(routes, &"corin_vale"), _odds(routes, &"hollow_guardian")]
		for index in odds.size():
			if odds[index] >= GOOD_ODDS:
				needed[index] = mini(needed[index], count)
		print("| %d | %.1f | %.1f | %d %% | %d %% |" % [count, leader, average, roundi(100 * odds[0]), roundi(100 * odds[1])])
	return needed


## The share of routes that win now. Antlermoth comes after Corin, so his EXP is
## added first.
func _odds(routes: Array[Route], id: StringName) -> float:
	var won := 0
	var encounter := ContentCatalog.encounter(id)
	for route in routes:
		var now := route.rehearsal()
		if id == &"hollow_guardian":
			var corin := ContentCatalog.encounter(&"corin_vale")
			now.grow(now.party, corin.create_party(), corin.kind)
			now.rest()
		won += int(now.battle(encounter.create_party(), encounter.kind) == &"won")
	return float(won) / routes.size()


func _print_play_throughs() -> void:
	print("\nWhole play-throughs; everybody may join\n")
	print("| Player | Finished | Wild battles | All battles | Wild ones before Corin | with one met before | Lost | Rests | Tended | First new move | First evolution | Level at the end | Minutes, estimated |")
	print("| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
	for style: Style in [Style.SENSIBLE, Style.CARELESS]:
		var finished := 0
		var numbers: Dictionary[String, Array] = {}
		for route_seed in ROUTES:
			var route := Route.new(route_seed, style, GameSession.MAX_PARTY_SIZE)
			var note := func(key: String, value: float) -> void:
				if not numbers.has(key):
					numbers[key] = []
				numbers[key].append(value)
			route.seconds = STORY_SECONDS
			if not _overcome(route, &"corin_vale", 3 if style == Style.SENSIBLE else 2):
				continue
			note.call("before", route.wild_battles)
			if not _overcome(route, &"hollow_guardian", 3):
				continue
			finished += 1
			note.call("wild", route.wild_battles)
			note.call("again", route.wild_battles - route.meetings.values().filter(func(count: int) -> bool: return count > 0).size())
			note.call("lost", route.lost)
			note.call("rests", route.rests)
			note.call("tended", route.tended)
			note.call("move", route.first_move)
			# Whoever has seen none by the end counts as later than everybody.
			note.call("evolution", route.first_evolution if route.first_evolution > 0 else 99)
			note.call("battles", route.battles)
			note.call("level", route.average_level())
			note.call("minutes", route.seconds / 60.0)
		print("| %s | %d of %d | %s |" % [Style.find_key(style).to_lower(), finished, ROUTES, " | ".join(
			["wild", "battles", "before", "again", "lost", "rests", "tended", "move", "evolution", "level", "minutes"].map(func(key: String) -> String: return _spread(numbers.get(key, [])))
		)])
		_expect(finished == ROUTES, "everybody can finish: %d" % finished)
		if finished < ROUTES:
			continue
		var middle := func(key: String) -> float: return _part(numbers[key], 0.5)
		_expect(middle.call("minutes") >= 60 and _part(numbers["minutes"], 0.9) <= 90, "60 to 90 minutes, not %s" % _spread(numbers["minutes"]))
		_expect(middle.call("again") <= middle.call("wild") / 2.0, "most battles are with somebody new: %s" % _spread(numbers["again"]))
		_expect(middle.call("move") <= 6, "a new move comes early: %s" % _spread(numbers["move"]))
		_expect(middle.call("evolution") <= middle.call("battles"), "an evolution before the end: %s" % _spread(numbers["evolution"]))


## Meet creatures until `fit` travel along, then try, and after a defeat meet two
## more before trying again. A new try is made in another order.
func _overcome(route: Route, id: StringName, fit: int) -> bool:
	var encounter := ContentCatalog.encounter(id)
	while route.party.size() < fit:
		if route.wild_battles == 2:
			route.clear_the_pool()
		if route.wild_battles > SLUGGISH or not route.meet_someone():
			return false
	while route.battles < SLUGGISH:
		if route.style == Style.SENSIBLE:
			route.rest()
		for index in route.party.size():
			var other := route.random.randi_range(index, route.party.size() - 1)
			var creature := route.party[index]
			route.party[index] = route.party[other]
			route.party[other] = creature
		if route.battle(encounter.create_party(), encounter.kind) == &"won":
			return true
		for step in 2:
			route.meet_someone()
	return false


## The middle and, in brackets, the tenth from below and from above.
func _spread(values: Array) -> String:
	if values.is_empty():
		return "-"
	return ("%d (%d to %d)" % [0.5, 0.1, 0.9].map(func(part: float) -> float: return _part(values, part))).replace("99", "none")


func _part(values: Array, part: float) -> float:
	values.sort()
	return values[int((values.size() - 1) * part)]


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
