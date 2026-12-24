extends WorldFeature
## Who lives and works at the farms. What they say changes with the water and with who
## travels along.

const REACH := 62.0
const WATER := "water"
## By the picture of the person: the name over the words, the place in source pixels from
## the corner of the farms, and the words. Those for a decision replace the last line.
const PEOPLE: Dictionary[String, Dictionary] = {
	"farmer": {
		"name": "Farmer", "feet": Vector2(856, 238),
		"lines": [
			"You came by the road? Good. Whoever is tired may sleep in the hay. That was always so here.",
			"There is an old path under my barley. I knew it when I sowed. We were three more at the table that year.",
		],
		WATER: {
			WaterDecision.UNDECIDED: "The ditch has a hand of water left in it. And the mill up the road grinds when the wind likes, not when we do.",
			WaterDecision.TOWN: "Brassleaf grinds again, so the barley is worth the drive. My ditch is as low as ever, though.",
			WaterDecision.POOL: "They hoped for the mill in Brassleaf. But there are frogs in the ditch again, and I slept badly and was glad.",
		},
	},
	"farmhand": {
		"name": "Farmhand", "feet": Vector2(1040, 262),
		"lines": [
			"See the bird on the plough? It is not hurt. It only wants you to follow it. Stand still, and it forgets to pretend.",
			"I count the sheep at dusk. There is always one too many, and nobody will say which.",
		],
	},
	"orchardist": {
		"name": "Orchard keeper", "feet": Vector2(236, 668),
		"lines": [
			"We leave the last row of apples lying. My grandmother did, and hers. It was for the ones with antlers.",
			"Since the line was built they come as far as the bank and turn round. I still leave the apples.",
		],
	},
}
## Once it travels along, the farmhand misses it.
const BIRD_GONE: PackedStringArray = [
	"So the bird went with you. The plough is quiet now. I had got used to being led about.",
	"I count the sheep at dusk. There is always one too many, and nobody will say which.",
]


func setup() -> void:
	y_sort_enabled = true
	for id in PEOPLE:
		WorldArt.person(self, id, FarmsLayout.at(PEOPLE[id].feet)).name = id.to_pascal_case()


func mark_over(player_position: Vector2) -> Vector2:
	for id in PEOPLE:
		var feet := FarmsLayout.at(PEOPLE[id].feet)
		if player_position.distance_to(feet) <= REACH:
			return WorldArt.over_person(feet)
	return NOBODY


func interact(player_position: Vector2) -> bool:
	for id in PEOPLE:
		var feet := FarmsLayout.at(PEOPLE[id].feet)
		if player_position.distance_to(feet) <= REACH:
			(get_node(id.to_pascal_case()) as AnimatedSprite2D).play("idle_" + _towards(player_position - feet))
			dialogue.say(PEOPLE[id].name, lines_of(id))
			return true
	return false


func lines_of(id: String) -> PackedStringArray:
	if id == "farmhand" and session.world_state.get_fact(&"befriended_galewit"):
		return BIRD_GONE
	var lines := PackedStringArray(PEOPLE[id].lines)
	if PEOPLE[id].has(WATER):
		lines.append(PEOPLE[id][WATER][WaterDecision.made(session.world_state)])
	return lines


static func _towards(way: Vector2) -> String:
	if absf(way.x) > absf(way.y):
		return "right" if way.x > 0.0 else "left"
	return "down" if way.y > 0.0 else "up"
