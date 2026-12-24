extends SceneTree
## The town, the Hollow, the clinic, a battle and the start menu in one window
## size, with a temporary save, and how wide the pixels of a sprite in each of
## them really are on the screen:
##
##     xvfb-run -s "-screen 0 2880x2880x24" godot --path . --fixed-fps 60 \
##         --script res://tests/tools/capture_view.gd -- 1920x1080 <folder> [places]
##
## For the count a sprite shows a ruler of black and white lines, each one source
## pixel wide. Every place prints one line of the table. "walk" as a place walks
## through the forest instead and counts the pictures in which the trees are not
## exactly the picture before, moved by whole pixels.

const PLACES := {
	"town": Vector2(430, 500),
	"hollow": Vector2(2130, 560),
}
const ALL: PackedStringArray = ["town", "hollow", "clinic", "battle", "start"]

var _size: Vector2i
var _folder: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var words := OS.get_cmdline_user_args()
	_size = Vector2i(int(words[0].get_slice("x", 0)), int(words[0].get_slice("x", 1)))
	_folder = words[1]
	var places := ALL if words.size() < 3 else words[2].split(",")
	var temporary := DirAccess.create_temp("nokomon_view_pictures")
	var store := SaveStore.new(temporary.get_current_dir().path_join("save.json"))
	if places.has("start"):
		await _start_menu(store)
	var main: Main = load("res://src/main/main.tscn").instantiate()
	main.save_store = store
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main.session.world_state.set_fact(&"adaptation_glow", true)
	root.add_child(main)
	_set_size()
	# Nobody moves, so that every run takes the same pictures.
	main.world._wild.set_physics_process(false)
	var player: AnimatedSprite2D = main.world.player.get_node("Sprite")
	for place: String in places:
		if PLACES.has(place):
			main.world.place_player(PLACES[place])
			await _save(place)
			await _measure(place, player, func(ruler: Texture2D) -> void: _show_on(player, ruler))
		elif place == "clinic":
			main.world.get_node("Clinic")._put_player(ClinicInside.at(ClinicInside.BY_FRONT_DOOR - Vector2(0, 40)), "down")
			await _save(place)
			await _measure(place, player, func(ruler: Texture2D) -> void: _show_on(player, ruler))
		elif place == "walk":
			await _walk(main)
	if places.has("battle"):
		await _battle(main)
	main.free()
	temporary = null
	quit()


## The game allows no window as small as a phone's, but a browser does.
func _set_size() -> void:
	root.min_size = Vector2i.ZERO
	root.size = _size


func _start_menu(store: SaveStore) -> void:
	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = store
	root.add_child(menu)
	_set_size()
	await _save("start")
	var traveler: AnimatedSprite2D = menu.find_children("*", "AnimatedSprite2D", true, false)[0]
	await _measure("start", traveler, func(ruler: Texture2D) -> void: _show_on(traveler, ruler))
	menu.free()


func _battle(main: Main) -> void:
	main.session.party.assign([CreatureInstance.new(ContentCatalog.creature(&"mossling"), 5, "Moss")])
	main.world.place_player(Vector2(1300, 560))
	main.world.start_encounter(main.world.creature_named("Cindervole"))
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	await _save("battle")
	var portrait := main.battle.actors[0].portrait
	portrait.set_process(false)
	main.battle.menu.hide()
	await _measure("battle", portrait, func(ruler: Texture2D) -> void: portrait.texture = ruler)


func _show_on(sprite: AnimatedSprite2D, ruler: Texture2D) -> void:
	var frames := SpriteFrames.new()
	for animation in PlayerController.FRAMES.get_animation_names():
		if animation != &"default":
			frames.add_animation(animation)
		frames.add_frame(animation, ruler)
	sprite.sprite_frames = frames
	sprite.play(&"idle_down")


## Print the widths and heights in screen pixels that the ruler's lines have.
func _measure(place: String, sprite: CanvasItem, show_ruler: Callable) -> void:
	var before: Variant = sprite.get("sprite_frames") if sprite is AnimatedSprite2D else null
	# In front of everything, or a leaf before it would be counted.
	sprite.z_index = 100
	var counts: PackedStringArray = []
	for upright: bool in [true, false]:
		show_ruler.call(_ruler(upright, 32 if sprite is CreaturePortrait else 24))
		await _drawn()
		counts.append(_count(root.get_texture().get_image(), sprite, upright))
	print("| %d x %d | %s | %s | %s |" % [_size.x, _size.y, place, counts[0], counts[1]])
	if before != null:
		(sprite as AnimatedSprite2D).sprite_frames = before
	sprite.z_index = 0


func _ruler(upright: bool, size: int) -> Texture2D:
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			image.set_pixel(x, y, Color.WHITE if (x if upright else y) % 2 == 0 else Color.BLACK)
	return ImageTexture.create_from_image(image)


## Lines of the same width are counted together: "4 x11, 5 x11".
func _count(image: Image, sprite: CanvasItem, across: bool) -> String:
	var area: Rect2 = Rect2(Vector2.ZERO, (sprite as Control).size) if sprite is Control else Rect2(-12, -20, 24, 24)
	var on_screen := root.get_final_transform() * sprite.get_global_transform_with_canvas() * area
	# A picture smaller than the window lies in the middle of it.
	on_screen.position -= Vector2(_size - image.get_size()) / 2
	var middle := Vector2i(on_screen.get_center())
	var direction := Vector2i.RIGHT if across else Vector2i.DOWN
	var from := middle - direction * int((on_screen.size.x if across else on_screen.size.y) * 0.45)
	var widths := {}
	var width := 0
	var is_first := true
	for step in int((on_screen.size.x if across else on_screen.size.y) * 0.9):
		var at := from + direction * step
		if not Rect2i(Vector2i.ZERO, image.get_size()).has_point(at + direction):
			break
		width += 1
		if (image.get_pixelv(at).get_luminance() > 0.4) != (image.get_pixelv(at + direction).get_luminance() > 0.4):
			# The first one began before the part that is counted.
			if not is_first:
				widths[width] = widths.get(width, 0) + 1
			is_first = false
			width = 0
	var keys := widths.keys()
	keys.sort()
	if keys.is_empty():
		return "not in the picture"
	return ", ".join(keys.map(func(key: int) -> String: return "%d x%d" % [key, widths[key]]))


## The trees above the player, while the player walks to the right below them.
func _walk(main: Main) -> void:
	main.get_node("Interface/Hud").hide()
	# Only what stands still, and the player.
	for thing: Node in main.world.get_children():
		if thing is Node2D and thing != main.world.player and thing != main.world._scenery:
			thing.hide()
	# Far enough from the edge of the world for the view to move.
	main.world.place_player(Vector2(1000, 500))
	Input.action_press("move_right")
	var start := main.world.get_global_transform_with_canvas().origin
	var before: Image
	var pictures := 0
	var broken := 0
	for frame in 40:
		await _drawn(1)
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		var strip := image.get_region(Rect2i(0, _size.y / 8, _size.x, _size.y / 8))
		if before != null:
			pictures += 1
			broken += 0 if _is_moved(before, strip) else 1
		before = strip
	Input.action_release("move_right")
	assert(main.world.get_global_transform_with_canvas().origin.x < start.x - 100)
	print("| %d x %d | walk | %d of %d pictures shimmer |" % [_size.x, _size.y, broken, pictures])


func _is_moved(before: Image, after: Image) -> bool:
	var view := Vector2i(_size.x / 2, before.get_height())
	for step in 40:
		if before.get_region(Rect2i(Vector2i(_size.x / 4 + step, 0), view)).get_data() == after.get_region(Rect2i(Vector2i(_size.x / 4, 0), view)).get_data():
			return true
	return false


func _drawn(frames := 4) -> void:
	for frame in frames:
		await process_frame
	await RenderingServer.frame_post_draw


func _save(place: String) -> void:
	await _drawn()
	root.get_texture().get_image().save_png(_folder.path_join("%s-%dx%d.png" % [place, _size.x, _size.y]))
