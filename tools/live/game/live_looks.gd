extends RefCounted
## What the agent sees: a picture of the screen or of one thing on it, and in words what is
## going on. And the values in the data files, which it may set.

## The longer side of a picture of one thing, in pixels, is about this.
const LARGE := 640
const LARGEST_STEP := 16
## Around the thing, as a share of its size.
const AROUND := 0.25
## In units of the world.
const NEAR := 420.0
const PLAYER := "player"
const FAMILIAR := "familiar"

var link: Node


func _init(the_link: Node) -> void:
	link = the_link


## A picture and the state, as they are now.
func moment() -> Dictionary:
	var state_now := state()
	var image := await screen()
	return {"png": "" if image == null else Marshalls.raw_to_base64(image.save_png_to_buffer()), "state": state_now}


## The screen without the chat. Null in a game that draws nothing.
func screen() -> Image:
	link.panel.step_aside(true)
	# The game draws nothing while nothing changes.
	link.panel.redraw()
	if DisplayServer.get_name() == "headless":
		link.panel.step_aside(false)
		return null
	await RenderingServer.frame_post_draw
	var image: Image = link.get_viewport().get_texture().get_image()
	link.panel.step_aside(false)
	return image


func see(of: String) -> Dictionary:
	if of.is_empty() and DisplayServer.get_name() == "headless":
		return link.no("This game draws nothing.")
	if of.is_empty():
		return _picture(await screen(), "screen")
	var wanted := of.strip_edges().to_lower().replace(" ", "_").replace("-", "_")
	var texture: Texture2D = null
	var item := _find(wanted)
	if item != null:
		var area := _on_screen(item)
		var window := Rect2(Vector2.ZERO, link.get_viewport().get_texture().get_size())
		if area.has_area() and window.encloses(area) and DisplayServer.get_name() != "headless":
			var image := await screen()
			var part := Rect2i(area.grow(maxf(area.size.x, area.size.y) * AROUND).intersection(window))
			return _picture(_enlarged(image.get_region(part)), "screen")
		texture = _texture_of(item)
	if texture == null:
		texture = _texture_named(wanted)
	if texture == null:
		return link.no("Nothing here is called '%s'. `state` says who is near." % of)
	return _picture(_enlarged(texture.get_image()), "picture")


## `from` says whether it is the thing as it stands on the screen, or only its picture.
func _picture(image: Image, from: String) -> Dictionary:
	return link.yes({"png": Marshalls.raw_to_base64(image.save_png_to_buffer()), "from": from})


## By a whole number, and every pixel stays sharp.
static func _enlarged(image: Image) -> Image:
	var large: Image = image.duplicate()
	if large.is_compressed():
		large.decompress()
	var step := clampi(floori(float(LARGE) / maxi(large.get_width(), large.get_height())), 1, LARGEST_STEP)
	large.resize(large.get_width() * step, large.get_height() * step, Image.INTERPOLATE_NEAREST)
	return large


## Whoever or whatever has this name. What can be seen comes first, and then what is nearest.
func _find(wanted: String) -> CanvasItem:
	var main := _main()
	if main != null and wanted == PLAYER:
		return main.world.player._sprite
	var middle: Vector2 = link.get_viewport().get_texture().get_size() / 2.0
	var window := Rect2(Vector2.ZERO, middle * 2.0)
	var best: CanvasItem = null
	var best_rank := INF
	for node: Node in link.scripts.all_nodes():
		var item := node as CanvasItem
		if item == null or not item.is_visible_in_tree() or link.panel.is_ancestor_of(item):
			continue
		var match_rank := _matches(item, wanted)
		if match_rank < 0:
			continue
		var area := _on_screen(item)
		if not area.has_area():
			continue
		var rank := match_rank * 1e5 + area.get_center().distance_to(middle) + (0.0 if window.encloses(area) else 1e7)
		if rank < best_rank:
			best = item
			best_rank = rank
	return best


## 0 for the name itself, more for something that only begins with it, -1 for neither.
func _matches(item: CanvasItem, wanted: String) -> int:
	if item is VisibleCreature:
		return 0 if item.creature_name.to_lower() == wanted and not item.is_away else -1
	var names: PackedStringArray = [String(item.name).to_snake_case()]
	if item is AnimatedSprite2D and item.sprite_frames != null:
		names.append(item.sprite_frames.resource_path.get_file().get_basename().trim_suffix("_frames"))
	var texture := _texture_of(item)
	if texture != null:
		names.append(_file_of(texture))
	if wanted in names:
		return 0
	for name in names:
		if name.begins_with(wanted + "_"):
			return 1
	return -1


static func _file_of(texture: Texture2D) -> String:
	if texture is AtlasTexture and texture.atlas != null:
		texture = texture.atlas
	return texture.resource_path.get_file().get_basename()


func _texture_of(item: CanvasItem) -> Texture2D:
	if item is VisibleCreature:
		return item.creature_texture
	if item is AnimatedSprite2D:
		if item.sprite_frames == null or not item.sprite_frames.has_animation(item.animation):
			return null
		return item.sprite_frames.get_frame_texture(item.animation, item.frame)
	if item is Sprite2D or item is TextureRect:
		return item.texture
	return null


func _texture_named(wanted: String) -> Texture2D:
	var creature := ContentCatalog.creature(StringName(wanted))
	if creature != null:
		return creature.battle_texture
	var item := ContentCatalog.item(StringName(wanted))
	if item != null and ResourceLoader.exists("res://assets/gen/item_%s.png" % wanted):
		return load("res://assets/gen/item_%s.png" % wanted)
	for folder: String in ["res://assets/gen/", "res://assets/gen/farm/", "res://assets/gen/poses/", "res://assets/gen/familiar/"]:
		if ResourceLoader.exists(folder + wanted + ".png"):
			return load(folder + wanted + ".png")
	return null


## Where it is in the window, in pixels of the screen.
func _on_screen(item: CanvasItem) -> Rect2:
	var area := Rect2()
	if item is VisibleCreature:
		area = item.get_global_transform().affine_inverse() * item.body()
	elif item is Sprite2D or item is AnimatedSprite2D:
		area = item.get_rect() if item is Sprite2D else _rect_of(item)
	elif item is Control:
		area = Rect2(Vector2.ZERO, item.size)
	var to_window: Transform2D = link.get_viewport().get_final_transform()
	return to_window * item.get_global_transform_with_canvas() * area


static func _rect_of(sprite: AnimatedSprite2D) -> Rect2:
	var texture := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame) if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(sprite.animation) else null
	if texture == null:
		return Rect2()
	var corner := sprite.offset - (texture.get_size() / 2.0 if sprite.centered else Vector2.ZERO)
	return Rect2(corner, texture.get_size())


## The game that is running, or null in the start menu.
func _main() -> Main:
	return link.get_tree().current_scene as Main


func state() -> Dictionary:
	var main := _main()
	if main == null or not main.is_node_ready():
		return {"screen": "start", "changes": link.changed}
	var session: GameSession = main.session
	var place := main.world.player.position
	var now := {
		"screen": screen_name(main), "place": link.places.name_of(place), "position": [roundi(place.x), roundi(place.y)],
		"day": session.clock.day, "hour": snappedf(link.places.hour_of(session.clock.seconds), 0.01),
		"rain": session.clock.is_raining(),
		"party": session.party.map(func(creature: CreatureInstance) -> Dictionary:
			return {
				"species": String(creature.definition.id), "name": creature.nickname, "level": creature.level,
				"hp": [creature.current_hp, creature.max_hp()], "wears": creature.cosmetics.values().map(func(id: Variant) -> String: return String(id)),
			}),
		"near": _who_is_near(main),
		"said": _said_last(main), "looking": link.places.is_looking(), "ears": link.speech.way, "changes": link.changed,
	}
	if main.battle.visible:
		now["battle"] = _names_in_battle(main)
	return now


func screen_name(main: Main) -> String:
	var over: Dictionary[String, CanvasItem] = {
		"pause": main.pause, "talk": main.dialogue, "progress": main.progress, "battle": main.battle,
		"party": main.party_screen, "journal": main.journal, "satchel": main.inventory,
	}
	for name in over:
		if over[name].visible:
			return name
	return "world"


func _names_in_battle(main: Main) -> Array:
	return main.battle.faced.map(func(creature: CreatureInstance) -> String: return "%s, level %d" % [creature.nickname, creature.level])


func _who_is_near(main: Main) -> Array:
	var near := []
	var here := main.world.player.global_position
	for creature in main.world._creatures:
		if creature.is_visible_in_tree() and not creature.is_away and creature.feet().distance_to(here) <= NEAR:
			near.append([creature.feet().distance_to(here), {"name": String(creature.creature_id()), "kind": "creature", "level": creature.level}])
	for who: Node2D in link.get_tree().get_nodes_in_group(MakingRoom.PEOPLE):
		var sprite := who as AnimatedSprite2D
		if sprite != null and sprite.is_visible_in_tree() and sprite.sprite_frames != null and sprite.global_position.distance_to(here) <= NEAR:
			var name := sprite.sprite_frames.resource_path.get_file().get_basename().trim_suffix("_frames")
			if not name.is_empty():
				near.append([sprite.global_position.distance_to(here), {"name": name, "kind": "person"}])
	near.sort_custom(func(left: Array, right: Array) -> bool: return left[0] < right[0])
	return near.map(func(entry: Array) -> Dictionary: return entry[1].merged({"away": roundi(entry[0])}))


## What the game has said: the text of the talk, or the line at the top.
func _said_last(main: Main) -> String:
	if main.dialogue.visible:
		var speaker := main.dialogue._speaker.text
		return ("" if speaker.is_empty() else speaker + ": ") + main.dialogue._message.text
	return main.notice.text


## `property` may lead on into a dictionary or a resource: "learnset.ivy_snare".
func set_value(path: String, property: String, value: Variant) -> Dictionary:
	var resource: Resource = load(path) if ResourceLoader.exists(path) else null
	if resource == null:
		return link.no("There is no %s." % path)
	if resource is Script:
		return link.no("That is a script. Send it with `code`.")
	var steps := property.split(".")
	var holder: Object = resource
	while steps.size() > 1 and holder.get(steps[0]) is Resource:
		holder = holder.get(steps[0])
		steps.remove_at(0)
	var info := _property_info(holder, steps[0])
	if info.is_empty():
		return link.no("%s has no '%s'. It has: %s" % [path.get_file(), steps[0], ", ".join(_property_names(holder))])
	var old: Variant = holder.get(steps[0])
	if steps.size() == 1:
		var fitting: Array = _fit(value, info.type, old, info["class_name"])
		if fitting.is_empty():
			return link.no("%s is a %s, and %s is none." % [property, type_string(info.type), JSON.stringify(value)])
		holder.set(steps[0], fitting[0])
	else:
		if not old is Dictionary:
			return link.no("%s holds nothing by name." % steps[0])
		var key: Variant = StringName(steps[1]) if old.get_typed_key_builtin() == TYPE_STRING_NAME else steps[1]
		var type: int = old.get_typed_value_builtin() if old.is_typed_value() else typeof(old.get(key))
		var fitting: Array = _fit(value, type, old.get(key), "")
		if fitting.is_empty():
			return link.no("%s does not fit there." % JSON.stringify(value))
		var next: Dictionary = old.duplicate()
		next[key] = fitting[0]
		holder.set(steps[0], next)
		old = old.get(key)
	Readiness._known.clear()
	resource.emit_changed()
	link.pictures.redraw()
	var is_now: Variant = holder.get(steps[0]) if steps.size() == 1 else holder.get(steps[0])[StringName(steps[1])]
	return link.yes({"was": plain(old), "value": plain(is_now)})


static func _property_info(holder: Object, name: String) -> Dictionary:
	for property in holder.get_property_list():
		if property.name == name and property.usage & PROPERTY_USAGE_STORAGE:
			return property
	return {}


static func _property_names(holder: Object) -> PackedStringArray:
	var names: PackedStringArray = []
	for property in holder.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			names.append(property.name)
	return names


## A value from JSON as this type: [the value], or nothing when it is none. A list or a
## dictionary keeps the types of the `old` one.
func _fit(value: Variant, type: int, old: Variant, of_class: StringName) -> Array:
	match type:
		TYPE_INT:
			return [int(value)] if (value is float or value is int) and value == floorf(value) else []
		TYPE_FLOAT:
			return [float(value)] if value is float or value is int else []
		TYPE_BOOL:
			return [value] if value is bool else []
		TYPE_STRING, TYPE_STRING_NAME:
			return [type_convert(value, type)] if value is String else []
		TYPE_COLOR:
			return [Color.html(value)] if value is String and Color.html_is_valid(value) else []
		TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_RECT2, TYPE_RECT2I:
			var count := 2 if type in [TYPE_VECTOR2, TYPE_VECTOR2I] else 4
			if not value is Array or value.size() != count or not value.all(func(part: Variant) -> bool: return part is float or part is int):
				return []
			if count == 2:
				return [type_convert(Vector2(value[0], value[1]), type)]
			return [type_convert(Rect2(value[0], value[1], value[2], value[3]), type)]
		TYPE_OBJECT:
			if value == null:
				return [null]
			if not value is String or not ResourceLoader.exists(value):
				return []
			var other := load(value)
			var is_kin := of_class.is_empty() or not ClassDB.class_exists(of_class) or other.is_class(of_class)
			return [other] if is_kin and (old == null or not old is Object or old.get_script() == other.get_script()) else []
		TYPE_ARRAY:
			if not value is Array:
				return []
			var list: Array = old.duplicate() if old is Array else []
			list.clear()
			for part: Variant in value:
				var fitting := _fit(part, list.get_typed_builtin() if list.is_typed() else typeof(part), null, list.get_typed_class_name())
				if fitting.is_empty():
					return []
				list.append(fitting[0])
			return [list]
		TYPE_DICTIONARY:
			if not value is Dictionary:
				return []
			var pairs: Dictionary = old.duplicate() if old is Dictionary else {}
			pairs.clear()
			for name: String in value:
				var key: Variant = StringName(name) if pairs.get_typed_key_builtin() == TYPE_STRING_NAME else name
				var fitting := _fit(value[name], pairs.get_typed_value_builtin() if pairs.is_typed_value() else typeof(value[name]), null, pairs.get_typed_value_class_name())
				if fitting.is_empty():
					return []
				pairs[key] = fitting[0]
			return [pairs]
		TYPE_PACKED_STRING_ARRAY:
			return [PackedStringArray(value)] if value is Array and value.all(func(part: Variant) -> bool: return part is String) else []
		TYPE_NIL:
			return [value]
	return []


## A value as JSON has it.
static func plain(value: Variant) -> Variant:
	match typeof(value):
		TYPE_COLOR:
			return "#" + value.to_html(value.a < 1.0)
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return [value.x, value.y]
		TYPE_RECT2, TYPE_RECT2I:
			return [value.position.x, value.position.y, value.size.x, value.size.y]
		TYPE_OBJECT:
			return value.resource_path if value is Resource else null
		TYPE_ARRAY:
			return value.map(plain)
		TYPE_DICTIONARY:
			var pairs := {}
			for key: Variant in value:
				pairs[str(key)] = plain(value[key])
			return pairs
		TYPE_STRING_NAME:
			return String(value)
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_PACKED_STRING_ARRAY:
			return value
	return str(value)
