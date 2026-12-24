extends WorldFeature
## The closing scene after the water decision: a look at the town and at the pool
## as they are now, and thanks to the party. Then the world is open again.

const NIGHT := Color("#172422")
const FADE_SECONDS := 0.5
## Where the camera stands, so that the talk below hides nothing that matters. A narrow
## window shows only the mill, its garden and the mill keeper's house.
const TOWN_VIEW := Vector2(640, 360)
const TOWN_VIEW_NARROW := Vector2(738, 360)
const NARROW := 700.0
const POOL_MIDDLE := 1662.0
## Whoever sits on the bank has their feet here, and this far down the view.
const BANK := 882.0
const BANK_IN_VIEW := 0.6
## For that the view goes over the lower edge of the world, where the forest goes on.
const BELOW := 480
## Five screen pixels to one of a creature's 32.
const PORTRAIT_SIZE := 160
## The size of a pixel of what a hand-drawn creature wears.
const COSMETIC_PIXEL := 3.0

const TOWN_LINES := {
	WaterDecision.TOWN: "The wheel turns again, and the garden drinks for the first time since spring.",
	WaterDecision.POOL: "The wheel stands still. Buckets go from door to door, and one house stays dark.",
}
const POOL_LINES := {
	WaterDecision.TOWN: "The last of the water has gone into the mud. The reeds will stand for a while yet.",
	WaterDecision.POOL: "Water climbs over the old stones, and something wide has come to sit on the bank.",
}
const FAREWELL := "Thank you for playing. Brassleaf and Fernwood stay open for as long as you like."

## Covers the world and keeps every key away from it between two talks.
var _cover: Cover
var _night: ColorRect
var _party: Control
var _hud: Control


func setup() -> void:
	# The trees below stand among those of the world.
	y_sort_enabled = true
	set_process(false)
	session.world_state.changed.connect(_on_fact_changed)


func _on_fact_changed(key: StringName) -> void:
	if key == WaterDecision.FACT:
		_play_when_free.call_deferred()


## The sluice may still have something to tell. Then this looks again in every frame
## and does not await one, because an await on the tree outlives a game that is left.
func _play_when_free() -> void:
	var is_free := world.player.input_enabled
	set_process(not is_free)
	if is_free:
		_play(WaterDecision.made(session.world_state))


func _process(_delta: float) -> void:
	_play_when_free()


func _play(goes_to: String) -> void:
	world.set_player_input_enabled(false)
	Sound.play_music(&"ending")
	_build_cover()
	_hud = dialogue.get_node("../Hud")
	_hud.hide()
	var players_camera := get_viewport().get_camera_2d()
	var camera := WorldCamera.new()
	camera.limit_bottom += BELOW
	add_child(camera)
	var forest := _grow_forest_below()

	await _fade(1.0)
	var shown := camera.fit()
	camera.position = TOWN_VIEW if shown.x > NARROW else TOWN_VIEW_NARROW
	camera.make_current()
	await _fade(0.0)
	await _tell("Brassleaf", [TOWN_LINES[goes_to]])
	await _fade(1.0)
	camera.position = Vector2(POOL_MIDDLE, BANK + (0.5 - BANK_IN_VIEW) * camera.fit().y)
	await _fade(0.0)
	await _tell("The pool", [POOL_LINES[goes_to]])
	await _fade(1.0)
	_show_party()
	await _tell("", [thanks(session), FAREWELL])
	_party.hide()
	players_camera.make_current()
	camera.queue_free()
	forest.queue_free()
	await _fade(0.0)
	_cover.queue_free()
	_hud.show()
	world.set_player_input_enabled(true)


## Beside the forest it is as dark as the Hollow.
func _grow_forest_below() -> Node2D:
	var forest := WorldScenery.forest_beyond(BELOW)
	var hollow := Node2D.new()
	hollow.z_index = WorldScenery.GROUND_Z - 1
	var size := Vector2(ExplorationWorld.WORLD_SIZE)
	hollow.draw.connect(func() -> void:
		hollow.draw_rect(Rect2(ExplorationWorld.HOLLOW_X, size.y, size.x - ExplorationWorld.HOLLOW_X, BELOW), NIGHT)
	)
	forest.add_child(hollow)
	add_child(forest)
	return forest


static func thanks(game_session: GameSession) -> String:
	var names: PackedStringArray = []
	for creature in game_session.party:
		names.append(creature.nickname)
	names.append(WaterDecision.familiar_name(game_session.world_state))
	var last := names[-1]
	names.remove_at(names.size() - 1)
	return "%s and %s came all this way with you. Thank you, every one." % [", ".join(names), last]


## The box lets the player walk when it closes, but the scene goes on.
func _tell(speaker: String, lines: PackedStringArray) -> void:
	await dialogue.say(speaker, lines)
	world.set_player_input_enabled(false)


func _fade(darkness: float) -> void:
	var tween := create_tween()
	tween.tween_property(_night, "color:a", darkness, FADE_SECONDS)
	await tween.finished


func _build_cover() -> void:
	_cover = Cover.new()
	_cover.name = "Closing"
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.dialogue = dialogue
	_night = ColorRect.new()
	_night.color = Color(NIGHT, 0.0)
	_night.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.add_child(_night)
	# Below the dialogue box and above everything else.
	dialogue.add_sibling(_cover)
	dialogue.get_parent().move_child(_cover, dialogue.get_index())


## The party side by side, or in two rows, and the familiar below them.
func _show_party() -> void:
	_party = VBoxContainer.new()
	_party.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_party.offset_top = 24
	_party.add_theme_constant_override("separation", 6)
	_cover.add_child(_party)
	var row := GridContainer.new()
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.columns = 3 if Upright.is_upright(_cover.size) else GameSession.MAX_PARTY_SIZE
	row.add_theme_constant_override("h_separation", 9)
	_party.add_child(row)
	for creature in session.party:
		var portrait := CreaturePortrait.new()
		portrait.custom_minimum_size = Vector2.ONE * PORTRAIT_SIZE
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.display(creature.definition, creature.cosmetics)
		if CreaturePortrait.is_hand_drawn(creature.definition):
			portrait.fit_hand_drawn(COSMETIC_PIXEL, true)
		_add_card(row, portrait, creature.nickname)
	var familiar := InventoryScreen.make_picture(session.familiar.portrait())
	_add_card(_party, familiar, WaterDecision.familiar_name(session.world_state))


func _add_card(parent: Control, picture: Control, given_name: String) -> void:
	var card := VBoxContainer.new()
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.add_theme_constant_override("separation", 0)
	parent.add_child(card)
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.theme_type_variation = &"PictureFrame"
	card.add_child(frame)
	frame.add_child(picture)
	var given := InventoryScreen.make_label(&"Label")
	given.text = given_name
	given.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(given)


## Between two talks the satchel and the other screens stay closed.
class Cover:
	extends Control
	var dialogue: DialogueBox

	func _input(event: InputEvent) -> void:
		if not dialogue.visible and not event is InputEventMouse:
			get_viewport().set_input_as_handled()
