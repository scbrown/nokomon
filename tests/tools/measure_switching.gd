extends SceneTree
## Plays every encounter many times with the real engine, once for each way of changing places,
## and prints how often the player wins, and in brackets how often they change places by choice
## in one battle:
##
##     godot --headless --path . --script res://tests/tools/measure_switching.gd -- 400 corin_vale
##
## The number is how many battles there are for each cell; without a name it goes through all
## encounters. Every player gets the same parties, see tests/fixtures/drawn_party.gd. The
## players are in tests/fixtures/battle_player.gd and choose their moves in the same way:
##
## - steady: never changes places while somebody can still battle;
## - sensible: does so when that is better;
## - fidgeting: in every second turn, whatever stands there;
## - restless: in every turn.

const BattlePlayer := preload("res://tests/fixtures/battle_player.gd")
const DrawnParty := preload("res://tests/fixtures/drawn_party.gd")
const Style := BattlePlayer.Style
const STYLES: Array[Style] = [Style.STEADY, Style.SENSIBLE, Style.FIDGETING, Style.RESTLESS]
const SIZES: Array[int] = [2, 3, 4, 6]


func _init() -> void:
	var arguments := OS.get_cmdline_user_args()
	var battles := int(arguments[0]) if not arguments.is_empty() else 400
	print("| Against | Party | %s |" % " | ".join(STYLES.map(func(style: Style) -> String: return Style.find_key(style).to_lower())))
	print("| --- | --- |%s" % " --- |".repeat(STYLES.size()))
	for encounter in ContentCatalog.encounters():
		if arguments.size() > 1 and encounter.id != StringName(arguments[1]):
			continue
		for size in SIZES:
			var cells: Array[String] = []
			for style in STYLES:
				cells.append(_play_many(encounter, size, style, battles))
			print("| %s | %d | %s |" % [encounter.id, size, " | ".join(cells)])
	quit()


func _play_many(encounter: EncounterDefinition, size: int, style: Style, battles: int) -> String:
	var won := 0
	var switches := 0
	for battle_seed in battles:
		var random := RandomNumberGenerator.new()
		random.seed = battle_seed
		var player := BattlePlayer.new(style, random)
		var party := DrawnParty.draw(random, size, encounter.id)
		won += int(player.play(party, encounter.create_party(size), encounter.kind) == &"won")
		switches += player.switches
	return "%.1f %% (%.1f)" % [100.0 * won / battles, float(switches) / battles]
