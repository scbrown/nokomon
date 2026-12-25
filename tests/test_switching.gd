extends SceneTree
## A change of places is worth its turn, and only when it is sensible: whoever does it when
## it is better wins clearly more often than whoever never does, with three and with four,
## against Corin and against Antlermoth. Whoever does it all the time wins less than either.
## tests/tools/measure_switching.gd prints the whole table.

const BattlePlayer := preload("res://tests/fixtures/battle_player.gd")
const DrawnParty := preload("res://tests/fixtures/drawn_party.gd")
const Style := BattlePlayer.Style
const BATTLES := 400
## For those that are far behind.
const FEWER_BATTLES := 80
## By party size: how many more in a hundred, at least and at most. Four win so often that
## little is left to gain.
const GAIN := {3: [0.08, 0.17], 4: [0.06, 0.15]}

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
	print("switching: %d failure(s)" % failures)
	quit(1 if failures else 0)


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
