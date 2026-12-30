extends SceneTree
## Compare the packed ring with a plain queue as the same slots change shape.

const Ring := preload("res://src/report/report_ring.gd")

var failures := 0
var ring := Ring.new()
var kept: Array[Array] = []


func _init() -> void:
	for index in range(2 * Ring.CAPACITY + 1):
		var slot := index % Ring.CAPACITY
		# The last and first slots share a tick at each wrap.
		var tick := index - 1 if slot == 0 and index > 0 else index
		if index < Ring.CAPACITY:
			_add(tick, "first", ["left", index, 0.25, "right"])
		elif index < 2 * Ring.CAPACITY:
			_add(tick, "second", [-index, "up", "down", 1.5])
		else:
			_add(tick, "short", ["stop"])
		if slot == Ring.CAPACITY - 1 or (slot == 0 and index > 0):
			_check_window(index + 1, tick)

	ring.clear()
	kept.clear()
	_check_window(0, 0)
	_add(1, "empty", [])
	_add(2, "single", [7])
	_check_window(2, 2)

	print("Report ring wrap: %d failures" % failures)
	quit(1 if failures else 0)


func _add(tick: int, kind: String, parts: Array) -> void:
	ring.add(tick, kind, parts)
	if kept.size() == Ring.CAPACITY:
		kept.pop_front()
	kept.append([tick, kind] + parts)


func _check_window(written: int, newest: int) -> void:
	var oldest: int = kept[0][0] if not kept.is_empty() else -1
	_expect(ring.size() == kept.size(), "size", written)
	_expect(ring.dropped == written - kept.size(), "dropped", written)
	_expect(ring.oldest_tick() == oldest, "oldest tick", written)
	for since in [0, oldest, newest - 1, newest, newest + 1]:
		var expected := kept.filter(func(step: Array) -> bool: return step[0] >= since)
		_expect(ring.steps_since(since) == expected, "steps since %d" % since, written)


func _expect(ok: bool, what: String, written: int) -> void:
	if not ok:
		failures += 1
		push_error("Wrong %s after %d writes" % [what, written])
