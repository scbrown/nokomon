extends SceneTree
## What a commit file holds never makes a report the importer refuses: the reader gives a
## full lowercase hash or nothing.

const HASH := "0123456789abcdef0123456789abcdef01234567"
const REFUSAL := {"problem": "The report is refused: its commit is not empty or a full hash."}
## The contents of a commit file, and the commit a report then carries.
const CONTENTS: Dictionary[String, String] = {
	HASH: HASH,
	HASH + "\n": HASH,
	" \t" + HASH + " \r\n\n": HASH,
	"0123456789ABCDEF0123456789ABCDEF01234567": HASH,
	"0123456789abcdef0123456789ABCDEF01234567\n": HASH,
	"": "",
	" \t\r\n": "",
	"0123456789abcdef0123456789abcdef0123456": "",
	"0123456789abcdef0123456789abcdef012345678": "",
	"0123456789abcdef0123456789abcdef0123456g": "",
	"0x23456789abcdef0123456789abcdef01234567": "",
	# Godot takes a sign for part of a hex number.
	"-123456789abcdef0123456789abcdef01234567": "",
	"+123456789abcdef0123456789abcdef01234567": "",
	"0123456789abcdef0123 456789abcdef0123456": "",
	HASH + "\n" + HASH: "",
	"fatal: not a git repository": "",
}

var failures := 0


func _init() -> void:
	var save := SaveData.new()
	save.region = ExplorationWorld.REGION_ID
	save.party = [CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Ampust")]
	var parts := {
		"id": "a".repeat(32),
		"system": "linux",
		"window": {"width": 640, "height": 480, "touch": false, "last_input": "keys"},
		"place": {"region": "", "position": [0, 0], "screen": "world"},
		"start": {"tick": 0, "save": save.encode()},
		"now": {"save": save.encode()},
	}
	for contents: String in CONTENTS:
		var label := contents.c_escape()
		parts.commit = BugReporter._hash_or_empty(contents)
		_expect(parts.commit == CONTENTS[contents], "the commit read from \"%s\" is \"%s\"" % [label, parts.commit])
		var checked := ReportFormat.check(JSON.stringify(ReportFormat.make(parts)))
		_expect(checked.get("report", {}).get("game", {}).get("commit") == CONTENTS[contents], "the report with the commit read from \"%s\": %s" % [label, checked.get("problem", "")])

	# The importer itself stays strict.
	for commit: String in [HASH.to_upper(), HASH + "\n", "-" + HASH.substr(1), HASH.left(39)]:
		parts.commit = commit
		_expect(ReportFormat.check(JSON.stringify(ReportFormat.make(parts))) == REFUSAL, "an imported commit \"%s\" is refused" % commit.c_escape())
	print("Report commit failures: %d" % failures)
	quit(1 if failures else 0)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
