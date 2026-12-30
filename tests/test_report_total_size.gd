extends SceneTree
## The limit of the whole report counts UTF-8 bytes, not characters, and every byte of the
## text, the whitespace between its parts too.

const LIMIT := 2097152
const REFUSAL := {"problem": "The report is refused: it is larger than 2097152 bytes."}
## One, two, three and four bytes a letter in UTF-8.
const WORDS := "a é 木 🌱"

var failures := 0


func _init() -> void:
	var save := SaveData.new()
	save.region = ExplorationWorld.REGION_ID
	save.party = [CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Ampust")]
	var report := ReportFormat.make({
		"id": "a".repeat(32),
		"words": WORDS,
		"system": "linux",
		"window": {"width": 640, "height": 480, "touch": false, "last_input": "keys"},
		"place": {"region": "", "position": [0, 0], "screen": "world"},
		"start": {"tick": 0, "save": save.encode()},
		"now": {"save": save.encode()},
		"log": ["é木🌱"],
	})
	_expect(ReportFormat.MOST_BYTES == LIMIT, "the limit is 2 MiB")
	var text := JSON.stringify(report)
	_expect(ReportFormat.check(text).get("report", {}).get("words") == WORDS, "the report without padding")

	# Words, log and picture stay far below their own limits: only the whitespace grows.
	var space := " ".repeat(LIMIT - _bytes(text))
	var padded := {
		"before": space + text,
		"inside": "{" + space + text.substr(1),
		"after": text + space,
	}
	for where: String in padded:
		var exact: String = padded[where]
		_expect(_bytes(exact) == LIMIT, "%s: exactly the limit" % where)
		_expect(ReportFormat.check(exact).get("report", {}).get("words") == WORDS, "%s: the limit is accepted" % where)

		var over := exact + "\n"
		_expect(_bytes(over) == LIMIT + 1 and over.length() < LIMIT, "%s: one byte over, in fewer characters" % where)
		_expect(ReportFormat.check(over) == REFUSAL, "%s: one more space is refused" % where)

		# As many characters as the accepted text, and one byte more.
		var wider := exact.replace(WORDS, WORDS.replace("a", "é"))
		_expect(_bytes(wider) == LIMIT + 1 and wider.length() == exact.length(), "%s: one byte over, in as many characters" % where)
		_expect(ReportFormat.check(wider) == REFUSAL, "%s: a wider letter is refused" % where)
	print("Report total size failures: %d" % failures)
	quit(1 if failures else 0)


func _bytes(text: String) -> int:
	return text.to_utf8_buffer().size()


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
