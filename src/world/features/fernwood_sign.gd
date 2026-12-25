extends WorldFeature
## The signpost where the path leaves Brassleaf. The scenery draws it and makes it solid;
## here it can be read. Corin waits right beside it and a Mossling lives there, so the key
## goes to whoever is nearest. Corin answers first, too, and this feature comes before his in
## the folder.

const POST := Vector2(1029, 444)
const REACH := 60.0
## The mark hangs so far above its foot.
const HEIGHT := 96.0 + WorldArt.MARK_GAP
const LINES: PackedStringArray = [
	"West: Brassleaf. The clinic is in the south of the town. Its door is never locked.",
	"East: Fernwood, the old pool, and behind it the Hollow.",
	"Somebody has added in chalk: \"Walk slowly. Take a treat along. You are a guest there.\"",
]


func answers_first() -> bool:
	return true


func mark_over(player_position: Vector2) -> Vector2:
	return POST - Vector2(0, HEIGHT) if _is_nearest(player_position) else NOBODY


func answers_from(_player_position: Vector2, _place: Vector2, _mark: Vector2) -> Vector2:
	return POST


func interact(player_position: Vector2) -> bool:
	if not _is_nearest(player_position):
		return false
	dialogue.say("Signpost", LINES)
	return true


func _is_nearest(player_position: Vector2) -> bool:
	var distance := player_position.distance_to(POST)
	if distance > REACH:
		return false
	var others: Array[Vector2] = [world.get_node("Rival")._corin.position]
	for creature in world._creatures:
		if creature._player_nearby and not creature.is_away:
			others.append(creature.feet())
	return not others.any(func(place: Vector2) -> bool: return place.distance_to(player_position) < distance)
