extends SceneTree
## Evicting older input only breaks replay once the ring passes the start tick.

var failures := 0


func _init() -> void:
	# Keep the report autoload from sending queued reports on startup.
	BugReporter.is_replaying = true
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		push_error("Run this fixture with --headless")
		quit(1)
		return
	var reporter := BugReporter.current
	var ring := reporter.ring
	ring.clear()
	var original := {"kind": "load", "save": {}, "tick": 2, "battle": null}
	var expected := original.duplicate(true)
	reporter.start = original

	for tick in range(ReportRing.CAPACITY + 1):
		ring.add(tick, "move")
	_expect(ring.dropped == 1 and ring.oldest_tick() == 1, "overflow before start")
	_expect(reporter._take().start == expected, "earlier eviction leaves replay intact")

	ring.add(ReportRing.CAPACITY + 1, "move")
	_expect(ring.oldest_tick() == original.tick, "start is the oldest step")
	_expect(reporter._take().start == expected, "the start tick is inclusive")

	ring.add(ReportRing.CAPACITY + 2, "move")
	_expect(ring.oldest_tick() == original.tick + 1, "start was evicted")
	var marked := expected.merged({"steps_lost": true})
	var lost: Dictionary = reporter._take().start
	_expect(lost == marked, "evicted start marks the report")
	_expect(original == expected and reporter.start == expected, "taking a report preserves the start")

	var later := expected.duplicate(true)
	later.tick = 4
	reporter.start = later.duplicate(true)
	_expect(reporter._take().start == later, "a later intact replay has no loss marker")
	_expect(original == expected and lost == marked, "earlier start and report stay distinct")

	print("Report steps lost: %d failures" % failures)
	quit(1 if failures else 0)


func _expect(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)
