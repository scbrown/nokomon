class_name MakingRoom
extends RefCounted
## Nobody is hidden by the player in a talk: whoever stood too close steps back when it
## begins, by the shortest way that is open. This only finds the place.

## Everybody who stands about and talks. Creatures are in SeeThrough.SEEN.
const PEOPLE := &"people"
## So much of somebody's picture may be behind the player: the boots, but no more. Of
## somebody large it is counted as if they had the size of the player.
const COVERED_AT_MOST := 0.1
## The longest way back, and between two places that are looked at.
const FARTHEST := 72.0
const STEP := 3.0
const DIRECTIONS := 16


## Where the player should stand while somebody talks. It is where they are when they hide
## nobody there, or when there is no better place.
static func place_for(player: PlayerController) -> Vector2:
	var bodies: Array[Array] = []
	var near := Rect2(player.position, Vector2.ZERO).grow(3 * FARTHEST)
	for group: StringName in [PEOPLE, SeeThrough.SEEN]:
		for who: Node2D in player.get_tree().get_nodes_in_group(group):
			if who != player and near.has_point(who.global_position) and who.is_visible_in_tree() and who.self_modulate.a > 0.0:
				bodies.append([who.global_position.y, SeeThrough._body_of(who)])
	var from := player.position
	var best := from
	var least := most_covered(from, bodies)
	if least <= COVERED_AT_MOST:
		return from
	var open: Array[Vector2] = []
	for index in DIRECTIONS:
		# Straight down first, away from whoever is hidden.
		open.append(Vector2.DOWN.rotated(TAU * index / DIRECTIONS))
	for distance in range(1, int(FARTHEST / STEP) + 1):
		for direction: Vector2 in open.duplicate():
			var place := from + direction * distance * STEP
			var before := place - direction * STEP
			if not player.limit_step(before, place).is_equal_approx(place):
				open.erase(direction)
				continue
			var covered := most_covered(place, bodies)
			if covered <= COVERED_AT_MOST:
				return place
			if covered < least:
				least = covered
				best = place
	return best


## How much of the one who is hidden most is behind a player who stands here.
static func most_covered(place: Vector2, bodies: Array[Array]) -> float:
	var own := PlayerController.BODY
	var player := Rect2(place + own.position * ExplorationWorld.PIXEL, own.size * ExplorationWorld.PIXEL)
	var most := 0.0
	for body in bodies:
		if body[0] < place.y:
			var other: Rect2 = body[1]
			most = maxf(most, player.intersection(other).get_area() / minf(other.get_area(), player.get_area()))
	return most
