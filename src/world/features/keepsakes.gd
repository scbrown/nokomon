extends WorldFeature
## Four things to wear, each with a story: two are given by townspeople to a
## player who has made a friend, two lie where somebody lost them. Whoever has
## one already gets no second.

## The townspeople stand and talk there. This feature comes before it in the
## folder, so it can give a present first and then leave the talking to it.
const Town := preload("res://src/world/features/town_water.gd")
const REACH := 60.0
const MARK := Vector2(0, -30)

## A `person` gives it, or it lies at `place`, or hangs so many source pixels above
## it. `lines` go with it.
const KEEPSAKES: Array[Dictionary] = [
	{
		"item": &"bowler_hat", "person": "porter",
		"lines": [
			"Three years this bowler sat in lost property. I brushed it every Sunday.",
			"Nobody is coming back for it. Your new friend has a head, hasn't it? Take it.",
		],
	},
	{
		"item": &"knitted_scarf", "person": "elder",
		"lines": [
			"I knitted this last winter. My hands wanted something to do while the mill stood still.",
			"It came out too small for people. It may be the right size for one of yours.",
		],
	},
	{
		"item": &"straw_boater", "place": Vector2(912, 447), "height": 12,
		"lines": ["A straw boater hangs on the fence, bleached by the sun. The wind of the last train must have taken it, years ago."],
	},
	{
		"item": &"brass_bell_collar", "place": Vector2(1250, 1010),
		"lines": [
			"A small collar with a brass bell lies between the roots. The leather is worn soft.",
			"There are goat tracks here, very old ones. They lead away from the town.",
		],
	},
]

## By item. The things that still lie somewhere.
var _finds: Dictionary[StringName, Sprite2D] = {}


func setup() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for keepsake in KEEPSAKES:
		if not keepsake.has("person"):
			_add_find(keepsake.item, keepsake.place, keepsake.get("height", 0))
	session.inventory.changed.connect(_show_finds)
	_show_finds()


func mark_over(player_position: Vector2) -> Vector2:
	for keepsake in KEEPSAKES:
		if _is_near(keepsake, player_position) and not _is_owned(keepsake.item):
			if keepsake.has("person"):
				return WorldArt.over_person(_place_of(keepsake.person))
			return keepsake.place + MARK - Vector2(0, keepsake.get("height", 0)) * ExplorationWorld.PIXEL
	return NOBODY


func interact(player_position: Vector2) -> bool:
	for keepsake in KEEPSAKES:
		if _is_near(keepsake, player_position) and not _is_owned(keepsake.item):
			_hand_over(keepsake)
			return true
	return false


func _is_near(keepsake: Dictionary, player_position: Vector2) -> bool:
	if not keepsake.has("person"):
		return player_position.distance_to(keepsake.place) <= REACH
	var has_friend := session.party.size() + session.sanctuary.size() > 1
	# Whoever says nothing to the player today gives nothing either, until they speak again.
	if not has_friend or world.get_node("Remembrance").will_keep_silent(keepsake.person):
		return false
	return player_position.distance_to(_place_of(keepsake.person)) <= Town.REACH


## In the evening and in the rain it is given at the door, and wherever they have gone.
func _place_of(person: String) -> Vector2:
	return world.get_node("TownWater").place_of(person)


func _hand_over(keepsake: Dictionary) -> void:
	var item := ContentCatalog.item(keepsake.item)
	# Before the talk, so that closing the game in the middle loses nothing.
	session.inventory.add_item(item)
	session.save()
	var speaker: String = keepsake.person.capitalize() if keepsake.has("person") else item.display_name
	await dialogue.say(speaker, keepsake.lines)
	dialogue.say("Satchel", ["You put the %s in your satchel. A friend can wear it." % item.display_name])


func _is_owned(item_id: StringName) -> bool:
	return session.inventory.find_entry(item_id) != null


func _show_finds() -> void:
	for item_id in _finds:
		_finds[item_id].visible = not _is_owned(item_id)


func _add_find(item_id: StringName, place: Vector2, height: int) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = AttachmentPoints.accessory_texture(item_id)
	sprite.position = place
	sprite.offset.y = -height
	sprite.scale = Vector2.ONE * ExplorationWorld.PIXEL
	add_child(sprite)
	_finds[item_id] = sprite
