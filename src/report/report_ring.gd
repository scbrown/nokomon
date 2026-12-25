class_name ReportRing
extends RefCounted
## What the player pressed and what else changes the outcome, in a ring of a fixed size,
## so that it never grows however long somebody plays. The newest step pushes the oldest
## out once the ring is full.
##
## A step is a tick and a kind, then up to four words or numbers: see
## docs/book/src/making/bug-reports.md. The parts are kept in packed arrays, one for each,
## so a full ring is a few hundred kilobytes and adding a step allocates nothing.

## Enough for well over two minutes of the busiest hands: a stick and a key that change
## twenty times a second are 2400 steps in two minutes.
const CAPACITY := 8192
## How many words or numbers a step may carry after its tick and kind.
const PARTS := 4

var _ticks := PackedInt64Array()
var _kinds := PackedStringArray()
## The parts of every step, PARTS for each, as Variants would cost far more.
var _words := PackedStringArray()
var _numbers := PackedFloat64Array()
## Which parts of a step are numbers, one bit for each part.
var _is_number := PackedByteArray()
var _count := PackedByteArray()
## Where the next step goes, and how many there are.
var _next := 0
var _size := 0
## How many steps were pushed out since the ring was made.
var dropped := 0


func _init() -> void:
	_ticks.resize(CAPACITY)
	_kinds.resize(CAPACITY)
	_words.resize(CAPACITY * PARTS)
	_numbers.resize(CAPACITY * PARTS)
	_is_number.resize(CAPACITY)
	_count.resize(CAPACITY)


func size() -> int:
	return _size


## `parts` are Strings, StringNames, bools, ints or floats. A bool is kept as 0 or 1.
func add(tick: int, kind: String, parts: Array = []) -> void:
	if _size == CAPACITY:
		dropped += 1
	else:
		_size += 1
	var at := _next
	_next = (_next + 1) % CAPACITY
	_ticks[at] = tick
	_kinds[at] = kind
	var numbers := 0
	var count := mini(parts.size(), PARTS)
	for index in count:
		var part: Variant = parts[index]
		if part is String or part is StringName:
			_words[at * PARTS + index] = String(part)
		else:
			_numbers[at * PARTS + index] = float(part)
			numbers |= 1 << index
	_is_number[at] = numbers
	_count[at] = count


## The tick of the oldest step that is still kept, or -1.
func oldest_tick() -> int:
	return _ticks[_index(0)] if _size > 0 else -1


## Every kept step from `since` on, oldest first, as [tick, kind, parts...].
func steps_since(since: int) -> Array:
	var result := []
	for order in _size:
		var at := _index(order)
		if _ticks[at] < since:
			continue
		var step := [_ticks[at], _kinds[at]]
		for index in _count[at]:
			if _is_number[at] & (1 << index):
				var number := _numbers[at * PARTS + index]
				step.append(int(number) if number == floorf(number) and absf(number) < 1e15 else number)
			else:
				step.append(_words[at * PARTS + index])
		result.append(step)
	return result


func clear() -> void:
	_next = 0
	_size = 0
	dropped = 0


func _index(order: int) -> int:
	return (_next - _size + order + CAPACITY) % CAPACITY
