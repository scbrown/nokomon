extends WorldFeature
## The sanctuary beside the clinic, where Fernwood begins: a fenced piece of
## forest floor. Friends for whom the party has no room live here.

## The upper left corner, in world units.
const ORIGIN := Vector2(776, 560)
const TILES := preload("res://assets/gen/clinic_tiles.png")
const TILE := 32
const STEP := TILE * ExplorationWorld.PIXEL
## By row and column, as places on the sheet that art/pxl/world/clinic.pxl explains.
const GROUND := [
	[Vector2i(0, 3), Vector2i(2, 3), Vector2i(0, 3)],
	[Vector2i(1, 3), Vector2i(0, 3), Vector2i(2, 3)],
	[Vector2i(0, 3), Vector2i(0, 3), Vector2i(1, 3)],
]
const FENCE := {
	Vector2i(0, 0): Vector2i(3, 4), Vector2i(1, 0): Vector2i(0, 4), Vector2i(2, 0): Vector2i(4, 4),
	Vector2i(0, 1): Vector2i(1, 4), Vector2i(2, 1): Vector2i(2, 4),
	Vector2i(0, 2): Vector2i(5, 4), Vector2i(1, 2): Vector2i(7, 4), Vector2i(2, 2): Vector2i(6, 4),
}
const TROUGH := Vector2(174, 120)
const GATE := Vector2(144, 288)
const REACH := 84.0
## The player walks around the fence; only the friends are inside.
const FENCED := Rect2(30, 69, 231, 222)
## Where friends stand, by their feet. There is room to see this many at once.
const PLACES: Array[Vector2] = [Vector2(81, 138), Vector2(165, 171), Vector2(102, 237), Vector2(195, 240)]
## World units that a friend may take, so that the owner's large sprites fit too.
const LONGEST := 150.0

var _friends: Array[VisibleCreature] = []


func setup() -> void:
	position = ORIGIN
	y_sort_enabled = true
	var ground := Node2D.new()
	add_child(ground)
	for row in GROUND.size():
		for column in GROUND[row].size():
			WorldArt.lay(ground, _tile(GROUND[row][column]), Vector2(column, row) * STEP)
	for place: Vector2i in FENCE:
		WorldArt.stand(self, _tile(FENCE[place]), (Vector2(place) + Vector2(0.5, 1)) * STEP)
	WorldArt.stand(self, WorldArt.generated("sanctuary_trough"), TROUGH)
	session.friends_changed.connect(_show_friends)
	_show_friends()


func interact(player_position: Vector2) -> bool:
	if player_position.distance_to(position + GATE) > REACH:
		return false
	world.sanctuary_requested.emit()
	return true


func blocks(position_value: Vector2) -> bool:
	return FENCED.has_point(position_value - position)


func _show_friends() -> void:
	for friend in _friends:
		friend.queue_free()
	_friends.clear()
	for index in mini(session.sanctuary.size(), PLACES.size()):
		var creature := session.sanctuary[index]
		# Only to look at: it never notices the player, so it starts no encounter.
		var friend := VisibleCreature.new()
		friend.monitoring = false
		friend.creature_name = creature.definition.species_name
		friend.creature_texture = creature.definition.battle_texture
		friend.cosmetics = creature.cosmetics.duplicate()
		friend.scale = Vector2.ONE / ceilf(_longest_side(friend) / LONGEST)
		friend.position = PLACES[index] - Vector2(0, VisibleCreature.GROUND) * friend.scale
		add_child(friend)
		_friends.append(friend)


func _longest_side(friend: VisibleCreature) -> float:
	var drawn := friend.creature_texture.get_image().get_used_rect().size
	var pixel := friend.texture_rect().size.y / friend.creature_texture.get_height()
	return maxi(drawn.x, drawn.y) * pixel


func _tile(place: Vector2i) -> AtlasTexture:
	var tile := AtlasTexture.new()
	tile.atlas = TILES
	tile.region = Rect2(place * TILE, Vector2(TILE, TILE))
	return tile
