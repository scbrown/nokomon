extends SceneTree
## The report window opens clean after an answer: whatever a blocked or unsent report left
## there, the next one says exactly what goes along and offers the right buttons. Only the
## window is made here; nothing can send or save a report.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const WORDS := "Old fixture words"
const REPLY := "Old fixture reply"
const OUTCOMES: Array[ReportSending.Outcome] = [ReportSending.Outcome.BLOCKED, ReportSending.Outcome.UNSENT]

var failures := 0
var _form: ReportForm
var _requests: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	Prompts.device = Prompts.Device.KEYS
	_form = ReportForm.new()
	root.add_child(_form)
	_form.send_requested.connect(func(_words: String) -> void: _requests.append("send"))
	_form.send_without_words_requested.connect(func() -> void: _requests.append("send without words"))
	_form.save_requested.connect(func(_words: String) -> void: _requests.append("save"))
	await _settle()
	# Closing at once leaves the fitting of the reply still to come when the window opens again.
	for settled: bool in [true, false]:
		for outcome in OUTCOMES:
			for can_send: bool in [true, false]:
				for has_picture: bool in [true, false]:
					await _test_reopen(outcome, can_send, has_picture, settled)
	_expect(_requests.is_empty(), "nothing is sent or saved: %s" % [_requests])
	_form.free()
	print("report form reset: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_reopen(outcome: ReportSending.Outcome, can_send: bool, has_picture: bool, settled: bool) -> void:
	var label := "%s, send %s, picture %s, settled %s" % [ReportSending.Outcome.keys()[outcome], can_send, has_picture, settled]
	# The first report has the other Send and the other picture, so that both must change.
	_form.open(not can_send, not has_picture)
	_form.field.text = WORDS
	# As while a report is on its way, so that nobody sends it twice.
	_form.send_button.disabled = true
	_form.without_words_button.disabled = true
	_form.show_answer(outcome, REPLY)
	if settled:
		await _settle()
	var blocked := outcome == ReportSending.Outcome.BLOCKED
	_expect(_form.reply.is_visible_in_tree() == blocked, label + ": only a blocked report shows a reply")
	_expect(_form.status.text == (ReportSending.BLOCKED_TELL if blocked else ReportSending.NO_SPACE), label + ": the answer is told")
	_expect((_form.without_words_button if blocked else _form.save_button).has_focus(), label + ": the answer's button has the focus")
	_form.close()
	_expect(not _form.visible, label + ": closed")
	if settled:
		await _settle()

	_form.open(can_send, has_picture)
	await _settle()
	var along := ReportForm.GOES_ALONG if has_picture else ReportForm.WITHOUT_PICTURE
	var expected: Array[String] = [ReportForm.TITLE, along, ReportForm.HINT]
	var shown := _shown_texts()
	_expect(shown == expected, label + ": only the title, what goes along and the hint are shown: %s" % [shown])
	_expect(_form.field.is_visible_in_tree() and _form.field.editable and _form.field.text.is_empty(), label + ": an empty field")
	_expect(_form.send_button.is_visible_in_tree() == can_send and not _form.send_button.disabled, label + ": Send")
	_expect(_form.save_button.is_visible_in_tree() and not _form.save_button.disabled, label + ": Save")
	_expect(not _form.without_words_button.is_visible_in_tree(), label + ": no Send without the Words")
	_expect(_form.back_button.is_visible_in_tree() and not _form.back_button.disabled, label + ": Back")
	_expect(root.gui_get_focus_owner() == _form.field, label + ": the keyboard writes in the field")
	_form.close()
	await _settle()


## What the labels of the window say, from the top; an empty one shows nothing.
func _shown_texts() -> Array[String]:
	var texts: Array[String] = []
	for label: Label in _form.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and not label.text.is_empty():
			texts.append(label.text)
	return texts


func _settle() -> void:
	for frame in 4:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
