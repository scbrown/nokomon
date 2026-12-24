class_name CreatureSign
extends Node2D
## Shows over a creature's head what it is doing. A wandering creature has none.

const OUTLINE := Color("#172422")
const CREAM := Color("#f3e6bd")
const GOLD := Color("#ffd16a")
const GREEN := Color("#bdd28c")
const RED := Color("#d0532f")
const BLUE := Color("#5f9fb0")
const FLASH_SECONDS := 0.15

## One letter for each source pixel; # is drawn.
const PICTURES: Dictionary[CreatureBehavior.State, Array] = {
	# A question mark, a tune, a heart.
	CreatureBehavior.State.NOTICE: [CREAM, ".###.", "#...#", "...#.", "..#..", ".....", "..#.."],
	CreatureBehavior.State.APPROACH: [GREEN, "..####", "..#..#", "..#..#", "###.##", "###.##"],
	CreatureBehavior.State.WAIT: [RED, ".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."],
	# An open eye, drops of sweat, three quiet dots.
	CreatureBehavior.State.WATCH: [CREAM, "..###..", ".#...#.", "#..#..#", ".#...#.", "..###.."],
	CreatureBehavior.State.FLEE: [CREAM, ".#....#", "##...##", "##.#.##", "..##...", "..##..."],
	CreatureBehavior.State.SETTLED: [GREEN, "##.##.##", "##.##.##"],
	# Narrow eyes, one mark for the warning, three for the charge, a sleepy z.
	CreatureBehavior.State.STALK: [GOLD, "##....##", ".##..##.", "..#..#.."],
	CreatureBehavior.State.WARN: [RED, "###", "###", "###", "###", ".#.", "...", "###", "###"],
	CreatureBehavior.State.CHARGE: [RED, "##.##.##", "##.##.##", "##.##.##", "##.##.##", "........", "##.##.##"],
	CreatureBehavior.State.REST: [CREAM, "#####", "...#.", "..#..", ".#...", "#####"],
	# Asleep, and a drop of rain for whoever sits it out.
	CreatureBehavior.State.SLEEP: [CREAM, ".....####", ".......#.", "......#..", "###..####", "..#......", ".#.......", "###......"],
	CreatureBehavior.State.SHELTER: [BLUE, "..#..", "..#..", ".###.", "#####", "#####", ".###."],
}
## Instead of the heart, of somebody who has come to measure itself: a lowered head with
## two horns.
const CHALLENGE := [GOLD, "##.....##", "#..###..#", "#.#####.#", ".#######.", "...###...", "...###...", "....#...."]

var _state := CreatureBehavior.State.WANDER
var _flashes := false
var _wants_battle := false


func show_state(state: CreatureBehavior.State, seconds: float, wants_battle := false) -> void:
	_wants_battle = wants_battle
	if state == _state and state != CreatureBehavior.State.WARN:
		return
	var flashes := state == CreatureBehavior.State.WARN and fmod(seconds, 2 * FLASH_SECONDS) >= FLASH_SECONDS
	flashes = flashes and Settings.shaking_and_flashes
	if state != _state or flashes != _flashes:
		_state = state
		_flashes = flashes
		queue_redraw()


func is_shown() -> bool:
	return PICTURES.has(_state)


func picture() -> Array:
	return CHALLENGE if _wants_battle and _state == CreatureBehavior.State.WAIT else PICTURES[_state]


func _draw() -> void:
	if not is_shown():
		return
	var color: Color = GOLD if _flashes else picture()[0]
	var rows := picture().slice(1)
	# The lower edge of the picture is at this node's position.
	var corner := Vector2(-floorf(rows[0].length() / 2.0), -rows.size())
	for pass_index in 2:
		for y in rows.size():
			for x in rows[y].length():
				if rows[y][x] != "#":
					continue
				var pixel := Rect2(corner + Vector2(x, y), Vector2.ONE)
				if pass_index == 0:
					pixel = pixel.grow(1)
				draw_rect(
					Rect2(pixel.position * ExplorationWorld.PIXEL, pixel.size * ExplorationWorld.PIXEL),
					OUTLINE if pass_index == 0 else color
				)
