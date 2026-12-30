extends SceneTree
## A multibyte answer can fit in characters but exceed the UTF-8 byte limit.

var failures := 0


func _init() -> void:
	_check_boundary(201, '{"status":"received","note":"café été"}', ReportSending.Outcome.KEPT, "")
	_check_boundary(200, '{"status":"blocked","reply":"Déjà vu"}', ReportSending.Outcome.BLOCKED, "Déjà vu")

	print("Report answer bytes: %d failures" % failures)
	quit(1 if failures else 0)


func _check_boundary(status: int, body: String, outcome: int, reply: String) -> void:
	var limit := ReportSending.MOST_ANSWER_BYTES
	# JSON permits whitespace before the closing brace. One more space keeps it valid.
	var exact := body.insert(body.length() - 1, " ".repeat(limit - body.to_utf8_buffer().size()))
	var over := exact.insert(exact.length() - 1, " ")
	_expect(exact.to_utf8_buffer().size() == limit and exact.length() < limit, status, "at-limit fixture")
	_expect(over.to_utf8_buffer().size() == limit + 1 and over.length() < limit, status, "oversized fixture")
	_expect(JSON.parse_string(over) == JSON.parse_string(body), status, "padding preserves JSON")

	var accepted := ReportSending.answer(status, exact)
	_expect(accepted.outcome == outcome and accepted.reply == reply, status, "at limit")
	var oversized := ReportSending.answer(status, over)
	_expect(oversized.outcome == ReportSending.Outcome.WAITS and oversized.reply == "", status, "one byte over")
	var subsequent := ReportSending.answer(status, body)
	_expect(subsequent.outcome == outcome and subsequent.reply == reply, status, "after oversized answer")


func _expect(ok: bool, status: int, check: String) -> void:
	if not ok:
		failures += 1
		push_error("HTTP %d: %s" % [status, check])
