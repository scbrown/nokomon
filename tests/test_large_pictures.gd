extends SceneTree
## Pictures use the free room: whoever tries an outfit on stands large beside it, and the
## outfit stands out; upright, the pictures of the journal and the satchel grow, and the
## party folds its free places away for the chosen friend. Nothing leaves the window for it.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const WIDE: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(640, 360), Vector2i(1280, 800)]
const PHONE := Vector2i(390, 800)
const UPRIGHT: Array[Vector2i] = [PHONE, Vector2i(360, 640), Vector2i(700, 1000), Vector2i(1170, 2532)]
const LONGEST_NAME := "Mothwickling"
## The first neckerchief had the green of its first wearer: a distance of zero. Closer than
## 0.09 is a mistake everywhere, see test_art_style.gd.
const STANDS_OUT := 0.12
## A color with less than this part of what lies under a cloth does not count.
const MUCH := 0.12

var failures := 0
var _main: Main
var _party: PartyScreen
var _size: Vector2i


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.min_size = Vector2i.ZERO
	_test_neckerchief()
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", LONGEST_NAME)
	root.add_child(_main)
	_party = _main.party_screen
	for item: StringName in ContentCatalog.ITEMS.map(func(item: InventoryItemDefinition) -> StringName: return item.id):
		if not AttachmentPoints.accessory_point(item).is_empty() and _main.session.inventory.find_entry(item) == null:
			_main.session.inventory.add_item(ContentCatalog.item(item), 1)
	for size in UPRIGHT:
		await _resize(size)
		await _test_folding()
	for size: Vector2i in UPRIGHT + WIDE:
		await _resize(size)
		await _test_outfit()
	for size in UPRIGHT:
		await _resize(size)
		await _test_journal(false)
		await _test_satchel()
	_fill_journal()
	for size in UPRIGHT:
		await _resize(size)
		await _test_journal(true)
	_main.free()
	print("large pictures: %d failure(s)" % failures)
	quit(1 if failures else 0)


## In every cut, from whatever lies under it.
func _test_neckerchief() -> void:
	var cloth := Color("#c2394f")
	for id: StringName in AttachmentPoints.creature_ids():
		var species := ContentCatalog.creature(id)
		if CreaturePortrait.is_hand_drawn(species):
			continue
		var picture := AttachmentPoints.accessory_texture(AttachmentPoints.accessory_picture(&"green_neckerchief", id, &"idle")).get_image()
		_expect(_share_of(picture, cloth) > MUCH, "%s wears a madder cloth" % id)
		var body := species.battle_idle.get_frame_texture(&"idle", 0).get_image()
		var corner: Vector2i = AttachmentPoints.accessory_position(id, &"idle", 0, &"green_neckerchief")
		var around := body.get_region(Rect2i(corner, picture.get_size()).grow(2).intersection(Rect2i(Vector2i.ZERO, body.get_size())))
		for color in _colors_of(around):
			var distance := Vector3(color.r - cloth.r, color.g - cloth.g, color.b - cloth.b).length()
			_expect(_share_of(around, color) < MUCH or distance > STANDS_OUT, "%s: the cloth stands out from %s: %.2f" % [id, color.to_html(false), distance])


func _colors_of(picture: Image) -> Array[Color]:
	var colors: Array[Color] = []
	for y in picture.get_height():
		for x in picture.get_width():
			var color := picture.get_pixel(x, y)
			if color.a > 0.0 and not colors.has(color):
				colors.append(color)
	return colors


func _share_of(picture: Image, wanted: Color) -> float:
	var all := 0
	var found := 0
	for y in picture.get_height():
		for x in picture.get_width():
			var color := picture.get_pixel(x, y)
			all += int(color.a > 0.0)
			found += int(color.a > 0.0 and color.is_equal_approx(wanted))
	return float(found) / all


## From one friend to six.
func _test_folding() -> void:
	var session := _main.session
	while session.party.size() > 1:
		session.party.pop_back()
	for count in range(1, GameSession.MAX_PARTY_SIZE + 1):
		if count > 1:
			session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 6, LONGEST_NAME))
		_party.open_party()
		_party._select(count - 1)
		await _settle()
		var shown := _party._cards.filter(func(card: PartyCard) -> bool: return card.visible).size()
		_expect(shown == ceili(count / 2.0) * 2, "%d friends: %d places" % [count, shown])
		if count <= 4:
			_check_likeness("%d friends" % count, PartyCard.PORTRAIT_SIZE * 1.3)
		_check_inside(_party, "%d friends" % count)
		_party.open_sanctuary()
		_expect(_party._cards.all(func(card: PartyCard) -> bool: return card.visible), "at the sanctuary every place can be chosen")
	_party.hide()


func _test_outfit() -> void:
	var session := _main.session
	session.party[1] = CreatureInstance.new(ContentCatalog.creature(&"mossling"), 6, LONGEST_NAME)
	for place: int in [PartyScreen.FAMILIAR, 0, 1]:
		_party.open_party()
		_party._select(place)
		_party._open_outfit()
		await _settle()
		_check_likeness("outfit of %d" % place, PartyCard.PORTRAIT_SIZE * 1.3)
		_check_inside(_party, "outfit of %d" % place)
		for slot in PartyScreen.POINTS.size():
			_party._choose_accessory(slot)
			for row in _party._rows.size():
				var item := _party._owned_accessories()[row]
				_party._rows[row].grab_focus()
				await _settle()
				var layer := _party._likeness._outfit if place == PartyScreen.FAMILIAR else _party._likeness._portrait.cosmetic_layer
				_expect(layer.cosmetics.get(PartyScreen.POINTS[slot]) == item.id, "%d tries the %s on" % [place, item.id])
				_check_likeness("%d with the %s" % [place, item.id], PartyCard.PORTRAIT_SIZE * 1.3)
				_check_inside(_party, "%d with the %s" % [place, item.id])
			_expect(_party._wearer().cosmetics.is_empty(), "looking puts nothing on")
			_party._go_back()
	_party.hide()


func _check_likeness(what: String, least: float) -> void:
	var likeness := _party._likeness
	_expect(likeness != null and likeness.is_visible_in_tree(), what + ": is there")
	if likeness == null or not likeness.is_visible_in_tree():
		return
	var picture := likeness._portrait.get_global_rect()
	_expect(maxf(picture.size.x, picture.size.y) >= least, "%s: is large, not %s" % [what, picture.size])
	_expect(likeness.get_parent_control().get_global_rect().encloses(picture), "%s: is on the paper" % what)
	_expect(not picture.intersects(_party._note.get_global_rect()), "%s: beside the words" % what)


## Everything there is to know, for the longest pages.
func _fill_journal() -> void:
	var state := _main.session.world_state
	for species in FieldJournal.pages():
		for known: String in [FieldJournal.SEEN, FieldJournal.WATCHED, FieldJournal.BATTLED, FieldJournal.FRIEND, FieldJournal.SHELTERED]:
			state.set_fact(known + species.id, "forest" if known == FieldJournal.SEEN else true)
		for habit: String in ["asleep", "gentle"]:
			if ContentCatalog.spawns().any(func(spawn: SpawnDefinition) -> bool:
				return spawn.creature == species.id and (spawn.sleeps if habit == "asleep" else spawn.gentle) != 0
			):
				state.set_fact(FieldJournal.HOURS_SEEN % habit + species.id, true)
	for adaptation in ContentCatalog.adaptations():
		state.set_fact(adaptation.fact(), true)
	for decided: Array in [[&"pool_snags_cleared", 3], [&"guardian_calmed", true], [WaterDecision.FACT, WaterDecision.TOWN], [PathDecision.FACT, PathDecision.THROUGH]]:
		state.set_fact(decided[0], decided[1])


func _test_journal(is_full: bool) -> void:
	var journal := _main.journal
	journal.open()
	for page in journal.page_count():
		journal.turn_to(page)
		await create_timer(0.3).timeout
		var what := "page %d" % page
		_check_inside(journal, what)
		_expect(journal._book.get_combined_minimum_size().y <= journal._book.size.y, what + ": fits into the book")
		if page >= journal._species.size():
			continue
		var species := journal._species[page]
		what = String(species.id)
		var picture := journal._picture.get_global_rect()
		_expect(journal._picture_place.get_global_rect().encloses(journal._mount.get_global_rect()), "%s: the picture %s has its place" % [what, picture])
		if journal._leaf.visible:
			_expect(not journal._leaf.get_global_rect().intersects(journal._mount.get_global_rect()), what + ": beside the leaf")
		if _size == PHONE and not JournalScreen._is_large(species):
			var grain := picture.size.y / journal._picture.texture.get_height()
			_expect(grain >= InventoryScreen.PIXEL * (1.3 if is_full else 2.0), "%s: larger than before: %.1f" % [what, grain])
		if journal._is_beside:
			_expect(maxf(picture.size.x, picture.size.y) >= 140.0, "%s: beside the words it is still large: %s" % [what, picture.size])
		var words := journal._right.get_children().filter(func(child: Node) -> bool: return child is Label)
		for line: Label in journal._left.find_children("*", "Label", true, false):
			_expect(not journal._leaf.visible or not journal._leaf.get_global_rect().intersects(line.get_global_rect()), what + ": the words are beside the leaf")
			_expect(not line.get_global_rect().intersects(journal._mount.get_global_rect()), what + ": and beside the picture")
		for arrow in journal._arrows:
			_expect(not (words.back() as Label).get_global_rect().intersects(arrow.get_global_rect()), what + ": the words end above the arrows")
	journal.hide()


func _test_satchel() -> void:
	var satchel := _main.inventory
	_main._open_inventory()
	for category in InventoryScreen.CATEGORIES:
		satchel._on_category_pressed(category)
		await _settle()
		var what := "pocket %s" % InventoryItemDefinition.category_name(category)
		_check_inside(satchel, what)
		var chart: TextureRect = satchel._display.get_child(0)
		_expect(satchel._display.get_global_rect().encloses(chart.get_global_rect()), what + ": the chart is in its frame")
		if _size == PHONE and satchel._visible_entries.size() <= 3:
			_expect(satchel._detail_icon.size.y >= 4.0 * satchel._detail_icon.texture.get_height(), "%s: a larger picture: %s" % [what, satchel._detail_icon.size])
		_expect(satchel._items_scroll.size.y > InventoryScreen.ROW_HEIGHT, what + ": more than one row")
	_main._close_inventory()


## No frame and no button leaves the window.
func _check_inside(screen: Control, what: String) -> void:
	var window := root.get_visible_rect().grow(1.0)
	for part: Control in screen.find_children("*", "PanelContainer", true, false) + screen.find_children("*", "Button", true, false):
		if not part.is_visible_in_tree() or _is_in_list(part):
			continue
		_expect(window.encloses(part.get_global_rect()), "%s: %s at %s" % [what, part, part.get_global_rect()])


func _is_in_list(part: Node) -> bool:
	while part != root:
		part = part.get_parent()
		if part is ScrollContainer:
			return true
	return false


func _resize(size: Vector2i) -> void:
	_size = size
	root.size = size
	await _settle()


func _settle() -> void:
	for frame in 4:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL at %d x %d: %s" % [_size.x, _size.y, label])
