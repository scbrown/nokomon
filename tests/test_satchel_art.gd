extends SceneTree
## The satchel's frames and icons: every item and pocket has one, they share the
## world's palette, and the satchel screen shows them.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const COSMETICS: Dictionary[StringName, StringName] = {
	&"straw_boater": &"head",
	&"bowler_hat": &"head",
	&"brass_bell_collar": &"neck",
	&"knitted_scarf": &"neck",
	&"railway_spectacles": &"head",
	&"marigold_wreath": &"head",
	&"moth_silk_ribbon": &"neck",
	&"antler_badge": &"neck",
}

var failures := 0
var _palette: Dictionary[String, bool] = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_read_palette()
	_test_icons()
	_test_palette()
	_test_cosmetics()
	await _test_screen()
	if failures == 0:
		print("Satchel art tests passed.")
	quit(1 if failures else 0)


func _test_icons() -> void:
	var files := ResourceLoader.list_directory("res://src/data/items")
	_expect(files.size() >= ContentCatalog.ITEMS.size(), "item files found")
	var seen: Dictionary[int, StringName] = {}
	for file in files:
		var definition := load("res://src/data/items/" + file) as InventoryItemDefinition
		if definition == null:
			continue
		var icon := InventoryScreen.item_icon(definition.id)
		_expect(icon != null, "%s has an icon" % definition.id)
		if icon == null:
			continue
		_expect(icon.get_size() == Vector2(24, 24), "%s icon is 24 x 24" % definition.id)
		var key := hash(icon.get_image().get_data())
		_expect(not seen.has(key), "%s has its own icon" % definition.id)
		seen[key] = definition.id
	_expect(InventoryScreen.item_icon(&"no_such_item") == null, "an unknown item has no icon")
	_expect(InventoryScreen.CATEGORY_ICONS.size() == InventoryScreen.CATEGORIES.size(), "an icon for each pocket")


## Every opaque pixel is a colour of the earthy palette, and nothing is half clear.
func _test_palette() -> void:
	var checked := 0
	for file in ResourceLoader.list_directory("res://assets/gen"):
		if not file.ends_with(".png"):
			continue
		var name := file.get_basename()
		var ours := name.begins_with("item_") or name.begins_with("pocket_") or name.begins_with("satchel_")
		if not ours and not COSMETICS.has(StringName(name)):
			continue
		checked += 1
		var image := (load("res://assets/gen/" + file) as Texture2D).get_image()
		var strange := ""
		for y in image.get_height():
			for x in image.get_width():
				var pixel := image.get_pixel(x, y)
				if pixel.a > 0.0 and (pixel.a < 1.0 or not _palette.has(pixel.to_html(false))):
					strange = pixel.to_html()
		_expect(strange.is_empty(), "%s uses only the earthy palette, not %s" % [name, strange])
	_expect(checked >= 40, "the set's pictures were found")


func _test_cosmetics() -> void:
	for id in COSMETICS:
		_expect(AttachmentPoints.accessory_point(id) == COSMETICS[id], "%s sits on the %s" % [id, COSMETICS[id]])
		_expect(InventoryScreen.item_icon(id) != null, "%s has an icon" % id)
		for species in AttachmentPoints.creature_ids():
			var creature := CreatureInstance.new(load("res://src/data/creatures/%s.tres" % species), 1)
			_expect(creature.wear(id), "%s can wear %s" % [species, id])


func _test_screen() -> void:
	root.size = Vector2i(1280, 720)
	var screen: InventoryScreen = load("res://src/ui/inventory/inventory_screen.tscn").instantiate()
	root.add_child(screen)
	await process_frame
	await process_frame
	# The pockets at the left, the list in the middle, the chosen item at the right.
	var pockets := screen._category_panel.get_global_rect()
	var list := screen._items_panel.get_global_rect()
	var details := screen._detail_panel.get_global_rect()
	_expect(pockets.end.x <= list.position.x and list.end.x <= details.position.x, "three parts beside each other: %s, %s, %s" % [pockets, list, details])
	_expect(pockets.size.x < minf(list.size.x, details.size.x), "the pockets are the slim one: %s" % pockets)
	for category in InventoryScreen.CATEGORIES:
		screen._on_category_pressed(category)
		await process_frame
		await process_frame
		_expect(screen._item_buttons.size() == screen._visible_entries.size(), "a line for each item")
		for index in screen._visible_entries.size():
			var id := screen._visible_entries[index].definition.id
			var button := screen._item_buttons[index]
			var picture := _picture_in(button)
			_expect(picture != null and picture.texture == InventoryScreen.item_icon(id), "%s icon in its line" % id)
			if picture != null:
				_expect(picture.size == Vector2(72, 72), "%s icon at three times its size" % id)
				_expect(Rect2(Vector2.ZERO, button.size).encloses(picture.get_rect()), "%s icon inside its line" % id)
			screen._select_entry(index)
			_expect(screen._detail_icon.texture == InventoryScreen.item_icon(id), "%s in the detail panel" % id)
			_expect(screen._detail_mark.text.is_empty(), "%s needs no letter" % id)
	for index in screen._category_buttons.size():
		var picture := _picture_in(screen._category_buttons[index])
		_expect(picture != null and picture.texture == InventoryScreen.CATEGORY_ICONS[index], "pocket icon %d" % index)

	# The whole interface fits the window.
	var footer: Control = screen._status_label.get_parent().get_parent()
	_expect(footer.get_global_rect().end.y <= 720.0, "footer is on the screen")

	# An item without an icon still shows its letter.
	var plain := InventoryItemDefinition.new()
	plain.id = &"no_such_item"
	plain.display_name = "Plain Thing"
	plain.icon_label = "Pt"
	screen._model.add_item(plain, 1)
	screen._on_category_pressed(InventoryItemDefinition.Category.TOOLS)
	var last := screen._item_buttons.size() - 1
	_expect(screen._item_buttons[last].text == "[Pt]  Plain Thing", "letter in the line")
	screen._select_entry(last)
	_expect(screen._detail_mark.text == "Pt" and not screen._detail_icon.visible, "letter in the detail panel")
	screen.queue_free()
	await process_frame


func _picture_in(button: Button) -> TextureRect:
	for child in button.get_children():
		if child is TextureRect:
			return child
	return null


func _read_palette() -> void:
	var source := FileAccess.get_file_as_string("res://art/pxl/palettes/earthy.pxl")
	var hex := RegEx.create_from_string('": "#([0-9a-f]{6})"')
	for found in hex.search_all(source):
		_palette[found.get_string(1)] = true
	_expect(_palette.size() > 30, "earthy palette read")


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
