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
## What is different at a place once the old path is decided: the words of the first look
## from the second on, and what is said later.
const AFTER: Dictionary[StringName, Dictionary] = {
	&"landmark_mill": {
		PathDecision.THROUGH: [["A pale strip runs through the grass from the north, as wide as a cart, and through an arch in the bank.", "It goes on through the stubble as if nothing had ever happened."], "The sails creak round. From up here one could think that the arch had always been there."],
		PathDecision.AROUND: [["A pale strip runs through the grass from the north. It is going green.", "A row of cloth on stakes leads away from it, past this door and up to the hill road."], "The sails creak round. The cloth on the stakes below moves with them."],
		PathDecision.LANE: [["A pale strip runs through the grass from the north, as wide as a cart, and through an arch in the bank.", "It goes on between two narrow fields, straight as a rope."], "The sails creak round. From up here the lane looks like a seam."],
	},
	&"landmark_old_path": {
		PathDecision.THROUGH: [["Above the last pair there is a new one, cut with a careful hand. The moss has not begun on it yet."], "Antlers, one pair above the other. The topmost is new."],
		PathDecision.AROUND: [["Grass comes up in the old prints. Nobody will need the room that is left on the stone."], "Antlers, one pair above the other. There is still room on the stone, and nobody to fill it."],
		PathDecision.LANE: [["Above the last pair there is a new one, and beside it, much smaller, an apple."], "Antlers, one pair above the other. Beside the topmost somebody has cut an apple."],
	},
}
const FULL := "Your satchel has no room for it now. It will not run away."
## The other stones of the old path have something to read. At one of them the familiar has
## something to say as well.
const STONES: Dictionary[Vector2, String] = {
	Vector2(520, 60): "A spiral, cut deep and worn shallow again. Whoever goes around it comes out where they went in.",
	Vector2(446, 226): "Three kinds of tracks climb the stone, one above the other: hoof, paw and a very small boot.",
	Vector2(444, 748): "A spiral like the one in the north, but this one turns the other way.",
	Vector2(560, 778): "Hoof, paw and boot. Somebody has laid a fresh apple on top.",
}
const PAW_STONE := Vector2(446, 226)
const PAW_FITS := "{name} gets up on its hind legs and lays a paw on the paw in the stone. It fits, to the last claw."
## The familiar stands so far beside that stone, on the side away from the player.
const PAW_REACH := Vector2(39, 6)


func setup() -> void:
	marks_in = FarmsLayout.AREA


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
			_read(stone)
			return true
	return false


func _read(stone: Vector2) -> void:
	var lines: PackedStringArray = [STONES[stone]]
	var familiar := world.get_node("Familiar")
	if stone == PAW_STONE:
		var at := FarmsLayout.at(stone)
		var side := -1.0 if world.player.position.x > at.x else 1.0
		if familiar.send_to(self, at + PAW_REACH * Vector2(side, 1), "idle_left" if side > 0.0 else "idle_right"):
			lines.append(PAW_FITS.replace("{name}", session.familiar.called()))
	await dialogue.say("The stone", lines)
	familiar.call_back(self)


func _look_at(place: Dictionary) -> void:
	var words := words_for(place, PathDecision.made(session.world_state))
	if session.world_state.get_fact(place.fact):
		dialogue.say(place.name, [words[1]])
		return
	if place.has("item") and session.inventory.add_item(ContentCatalog.item(place.item), place.count) == 0:
		dialogue.say(place.name, [words[0][0], FULL])
		return
	# Before the words, so that closing the game in the middle loses nothing.
	session.world_state.set_fact(place.fact, true)
	session.save()
	dialogue.say(place.name, words[0])


## What is said the first time, and what later.
static func words_for(place: Dictionary, goes: String) -> Array:
	var after: Dictionary = AFTER.get(place.fact, {})
	if not after.has(goes):
		return [place.lines, place.again]
	return [[place.lines[0]] + after[goes][0], after[goes][1]]
