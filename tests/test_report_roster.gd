extends SceneTree

const BAD_KIND := "the battle it began with is of no known kind"
const BAD_COUNT := "the battle it began with has no opponents, or more than six"

var failures := 0


func _init() -> void:
	_expect(_report(0, 1))
	_expect(_report(BattleState.Kind.size() - 1, SaveData.MAX_PARTY_SIZE))
	_expect(_report(-1, 1), BAD_KIND)
	_expect(_report(BattleState.Kind.size(), 1), BAD_KIND)
	_expect(_report(0, 0), BAD_COUNT)
	_expect(_report(0, SaveData.MAX_PARTY_SIZE + 1), BAD_COUNT)

	var invalid := _report(0, 1)
	invalid.start.battle.creatures.sanctuary[0].level = 0
	_expect(invalid, "the creatures of the battle it began with cannot be read (UNREADABLE)")

	print("Report roster failures: %d" % failures)
	quit(1 if failures else 0)


func _report(kind: int, opponents: int) -> Dictionary:
	var save := SaveData.new()
	save.region = ExplorationWorld.REGION_ID
	save.party = [CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Ampust")]
	var player := save.encode()
	for i in opponents:
		save.sanctuary.append(CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Foe %d" % i))
	var battle := {"kind": kind, "creatures": save.encode()}
	return ReportFormat.make({
		"id": "a".repeat(32),
		"system": "linux",
		"window": {"width": 640, "height": 480, "touch": false, "last_input": "keys"},
		"place": {"region": "", "position": [0, 0], "screen": "battle"},
		"start": {"tick": 0, "kind": "battle", "save": player, "battle": battle},
		"now": {"save": player},
	})


func _expect(report: Dictionary, refusal: String = "") -> void:
	var result := ReportFormat.check(JSON.stringify(report))
	if refusal.is_empty():
		if result.has("report"):
			return
	elif result == {"problem": "The report is refused: %s." % refusal}:
		return
	failures += 1
	var battle: Dictionary = report.start.battle
	push_error("Kind %d, %d opponents: expected %s, got %s" % [
		battle.kind, battle.creatures.sanctuary.size(),
		refusal if refusal else "acceptance", result.get("problem", "acceptance"),
	])
