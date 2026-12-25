extends WorldFeature
## The milliner of Brassleaf, who makes things to wear from what others have let go, and
## the four materials for them, which lie where they belong. Millinery has the rules, this
## has the places and the words. No hint of the guide leads here.

const SPEAKER := "Milliner"
const FEET := Vector2(369, 879)
const TABLE := Vector2(423, 882)
const TABLE_BASE := Rect2(390, 855, 63, 27)
## On the wooden head, in source pixels of the picture of the table.
const ON_THE_HEAD := {&"head": Vector2(11, 4), &"neck": Vector2(11, 8)}
const REACH := 62.0
const FIND_REACH := 54.0

const INTRO: PackedStringArray = [
	"I trimmed hats for the summer visitors. They came on the 9:15 with a plain straw, and went home with a garden on it.",
	"Birds, too. Whole birds, that was the fashion, and I sewed them on. One spring the reeds were quiet, and I stopped.",
	"But my hands want work. Bring me something that nobody needs any more, and I will see what it can be.",
]
const OFFER := "What will you give the milliner?"
const KEEP := "Nothing for now"
const KEPT: PackedStringArray = ["Keep it, then. Things tell you when they are ready to be something else."]
const DONE: PackedStringArray = ["Four pieces, and not one feather on them. I wish I had begun like that."]
const WORN := "I saw %s go by with the %s. I looked twice, and I made it."
const WHO := "Who is it for? I like to know."
const SATCHEL := "You put the %s in your satchel."

## By piece: the word for its material in the choice, what the milliner says when they get
## it, while it waits for the morning, when it is done, and when its material is still out
## there. `short` when something from the satchel is missing.
const WORDS: Dictionary[StringName, Dictionary] = {
	&"railway_spectacles": {
		"offer": "The green glass",
		"begin": [
			"Doctor Wagstaff's Water of Life! Before we had a clinic, that was the clinic. It came by the crate.",
			"It was water, and a little mint. But the glass was honest. I will grind two lenses tonight. Come by in the morning.",
		],
		"busy": "The glass is still in the sand. You cannot hurry a lens. Come by in the morning.",
		"ready": "There. Look through them at the valley: all green, as it was before the dry summers. I had forgotten.",
		"hint": "Our medicine came by train once, in green bottles. Not every crate got farther than the end of the rails.",
	},
	&"marigold_wreath": {
		"offer": "The marigolds",
		"begin": [
			"Marsh marigolds! You left the roots, I hope? Then they are back in spring, and no bee will hold it against you.",
			"Cut flowers last a day. In wax they last for years. I will do it tonight, so come by in the morning.",
		],
		"busy": "The wax is still soft. If you touch it now, you wear it. Come by in the morning.",
		"ready": "Done. They only grow with wet feet, you know. Where you picked them, the pool once stood.",
		"hint": "Marigolds want wet feet. If you see some on dry ground by the pool, you see where its shore was.",
	},
	&"moth_silk_ribbon": {
		"offer": "The empty cocoon",
		"begin": [
			"Open at the end: the moth has flown. In the silk mills they boil them with the sleeper inside. Not at my table.",
			"Two pinches of your ghostcap spores will dye it violet. It has to dry overnight, so come by in the morning.",
		],
		"short": "Lovely silk. For the violet I need two pinches of ghostcap spores, and you have not got them.",
		"busy": "The violet is still wet, and it does not come off fingers. Look at mine! Come by in the morning.",
		"ready": "There. One moth spun all of this in the dark, in three nights. I needed a lamp and strong tea to tie it.",
		"hint": "Up where the grey moths fly, by the great roots, somebody always leaves a silk coat on a twig.",
	},
	&"antler_badge": {
		"offer": "The antler",
		"begin": [
			"Shed, not sawn. See how smooth the end is? It came off by itself, as a leaf does.",
			"I will cut one slice and set it in copper. Three of your scraps will do. Come by in the morning.",
		],
		"short": "Good antler. For the rim I need three pieces of copper scrap, and you have not got them.",
		"busy": "I have cut the slice, but copper bends as it likes and not as I do. Come by in the morning.",
		"ready": "Done. All of that grew in one summer, out of leaves and bark. And then it is put down, and grown again.",
		"hint": "They say that whoever guards the Hollow puts its crown down once a year. I would not go there without a light.",
	},
}

## By material: where it lies, its picture, and what the player reads there. What ends in
## _left stays behind. Where something alive pays for it, the player is asked first.
const FINDS: Dictionary[StringName, Dictionary] = {
	&"bottle_glass": {
		"place": Vector2(404, 622), "picture": "find_bottle_glass",
		"lines": [
			"Green bottles, where the rails end. One is broken. \"Doctor Wagstaff's Water of Life\", says the label.",
			"You pick up every shard, before a paw finds one.",
		],
	},
	&"marsh_marigold": {
		"place": Vector2(1467, 712), "picture": "find_marigolds", "left": "find_marigolds_left",
		"lines": ["Marsh marigolds, on dry ground. Two bees go from one flower to the next. There are not many flowers left for them."],
		"question": "Pick some of the marigolds?",
		"options": ["Leave them to the bees", "Pick three and leave the roots"],
		"taken": "You pick three. The bees go on with the two that are left.",
	},
	&"empty_cocoon": {
		"place": Vector2(1860, 264), "picture": "find_cocoons", "left": "find_cocoons_left",
		"lines": [
			"Two cocoons hang from a twig, and both are open at the end. The moths have long flown.",
			"In one of them an earwig has made its bed. You take the other.",
		],
	},
	&"shed_antler": {
		"place": Vector2(2100, 630), "picture": "find_antlers", "left": "find_antlers_left",
		"lines": [
			"A pair of antlers lies in the moss. Nobody was hurt for them: they were put down, like a coat in spring.",
			"Small teeth have been at them. Mice need the lime for their bones. You break off one tine and leave them the rest.",
		],
	},
}
const MARK := Vector2(0, -45)

var _person: AnimatedSprite2D
var _on_table: Sprite2D
var _finds: Dictionary[StringName, Sprite2D] = {}


func setup() -> void:
	y_sort_enabled = true
	_person = WorldArt.person(self, "milliner", FEET)
	WorldArt.stand(self, WorldArt.generated("milliner_table"), TABLE)
	# A little lower than the table, so that it is drawn over it.
	_on_table = WorldArt.lay(self, AttachmentPoints.accessory_texture(Millinery.PIECES.keys()[0]), TABLE + Vector2(0, ExplorationWorld.PIXEL))
	for material in FINDS:
		_finds[material] = WorldArt.stand(self, WorldArt.generated(FINDS[material].picture), FINDS[material].place)
	session.world_state.changed.connect(func(_key: StringName) -> void: _show_state())
	session.clock.turned.connect(_show_state)
	_show_state()


func mark_over(player_position: Vector2) -> Vector2:
	if _is_with_milliner(player_position):
		return WorldArt.over_person(FEET)
	var material := _find_near(player_position)
	return FINDS[material].place + MARK if not material.is_empty() else NOBODY


func interact(player_position: Vector2) -> bool:
	if _is_with_milliner(player_position):
		look_at_place(player_position)
		if not world.get_node("Remembrance").keeps_silent(&"milliner"):
			_talk()
		return true
	var material := _find_near(player_position)
	if material.is_empty():
		return false
	_look_at(material)
	return true


func blocks(position_value: Vector2) -> bool:
	return TABLE_BASE.has_point(position_value)


func look_at_place(place: Vector2) -> void:
	_person.play("idle_" + _towards(place - FEET))


func _is_with_milliner(player_position: Vector2) -> bool:
	return _is_near(FEET, REACH, player_position)


func _find_near(player_position: Vector2) -> StringName:
	for material in FINDS:
		if _is_near(FINDS[material].place, FIND_REACH, player_position) and not Millinery.is_gathered(session, material):
			return material
	return &""


## The door of the red house is beside the table, and the porter's cab beside the bottles.
## Whoever is nearer gets the key.
func _is_near(place: Vector2, reach: float, player_position: Vector2) -> bool:
	var away := player_position.distance_to(place)
	return away <= reach and not world.get_node("TownWater").has_somebody_nearer(player_position, away)


func _look_at(material: StringName) -> void:
	var find := FINDS[material]
	var item := ContentCatalog.item(material)
	if find.has("question"):
		await dialogue.say(item.display_name, find.lines)
		if await dialogue.choose(find.question, find.options) == 0:
			return
	# Before the last words, so that closing the game in the middle loses nothing.
	Millinery.gather(session, material)
	await dialogue.say(item.display_name, [find.taken] if find.has("question") else find.lines)
	dialogue.say("Satchel", [SATCHEL % item.display_name])


func _talk() -> void:
	var remembered: PackedStringArray = world.get_node("Remembrance").words_for(&"milliner")
	if not remembered.is_empty():
		await dialogue.say(SPEAKER, remembered)
	var piece := Millinery.making(session)
	if Millinery.is_ready(session):
		_hand_over()
		return
	if not piece.is_empty():
		dialogue.say(SPEAKER, [WORDS[piece].busy])
		return
	var lines := PackedStringArray()
	if not session.world_state.get_fact(Millinery.MET):
		session.world_state.set_fact(Millinery.MET, true)
		session.save()
		lines = INTRO
	var offered := Millinery.on_offer(session)
	if offered.is_empty():
		dialogue.say(SPEAKER, lines if not lines.is_empty() else _small_talk())
		return
	if not lines.is_empty():
		await dialogue.say(SPEAKER, lines)
	var options := PackedStringArray([KEEP])
	for candidate in offered:
		options.append(WORDS[candidate].offer)
	var picked := await dialogue.choose(OFFER, options)
	if picked == 0:
		dialogue.say(SPEAKER, KEPT)
		return
	piece = offered[picked - 1]
	if not Millinery.has_the_rest(session, piece):
		dialogue.say(SPEAKER, [WORDS[piece].short])
		return
	Millinery.begin(session, piece)
	dialogue.say(SPEAKER, WORDS[piece].begin)


## Then the player says who wears it.
func _hand_over() -> void:
	var piece := Millinery.hand_over(session)
	await dialogue.say(SPEAKER, [WORDS[piece].ready, WHO])
	world.outfit_requested.emit(piece)


## About a piece that somebody wears, and about a material that still waits.
func _small_talk() -> PackedStringArray:
	var lines := PackedStringArray()
	for piece in Millinery.PIECES:
		var wearer := session.wearer_of(piece)
		if wearer != null:
			lines = [WORN % [wearer.called(), ContentCatalog.item(piece).display_name]]
	var next := Millinery.next_to_find(session)
	return lines + (DONE if next.is_empty() else PackedStringArray([WORDS[next].hint]))


func _show_state() -> void:
	for material in _finds:
		var is_gathered := Millinery.is_gathered(session, material)
		_finds[material].visible = not is_gathered or FINDS[material].has("left")
		_finds[material].texture = WorldArt.generated(FINDS[material].left if is_gathered and FINDS[material].has("left") else FINDS[material].picture)
	var piece := Millinery.making(session)
	_on_table.visible = Millinery.is_ready(session)
	if _on_table.visible:
		_on_table.texture = AttachmentPoints.accessory_texture(piece)
		var origin: Array = AttachmentPoints.data()["accessories"][String(piece)]["origin"]
		var corner: Vector2 = ON_THE_HEAD[AttachmentPoints.accessory_point(piece)] - Vector2(origin[0], origin[1])
		var table := WorldArt.generated("milliner_table").get_size()
		_on_table.offset = corner - Vector2(table.x / 2, table.y + 1)


static func _towards(way: Vector2) -> String:
	if absf(way.x) > absf(way.y):
		return "right" if way.x > 0.0 else "left"
	return "down" if way.y > 0.0 else "up"
