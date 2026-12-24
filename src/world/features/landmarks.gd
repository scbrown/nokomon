extends WorldFeature
## Places of the farms that are worth finding. Whoever looks at one closely for the first
## time hears it, and may find something there. A guide leads to them only at the very end,
## see StoryGuide.

const REACH := 66.0
const STONE_HEIGHT := 36
## Each has one of FarmsLayout.LANDMARKS, so a save knows it. Places are in source pixels from the
## corner of the farms. `reach` may be larger than usual, in world units. The mark hangs `mark`
## source pixels over the place: over the door of the mill, and in the crack of the oak.
const PLACES: Array[Dictionary] = [
	{
		"fact": &"landmark_mill", "name": "The windmill", "place": Vector2(110, 276), "reach": 84.0, "mark": 44,
		"lines": [
			"The door is on the latch. From the top step you can see all of it: the road, the line, the orchard wall.",
			"A paler strip runs through the grass from the north, as wide as a cart. It meets the railway and stops.",
			"It goes on behind the bank as if nothing had happened, through the hedge and under the barley.",
		],
		"again": "The sails creak round. From up here the old path is quite plain.",
	},
	{
		"fact": &"landmark_old_path", "name": "The old path", "place": Vector2(534, 356), "reach": 78.0, "mark": STONE_HEIGHT,
		"lines": [
			"Antlers are cut into the stone, each year's a little higher than the last. The newest are three summers old.",
			"The ground before the bank is trodden to mud. Hooves come up to it, turn, and go back the way they came.",
		],
		"again": "Antlers, one pair above the other. There is still room on the stone.",
	},
	{
		"fact": &"landmark_split_oak", "name": "The split oak", "place": Vector2(822, 640), "reach": 100.0, "mark": 40,
		"lines": [
			"Lightning went down the middle of this oak and left half of it alive. Bees have moved into the crack.",
			"They have dropped more than they need. You pick two honeyed seeds out of the grass.",
		],
		"item": &"honeyed_seed", "count": 2,
		"again": "The bees come and go. On the bare side the bark is still warm.",
	},
	{
		"fact": &"landmark_ring", "name": "The mushroom ring", "place": Vector2(1136, 664), "reach": 150.0, "mark": 32,
		"lines": [
			"A ring of mushrooms, nearly round. Inside it the grass is pressed flat, as if a flock had slept there.",
			"One of them glows a little when your shadow falls on it. You take a pinch of its spores along.",
		],
		"item": &"ghostcap_spores", "count": 2,
		"again": "You count the mushrooms. Then you count them again and get one more.",
	},
]
const FULL := "Your satchel has no room for it now. It will not run away."
## The other stones of the old path only have something to read.
const STONES: Dictionary[Vector2, String] = {
	Vector2(520, 60): "A spiral, cut deep and worn shallow again. Whoever goes around it comes out where they went in.",
	Vector2(446, 226): "Three kinds of tracks climb the stone, one above the other: hoof, paw and a very small boot.",
	Vector2(444, 748): "A spiral like the one in the north, but this one turns the other way.",
	Vector2(560, 778): "Hoof, paw and boot. Somebody has laid a fresh apple on top.",
}


func mark_over(player_position: Vector2) -> Vector2:
	for place in PLACES:
		if player_position.distance_to(FarmsLayout.at(place.place)) <= place.reach:
			var creature := world._wild.who_answers(player_position)
			if creature != null and session.world_state.get_fact(place.fact):
				return creature.mark_place()
			return WorldArt.over_height(FarmsLayout.at(place.place), place.mark)
	for stone in STONES:
		if player_position.distance_to(FarmsLayout.at(stone)) <= REACH:
			return WorldArt.over_height(FarmsLayout.at(stone), STONE_HEIGHT)
	return NOBODY


func interact(player_position: Vector2) -> bool:
	for place in PLACES:
		if player_position.distance_to(FarmsLayout.at(place.place)) <= place.reach:
			# Somebody may live here, and is meant once the place itself is known.
			if not session.world_state.get_fact(place.fact) or not world._wild.try_interact(player_position):
				_look_at(place)
			return true
	for stone in STONES:
		if player_position.distance_to(FarmsLayout.at(stone)) <= REACH:
			dialogue.say("The stone", [STONES[stone]])
			return true
	return false


func _look_at(place: Dictionary) -> void:
	if session.world_state.get_fact(place.fact):
		dialogue.say(place.name, [place.again])
		return
	if place.has("item") and session.inventory.add_item(ContentCatalog.item(place.item), place.count) == 0:
		dialogue.say(place.name, [place.lines[0], FULL])
		return
	# Before the words, so that closing the game in the middle loses nothing.
	session.world_state.set_fact(place.fact, true)
	session.save()
	dialogue.say(place.name, place.lines)
