extends RefCounted
## Tries things out in the running game for the agent: walks as if the player had pressed the key,
## and reads one value, which it never changes.

const LONGEST := 3.0
## The answer is due after 4.5 seconds, however slow the game is.
const LAST_MSEC := 4000
const WAYS: Array[String] = ["left", "right", "up", "down"]
const KEY := "move_%s"
const PLAYER := "player"
## What can be named in a value that is no object.
const PARTS: Dictionary[int, Array] = {
	TYPE_VECTOR2: ["x", "y"], TYPE_VECTOR2I: ["x", "y"], TYPE_RECT2: ["position", "size"], TYPE_RECT2I: ["position", "size"],
	TYPE_COLOR: ["r", "g", "b", "a"],
}

var link: Node


func _init(the_link: Node) -> void:
	link = the_link


func walk(way: String, seconds: float) -> Dictionary:
	if not way in WAYS:
		return link.no("The way is one of: %s." % ", ".join(WAYS))
	if seconds <= 0.0 or seconds > LONGEST:
		return link.no("The seconds are more than 0 and at most %d." % LONGEST)
	if link.panel.is_busy():
		return link.no("The player is writing or speaking at the moment.")
	if _pressed():
		return link.no("The player is walking at the moment.")
	var main: Main = link.looks._main()
	if main == null or not main.is_node_ready() or not main.world.player.input_enabled:
		return link.no("Nobody can walk now: `state` says which screen is open. `go town` leads into the world.")
	var player := main.world.player
	var from := player.position
	var key := KEY % way
	var tree: SceneTree = link.get_tree()
	var start := Time.get_ticks_msec()
	var stopped := ""
	# This is told before each step, so with the first one nothing has happened yet.
	var steps := -1
	var wanted := maxi(roundi(seconds * Engine.physics_ticks_per_second), 1)
	Input.action_press(key)
	while steps < wanted:
		await tree.physics_frame
		steps += 1
		if not is_instance_valid(player) or not player.is_inside_tree():
			stopped = "The place is gone."
		elif link.panel.is_busy() or _pressed(key) or not Input.is_action_pressed(key):
			stopped = "The player has taken over."
		elif not player.input_enabled:
			stopped = "Something in the game has begun."
		elif Time.get_ticks_msec() - start > LAST_MSEC:
			stopped = "The game is slow, so this is as far as it came."
		if not stopped.is_empty():
			break
	Input.action_release(key)
	if not is_instance_valid(player):
		return link.no(stopped)
	var walked := float(steps) / Engine.physics_ticks_per_second
	var way_walked := player.position.distance_to(from)
	return link.yes({
		"from": _rounded(from), "to": _rounded(player.position), "seconds": snappedf(walked, 0.01),
		"way_walked": snappedf(way_walked, 0.1), "speed": snappedf(way_walked / maxf(walked, 0.001), 0.1),
	}.merged({} if stopped.is_empty() else {"stopped": stopped}))


static func _rounded(place: Vector2) -> Array:
	return [snappedf(place.x, 0.1), snappedf(place.y, 0.1)]


## Whether a key to walk is down, apart from this one.
func _pressed(but := "") -> bool:
	return WAYS.any(func(way: String) -> bool: return KEY % way != but and Input.is_action_pressed(KEY % way))


## `of` is NODE.PROPERTY, and more names lead on into what that holds.
func value(of: String) -> Dictionary:
	var is_file := of.begins_with("res://")
	var steps := (of.get_slice(".tres.", 1) if is_file else of).split(".", false)
	var found: Array = []
	if is_file and ".tres." in of and ResourceLoader.exists(of.get_slice(".tres.", 0) + ".tres"):
		found = [load(of.get_slice(".tres.", 0) + ".tres")]
	elif not is_file and steps.size() > 1:
		found = _called(steps[0])
		steps.remove_at(0)
	if found.is_empty() or steps.is_empty():
		return link.no("There is no '%s' here. Say NODE.PROPERTY, such as Player.movement_speed or mossling.attack." % of)
	var now: Variant = found[0]
	for step in steps:
		var next := _part(now, step)
		if next.is_empty():
			return link.no("There is no '%s' in it. There are: %s" % [step, ", ".join(_parts(now))])
		now = next[0]
	var answer := {"value": link.looks.plain(now), "type": type_string(typeof(now)), "in": _name_of(found[0])}
	if found.size() > 1:
		answer["others"] = found.size() - 1
	return link.yes(answer)


static func _name_of(object: Object) -> String:
	return str(object.get_path()) if object is Node else object.resource_path


## Whoever has this name: the player, a node by its name or its class, a creature or an item.
func _called(name: String) -> Array:
	var wanted := name.to_snake_case()
	var main: Main = link.looks._main()
	if wanted == PLAYER and main != null:
		return [main.world.player]
	var creature := ContentCatalog.creature(StringName(wanted))
	if creature != null:
		return [creature]
	var item := ContentCatalog.item(StringName(wanted))
	if item != null:
		return [item]
	var by_name: Array = []
	var by_class: Array = []
	for node: Node in link.scripts.all_nodes():
		if _is_ours(node):
			continue
		if String(node.name).to_snake_case() == wanted:
			by_name.append(node)
		var script := node.get_script() as Script
		if script != null and String(script.get_global_name()).to_snake_case() == wanted:
			by_class.append(node)
	return by_class if by_name.is_empty() else by_name


## The code of the workshop and what somebody types are nobody's business.
func _is_ours(node: Node) -> bool:
	return node == link or node == link.panel or link.is_ancestor_of(node) or link.panel.is_ancestor_of(node)


## [the part], or nothing.
func _part(holder: Variant, name: String) -> Array:
	match typeof(holder):
		TYPE_OBJECT:
			if not is_instance_valid(holder) or holder is JavaScriptObject or holder is Node and _is_ours(holder):
				return []
			return [holder.get(name)] if name in _parts(holder) else []
		TYPE_DICTIONARY:
			for key: Variant in holder:
				if str(key) == name:
					return [holder[key]]
		TYPE_ARRAY:
			return [holder[int(name)]] if name.is_valid_int() and int(name) >= 0 and int(name) < holder.size() else []
		_:
			if name in PARTS.get(typeof(holder), []):
				var box := {"value": holder}
				return [box["value"][name]]
	return []


## The names of what is in it: first what the game itself has given it.
func _parts(holder: Variant) -> PackedStringArray:
	if holder is Dictionary:
		return PackedStringArray(holder.keys().map(func(key: Variant) -> String: return str(key)))
	if holder is Array:
		return PackedStringArray(range(holder.size()).map(func(index: int) -> String: return str(index)))
	if not holder is Object or not is_instance_valid(holder):
		return PackedStringArray(PARTS.get(typeof(holder), []))
	var own: PackedStringArray = []
	var rest: PackedStringArray = []
	for property: Dictionary in holder.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			own.append(property.name)
		elif property.usage & PROPERTY_USAGE_STORAGE:
			rest.append(property.name)
	return own + rest


## The paths of the pictures that are on the screen now.
func visible_pictures() -> PackedStringArray:
	var paths: Dictionary[String, bool] = {}
	var window := Rect2(Vector2.ZERO, link.get_viewport().get_texture().get_size())
	for node: Node in link.scripts.all_nodes():
		var item := node as CanvasItem
		if item == null or not item.is_visible_in_tree() or _is_ours(item):
			continue
		if not window.intersects(link.looks._on_screen(item)):
			continue
		var textures: Array = [link.looks._texture_of(item)]
		var sprite := item as AnimatedSprite2D
		if sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(sprite.animation):
			for index in sprite.sprite_frames.get_frame_count(sprite.animation):
				textures.append(sprite.sprite_frames.get_frame_texture(sprite.animation, index))
		for texture: Texture2D in textures:
			if texture is AtlasTexture:
				texture = texture.atlas
			if texture != null and not texture.resource_path.is_empty():
				paths[texture.resource_path] = true
	return PackedStringArray(paths.keys())
