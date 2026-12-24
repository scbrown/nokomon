extends WorldFeature
## Four things to wear, each with a story: two are given by townspeople, two lie
## where somebody lost them. Whoever has one already gets no second.

const REACH := 84.0
## Lifts a person's picture so that its position is at the feet.
const FEET := -8.0

## `person` stands at `place`; without one the thing itself can be seen there.
## `lines` go with the gift, `later` is what the person says afterwards.
const KEEPSAKES: Array[Dictionary] = [
	{
		"item": &"bowler_hat", "person": "porter", "place": Vector2(612, 440),
		"lines": [
			"Three years this bowler sat in lost property. I brushed it every Sunday.",
			"Nobody is coming back for it. Your friends have heads, haven't they? Take it.",
		],
		"later": "The next train is late. The one after that is later.",
	},
	{
		"item": &"knitted_scarf", "person": "elder", "place": Vector2(330, 920),
		"lines": [
			"I knitted this last winter. My hands wanted something to do while the mill stood still.",
			"It came out too small for people. It may be the right size for one of yours.",
		],
		"later": "The marsh used to sing at night. You could hear it from this bench.",
	},
	{
		"item": &"straw_boater", "place": Vector2(960, 447),
		"lines": ["A straw boater hangs on the fence. The wind from a passing train must have taken it."],
	},
	{
		"item": &"brass_bell_collar", "place": Vector2(1290, 930),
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
		if keepsake.has("person"):
			_add_person(keepsake.person, keepsake.place)
		else:
			_add_find(keepsake.item, keepsake.place)
	session.inventory.changed.connect(_show_finds)
	_show_finds()


func interact(player_position: Vector2) -> bool:
	for keepsake in KEEPSAKES:
		if player_position.distance_to(keepsake.place) > REACH:
			continue
		if not _is_owned(keepsake.item):
			_hand_over(keepsake)
			return true
		if keepsake.has("person"):
			dialogue.say(keepsake.person.capitalize(), [keepsake.later])
			return true
	return false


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


func _add_find(item_id: StringName, place: Vector2) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = AttachmentPoints.accessory_texture(item_id)
	sprite.position = place
	sprite.scale = Vector2.ONE * ExplorationWorld.PIXEL
	add_child(sprite)
	_finds[item_id] = sprite


func _add_person(person: String, place: Vector2) -> void:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = load("res://assets/people/%s_frames.tres" % person)
	sprite.position = place
	sprite.offset = Vector2(0, FEET)
	sprite.scale = Vector2.ONE * ExplorationWorld.PIXEL
	add_child(sprite)
	sprite.play("idle_down")
