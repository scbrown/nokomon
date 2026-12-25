extends SceneTree
## A change of places is worth its turn, and only when it is sensible: whoever does it when
## it is better wins clearly more often than whoever never does, with three and with four,
## against Corin and against Antlermoth. Whoever does it all the time wins less than either.
## tests/tools/measure_switching.gd prints the whole table. And Corin calls somebody back in his
## real battle, where a friend with a punishing technique can be by then.

const BattlePlayer := preload("res://tests/fixtures/battle_player.gd")
const DrawnParty := preload("res://tests/fixtures/drawn_party.gd")
const Style := BattlePlayer.Style
const BATTLES := 400
## For those that are far behind.
const FEWER_BATTLES := 80
## By party size: how many more in a hundred, at least and at most. Four win so often that
## little is left to gain.
const GAIN := {3: [0.08, 0.15], 4: [0.06, 0.15]}

var failures := 0


func _init() -> void:
	print("| Against | Party | never | when it is better | every second turn | every turn |")
	print("| --- | --- | --- | --- | --- | --- |")
	for id: StringName in [&"corin_vale", &"hollow_guardian"]:
		for size: int in GAIN:
			var never := _share(id, size, Style.STEADY, BATTLES)
			var sensible := _share(id, size, Style.SENSIBLE, BATTLES)
			var fidgeting := _share(id, size, Style.FIDGETING, FEWER_BATTLES)
			var restless := _share(id, size, Style.RESTLESS, FEWER_BATTLES)
			print("| %s | %d | %s |" % [id, size, " | ".join(
				[never, sensible, fidgeting, restless].map(func(share: float) -> String: return "%.1f %%" % (100 * share))
			)])
			var gain := sensible - never
			_expect(gain >= GAIN[size][0] and gain <= GAIN[size][1], "%s, %d: a sensible change is worth its turn: %.3f" % [id, size, gain])
			_expect(maxf(fidgeting, restless) < never, "%s, %d: changing all the time is not" % [id, size])
	_test_corin_is_punished()
	print("switching: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Undertow beats Lantern. Clinker comes in, is hopeless against Water and called back for
## Datum, and Undertow strikes him on his way out. After that nobody is called back any more.
func _test_corin_is_punished() -> void:
	var newt := CreatureInstance.new(ContentCatalog.creature(&"brackenewt"), 7)
	_expect(newt.equipped_moves.has(&"undertow"), "Brackenewt has Undertow by then")
	var corin := ContentCatalog.encounter(&"corin_vale")
	var his := corin.create_party()
	var battle := BattleState.create([newt], his, corin.kind)
	var undertow := BattleAction.use_move(&"undertow")
	_expect(battle.enemy_intent() != &"switch", "Lantern stays")
	his[0].current_hp = 1
	while battle.active(BattleState.OPPONENT) == his[0]:
		newt.current_hp = newt.max_hp()
		battle.submit(undertow)
	_expect(battle.active(BattleState.OPPONENT) == his[1] and battle.enemy_intent() == &"switch", "Clinker is about to be called back")
	newt.status = &""
	var kinds := battle.submit(undertow).map(func(event: BattleEvent) -> StringName: return event.kind)
	_expect(kinds.find(&"damage") >= 0 and kinds.find(&"damage") < kinds.find(&"left"), "struck before leaving: %s" % [kinds])
	_expect(his[1].current_hp < his[1].max_hp() and his[2].current_hp == his[2].max_hp(), "Clinker, and not Datum")
	_expect(battle.active(BattleState.OPPONENT) == his[2], "Datum is in")
	var calls := 0
	while battle.result().is_empty():
		newt.current_hp = newt.max_hp()
		newt.status = &""
		calls += int(battle.enemy_intent() == &"switch")
		battle.submit(undertow)
	_expect(calls == 0, "once in a battle")


func _share(id: StringName, size: int, style: Style, battles: int) -> float:
	var encounter := ContentCatalog.encounter(id)
	var won := 0
	for battle_seed in battles:
		var random := RandomNumberGenerator.new()
		random.seed = battle_seed
		var player := BattlePlayer.new(style, random)
		var party := DrawnParty.draw(random, size, id)
		won += int(player.play(party, encounter.create_party(size), encounter.kind) == &"won")
	return float(won) / battles


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
