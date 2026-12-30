extends SceneTree
## The area limit of a picture, apart from its byte limit and the limit of each side.
## Every large picture here is only a header of 33 bytes, and none is ever unpacked.

const SIDE := 4096
const LONG := ReportFormat.LARGEST_WINDOW
const SHORT := ReportFormat.MOST_PICTURE_PIXELS / LONG
const BYTE_REFUSAL := "The report is refused: its picture is larger than 1048576 bytes."

var failures := 0
var report: Dictionary


func _init() -> void:
	var save := SaveData.new()
	save.region = ExplorationWorld.REGION_ID
	save.party = [CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5, "Ampust")]
	report = ReportFormat.make({
		"id": "a".repeat(32),
		"system": "linux",
		"window": {"width": 640, "height": 480, "touch": false, "last_input": "keys"},
		"place": {"region": "", "position": [0, 0], "screen": "world"},
		"start": {"tick": 0, "save": save.encode()},
		"now": {"save": save.encode()},
	})

	# A whole tiny picture is taken, and it alone is unpacked.
	var tiny := Image.create(2, 1, false, Image.FORMAT_RGBA8).save_png_to_buffer()
	_expect(_problem(tiny).is_empty(), "a tiny picture is taken")
	var unpacked := ReportFormat.picture_of(report)
	_expect(unpacked != null and unpacked.get_size() == Vector2i(2, 1), "the tiny picture unpacks to its size")
	_expect(_header(2, 1).slice(0, 24) == tiny.slice(0, 24), "a made header begins as a real one")

	# At the limit, and one pixel below it with one side longer than the square's.
	_expect(SIDE * SIDE == ReportFormat.MOST_PICTURE_PIXELS and LONG * SHORT == ReportFormat.MOST_PICTURE_PIXELS, "the sizes lie at the limit")
	for size: Vector2i in [Vector2i(SIDE, SIDE), Vector2i(LONG, SHORT), Vector2i(SIDE + 1, SIDE - 1)]:
		for turned: Vector2i in [size, Vector2i(size.y, size.x)]:
			_expect(_problem(_header(turned.x, turned.y)).is_empty(), "%s is taken" % turned)

	# Just above it, though each side is allowed.
	for size: Vector2i in [Vector2i(SIDE + 1, SIDE), Vector2i(LONG, SHORT + 1)]:
		for turned: Vector2i in [size, Vector2i(size.y, size.x)]:
			_expect(_problem(_header(turned.x, turned.y)) == _area_refusal(turned), "%s is refused for its area" % turned)

	# No side may be zero, though the area then is.
	for size: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, 0)]:
		_expect(_problem(_header(size.x, size.y)).contains("its picture is %dx%d," % [size.x, size.y]), "%s is refused for its size" % size)

	# The two limits do not stand in for each other.
	var small_area := _header(1, 1)
	small_area.resize(ReportFormat.MOST_PICTURE_BYTES + 1)
	_expect(_problem(small_area) == BYTE_REFUSAL, "one pixel in too many bytes is refused for its bytes")
	var large_area := _header(SIDE + 1, SIDE)
	large_area.resize(ReportFormat.MOST_PICTURE_BYTES)
	_expect(_problem(large_area) == _area_refusal(Vector2i(SIDE + 1, SIDE)), "too many pixels in allowed bytes are refused for their area")

	print("Report picture area failures: %d" % failures)
	quit(1 if failures else 0)


## Why the report with this picture is refused, or nothing.
func _problem(png: PackedByteArray) -> String:
	report.picture = Marshalls.raw_to_base64(png)
	return ReportFormat.check(JSON.stringify(report)).get("problem", "")


func _area_refusal(size: Vector2i) -> String:
	return "The report is refused: its picture is %dx%d, larger than 16777216 pixels unpacked." % [size.x, size.y]


## The signature and the header of a PNG of that size, and nothing else.
func _header(width: int, height: int) -> PackedByteArray:
	var bytes := PackedByteArray([137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13])
	bytes.append_array("IHDR".to_ascii_buffer())
	for side: int in [width, height]:
		for shift: int in [24, 16, 8, 0]:
			bytes.append((side >> shift) & 0xff)
	bytes.append_array(PackedByteArray([8, 6, 0, 0, 0, 0, 0, 0, 0]))
	return bytes


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
