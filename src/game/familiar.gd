class_name Familiar
extends Wearer
## The familiar's name, outfit and adaptations. It is no battle creature and has
## no place in the party. All of it is kept as facts of the world state, so a
## save from before the familiar could wear anything loads as it is.

const NAME_FACT := &"familiar_name"
const GLOW_FACT := &"adaptation_glow"
const BURROW_FACT := &"adaptation_burrow"
const TRACK_FACT := &"adaptation_track"
const SWIM_FACT := &"adaptation_swim"
const MOVE_FACT := &"adaptation_move"
const REVEAL_FACT := &"adaptation_reveal"
const GLIDE_FACT := &"adaptation_glide"
const LISTEN_FACT := &"adaptation_listen"
## What it can learn. What it has learned shows at once, and one thing never hides the
## other: light on its ears, paws brown with earth, a snout green with moss, a tail blue as
## deep water, a back as pale as the stone it has leaned on, eyes with the light of those who
## were here before, ears with the sheen of a wing, and a face gone silver, as if it were very old.
const MARKS: Dictionary[String, StringName] = {
	"_glow": GLOW_FACT, "_burrow": BURROW_FACT, "_track": TRACK_FACT, "_swim": SWIM_FACT, "_move": MOVE_FACT,
	"_reveal": REVEAL_FACT, "_glide": GLIDE_FACT, "_listen": LISTEN_FACT,
}
## How it looks before it has learned anything.
const PLAIN: SpriteFrames = preload("res://assets/gen/familiar/familiar_frames.tres")
const PLAIN_SHEET: Texture2D = preload("res://assets/gen/familiar/familiar.png")
const PLAIN_PORTRAIT: Texture2D = preload("res://assets/gen/familiar_portrait.png")
## What a mark changes and nothing else, to be laid over the sheet and over the portrait.
const MARK_PATH := "res://assets/gen/familiar/mark%s.png"
const PORTRAIT_MARK_PATH := "res://assets/gen/familiar/portrait_mark%s.png"
## Attachment point -> the fact with the ID of what is worn there, or "".
const OUTFIT_FACTS: Dictionary[StringName, StringName] = {
	&"head": &"familiar_head", &"neck": &"familiar_neck",
}

## The looks that were shown so far, by the names of their marks, like "_glow_track". There
## would be 256 of them in all, and twice as many with the next mark, so each is put together
## only when it is needed. All have the same animations.
static var _frames: Dictionary[String, SpriteFrames] = {"": PLAIN}
static var _portraits: Dictionary[String, Texture2D] = {"": PLAIN_PORTRAIT}

var _facts: WorldState


func _init(world_state: WorldState) -> void:
	_facts = world_state
	for point_name in OUTFIT_FACTS:
		var id := StringName(str(_facts.get_fact(OUTFIT_FACTS[point_name], "")))
		# An item that this version does not know is not worn.
		if ContentCatalog.item(id) != null and AttachmentPoints.accessory_point(id) == point_name:
			cosmetics[point_name] = id


## Empty until the opening scene has named it.
func called() -> String:
	return str(_facts.get_fact(NAME_FACT, ""))


func rename(given: String) -> void:
	_facts.set_fact(NAME_FACT, given)


func glows() -> bool:
	return _facts.get_fact(GLOW_FACT) == true


func digs() -> bool:
	return _facts.get_fact(BURROW_FACT) == true


func follows_tracks() -> bool:
	return _facts.get_fact(TRACK_FACT) == true


func swims() -> bool:
	return _facts.get_fact(SWIM_FACT) == true


func moves_things() -> bool:
	return _facts.get_fact(MOVE_FACT) == true


## Beside whom it sits down, the player can see them.
func shows_spirits() -> bool:
	return _facts.get_fact(REVEAL_FACT) == true


## It takes a line over a gap, where the air carries it.
func glides() -> bool:
	return _facts.get_fact(GLIDE_FACT) == true


## It hears the very old ones, and they show it pictures.
func listens() -> bool:
	return _facts.get_fact(LISTEN_FACT) == true


## How many of the things in MARKS it has learned.
func learned_count() -> int:
	return MARKS.values().filter(func(fact: StringName) -> bool: return _facts.get_fact(fact) == true).size()


func frames() -> SpriteFrames:
	return frames_of(_look())


func portrait() -> Texture2D:
	return portrait_of(_look())


func _look() -> String:
	var look := ""
	for mark in MARKS:
		if _facts.get_fact(MARKS[mark]) == true:
			look += mark
	return look


## Every combination of the marks, the plain look first.
static func looks() -> Array[String]:
	var result: Array[String] = [""]
	for mark in MARKS:
		for look: String in result.duplicate():
			result.append(look + mark)
	return result


static func frames_of(look: String) -> SpriteFrames:
	if not _frames.has(look):
		_frames[look] = _frames_on(_with_marks(PLAIN_SHEET, look, MARK_PATH))
	return _frames[look]


static func portrait_of(look: String) -> Texture2D:
	if not _portraits.has(look):
		_portraits[look] = _with_marks(PLAIN_PORTRAIT, look, PORTRAIT_MARK_PATH)
	return _portraits[look]


static func _with_marks(plain: Texture2D, look: String, mark_path: String) -> Texture2D:
	var image := _pixels(plain)
	for mark in MARKS:
		if mark in look:
			image.blend_rect(_pixels(load(mark_path % mark)), Rect2i(Vector2i.ZERO, image.get_size()), Vector2i.ZERO)
	return ImageTexture.create_from_image(image)


## A copy, because without a renderer a texture hands out its own image.
static func _pixels(texture: Texture2D) -> Image:
	var image: Image = texture.get_image().duplicate()
	image.convert(Image.FORMAT_RGBA8)
	return image


## The animations of PLAIN with the pictures of another sheet.
static func _frames_on(sheet: Texture2D) -> SpriteFrames:
	var result := SpriteFrames.new()
	result.remove_animation(&"default")
	var pictures: Dictionary[Rect2, AtlasTexture] = {}
	for animation in PLAIN.get_animation_names():
		result.add_animation(animation)
		result.set_animation_speed(animation, PLAIN.get_animation_speed(animation))
		result.set_animation_loop(animation, PLAIN.get_animation_loop(animation))
		for index in PLAIN.get_frame_count(animation):
			var region := (PLAIN.get_frame_texture(animation, index) as AtlasTexture).region
			if not pictures.has(region):
				pictures[region] = AtlasTexture.new()
				pictures[region].atlas = sheet
				pictures[region].region = region
			result.add_frame(animation, pictures[region], PLAIN.get_frame_duration(animation, index))
	return result


func has_place(point_name: StringName) -> bool:
	return AttachmentPoints.point(AttachmentPoints.FAMILIAR, &"idle_down", 0, point_name) != null


func wear(accessory_id: StringName) -> bool:
	if not super(accessory_id):
		return false
	_facts.set_fact(OUTFIT_FACTS[AttachmentPoints.accessory_point(accessory_id)], String(accessory_id))
	return true


func take_off(point_name: StringName) -> bool:
	if not super(point_name):
		return false
	_facts.set_fact(OUTFIT_FACTS[point_name], "")
	return true


## The pictures are others now, so make all of these anew.
static func forget_pictures() -> void:
	_frames = {"": PLAIN}
	_portraits = {"": PLAIN_PORTRAIT}
