class_name WorldClock
extends RefCounted
## What time it is and whether it rains. Only rules: no nodes, no input, no timers.
## Somebody calls advance() while the player may walk; menus, talks and battles take
## no time. The weather follows from the day and the time alone, so the two facts
## that a save keeps are enough for both.

## Another part of the day has begun, or it has begun or stopped raining.
signal turned

enum Part { MORNING, EVENING, NIGHT }

const DAY_FACT := &"clock_day"
const SECONDS_FACT := &"clock_seconds"

## Seconds of walking about. The morning goes on until the evening.
const LENGTHS: Dictionary[Part, float] = {Part.MORNING: 360.0, Part.EVENING: 180.0, Part.NIGHT: 240.0}
const DAY_SECONDS := 780.0
## The same as start_of(), for part(), which everybody asks in every frame.
const EVENING_STARTS: float = LENGTHS[Part.MORNING]
const NIGHT_STARTS: float = LENGTHS[Part.MORNING] + LENGTHS[Part.EVENING]
## One shower each day, from and until; after the last of these days it goes on with
## the first. So everybody who comes out in the rain comes out every day, and in four
## days it has rained in the morning, in the evening and at night.
const SHOWERS: Array[Vector2] = [Vector2(390, 530), Vector2(100, 250), Vector2(560, 710), Vector2(250, 400)]
## A shower begins and ends gently.
const SHOWER_RISE := 6.0
## After its beginning and before its end it only drips for so long, and then the rain
## grows strong or light again within the other time.
const LIGHT_RAIN_SECONDS := 22.0
const STRONG_RISE := 14.0
## When the sounds of the day go and those of the night come, and the other way round.
const NIGHT_RISE := Vector2(500, 560)
const NIGHT_FALL := Vector2(735, 775)
## Puddles take so long to fill and to dry.
const FILL_SECONDS := 20.0
const DRY_SECONDS := 50.0

## The color of the light through the day. What lies in it is multiplied by it.
const LIGHT: Array[Array] = [
	[0.0, Color(1.0, 0.91, 0.82)],
	[50.0, Color(1.0, 1.0, 1.0)],
	[330.0, Color(1.0, 1.0, 1.0)],
	[390.0, Color(1.0, 0.89, 0.75)],
	[480.0, Color(0.94, 0.77, 0.7)],
	[540.0, Color(0.7, 0.62, 0.74)],
	[580.0, Color(0.54, 0.54, 0.76)],
	[740.0, Color(0.54, 0.54, 0.76)],
	[780.0, Color(1.0, 0.91, 0.82)],
]
## Rain clouds take this much of the full daylight, and less when there is less to take.
const CLOUDS := Color(0.78, 0.86, 0.92)

## Counted from 1.
var day := 1
## Since the morning began.
var seconds := 0.0


## A save from before there was time begins on the first morning.
static func from_facts(facts: WorldState) -> WorldClock:
	var clock := WorldClock.new()
	var saved_day: Variant = facts.get_fact(DAY_FACT, 1)
	var saved_seconds: Variant = facts.get_fact(SECONDS_FACT, 0)
	if saved_day is int:
		clock.day = maxi(1, saved_day)
	if saved_seconds is int:
		clock.seconds = clampf(saved_seconds, 0.0, DAY_SECONDS - 1.0)
	return clock


func write_facts(facts: WorldState) -> void:
	facts.set_fact(DAY_FACT, day)
	facts.set_fact(SECONDS_FACT, int(seconds))


func advance(delta: float) -> void:
	var before := [part(), is_raining()]
	seconds += delta
	while seconds >= DAY_SECONDS:
		seconds -= DAY_SECONDS
		day += 1
	if before != [part(), is_raining()]:
		turned.emit()


## Go on to the next time that this part of the day begins, never back.
func sleep_until(wanted: Part) -> void:
	var start := start_of(wanted)
	if seconds >= start:
		day += 1
	seconds = start
	turned.emit()


static func start_of(wanted: Part) -> float:
	var start := 0.0
	for earlier: Part in LENGTHS:
		if earlier == wanted:
			break
		start += LENGTHS[earlier]
	return start


func part() -> Part:
	if seconds >= NIGHT_STARTS:
		return Part.NIGHT
	return Part.EVENING if seconds >= EVENING_STARTS else Part.MORNING


func is_night() -> bool:
	return part() == Part.NIGHT


## Lamps burn from the evening until the morning.
func is_lamp_time() -> bool:
	return part() != Part.MORNING


func shower() -> Vector2:
	return SHOWERS[(day - 1) % SHOWERS.size()]


func is_raining() -> bool:
	return seconds >= shower().x and seconds < shower().y


## How hard it rains, from 0 to 1.
func rain() -> float:
	return clampf(minf(seconds - shower().x, shower().y - seconds) / SHOWER_RISE, 0.0, 1.0)


## How much of it is strong rain, from 0 to 1. A shower begins and ends with light rain.
func downpour() -> float:
	var inside := minf(seconds - shower().x, shower().y - seconds)
	return clampf((inside - LIGHT_RAIN_SECONDS) / STRONG_RISE, 0.0, 1.0)


## How much of the night there is, from 0 to 1. It comes at the end of the evening and
## goes before the morning, as the light does.
func night() -> float:
	return minf(
		clampf(inverse_lerp(NIGHT_RISE.x, NIGHT_RISE.y, seconds), 0.0, 1.0),
		clampf(inverse_lerp(NIGHT_FALL.y, NIGHT_FALL.x, seconds), 0.0, 1.0)
	)


## How full the puddles are, from 0 to 1. They stay for a while after the rain.
func wetness() -> float:
	if seconds < shower().y:
		return clampf((seconds - shower().x) / FILL_SECONDS, 0.0, 1.0)
	return clampf(1.0 - (seconds - shower().y) / DRY_SECONDS, 0.0, 1.0)


func light() -> Color:
	var result: Color = LIGHT[-1][1]
	for index in range(1, LIGHT.size()):
		if seconds < LIGHT[index][0]:
			var from: float = LIGHT[index - 1][0]
			var way: float = (seconds - from) / (LIGHT[index][0] - from)
			result = (LIGHT[index - 1][1] as Color).lerp(LIGHT[index][1], way)
			break
	return result * Color.WHITE.lerp(CLOUDS, rain() * result.g)
