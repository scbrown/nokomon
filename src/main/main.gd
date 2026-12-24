class_name Main
extends Node

@onready var world: ExplorationWorld = $ExplorationWorld
@onready var inventory: InventoryScreen = $Interface/InventoryScreen
@onready var battle: BattleScreen = $Interface/BattleScreen
@onready var prompt: Label = $Interface/Hud/Prompt
@onready var notice: Label = $Interface/Hud/Notice

## Where the game is saved; null keeps nothing. Set it before adding Main to the
## tree to use another file.
var save_store: SaveStore
var _known_companions: Array[CreatureInstance] = []
## Keeps an item result on the HUD when the satchel closes.
var _item_result_shown := false


func _ready() -> void:
	if not OS.has_feature("web"):
		get_viewport().get_window().min_size = Vector2i(640, 360)
	inventory.hide()
	battle.battle_finished.connect(_on_battle_finished)
	battle.treat_requested.connect(_on_treat_requested)
	battle.creature_befriended.connect(_on_creature_befriended)
	_known_companions.append(battle.player_creature)
	inventory.close_requested.connect(_close_inventory)
	inventory.item_action_requested.connect(_on_item_action_requested)
	world.encounter_requested.connect(_on_encounter_requested)
	prompt.text = "WASD / LEFT STICK  MOVE    F / A  INTERACT    TAB / Y  SATCHEL"
	notice.text = "Explore Brassleaf and approach a visible Nokomon."
	# Only the running game uses the player's save. A test or tool that adds this
	# scene itself is not the current scene, so it cannot touch that file.
	if save_store == null and get_tree().current_scene == self:
		save_store = SaveStore.new()
	_continue_from_save()
	inventory.contents_changed.connect(_autosave)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("open_inventory") and not battle.visible:
		if inventory.visible:
			_close_inventory()
		else:
			_open_inventory()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and not inventory.visible and not battle.visible:
		if not world.try_interact():
			notice.text = "There is nothing close enough to interact with."


func _open_inventory() -> void:
	inventory.show()
	world.set_player_input_enabled(false)


func _close_inventory() -> void:
	inventory.hide()
	world.set_player_input_enabled(true)
	if not _item_result_shown:
		notice.text = "Satchel closed."
	_item_result_shown = false


func _on_encounter_requested(creature_name: String, behavior: String) -> void:
	world.set_player_input_enabled(false)
	$Interface/Hud.hide()
	var companion := _companion_named(creature_name)
	battle.start_battle(creature_name, behavior, companion.cosmetics if companion != null else {})


func _on_battle_finished(player_won: bool) -> void:
	world.set_player_input_enabled(true)
	$Interface/Hud.show()
	if battle.player_creature.is_fainted():
		notice.text = "Ampust needs care at the clinic."
	elif player_won:
		notice.text = "Encounter resolved. Companions: %d." % _known_companions.size()
	else:
		notice.text = "You withdrew safely."
	_autosave()


func _on_treat_requested() -> void:
	var consumed := inventory.consume_item(&"moss_biscuit")
	battle.resolve_treat_offer(consumed)


func _on_creature_befriended(creature: CreatureInstance) -> void:
	if _known_companions.size() >= SaveData.MAX_PARTY_SIZE:
		return
	_known_companions.append(creature)


func _on_item_action_requested(item_id: StringName) -> void:
	var definition := inventory.item_definition(item_id)
	if definition == null or definition.category != InventoryItemDefinition.Category.COSMETICS:
		notice.text = "Used inventory hook: %s" % item_id
		return
	var wearer := _latest_wearer(item_id)
	if wearer == null:
		_report_item_result("No companion can wear %s yet. Befriend a Nokomon first." % definition.display_name)
		return
	wearer.wear(item_id)
	world.dress_creature(wearer.definition.species_name, wearer.cosmetics)
	_report_item_result("%s now wears %s." % [wearer.nickname, definition.display_name])
	_autosave()


## The satchel covers the HUD while open, so show the result in both.
func _report_item_result(message: String) -> void:
	inventory.show_status(message)
	notice.text = message
	_item_result_shown = true


## The most recently befriended companion that can wear the accessory.
func _latest_wearer(item_id: StringName) -> CreatureInstance:
	for index in range(_known_companions.size() - 1, -1, -1):
		if _known_companions[index].can_wear(item_id):
			return _known_companions[index]
	return null


func _companion_named(species_name: String) -> CreatureInstance:
	for index in range(_known_companions.size() - 1, -1, -1):
		var companion := _known_companions[index]
		if companion != battle.player_creature and companion.definition.species_name == species_name:
			return companion
	return null


func _continue_from_save() -> void:
	if save_store == null:
		return
	var save := save_store.load_save()
	if save == null:
		if not save_store.notice.is_empty():
			notice.text = save_store.notice
		return
	_known_companions = save.party
	battle.set_player_creature(save.party[0])
	inventory.restore_contents(save.inventory)
	world.place_player(save.player_position)
	for companion in _known_companions:
		if not companion.cosmetics.is_empty():
			world.dress_creature(companion.definition.species_name, companion.cosmetics)
	notice.text = "Welcome back. Your journey continues."


## Save after an encounter or a satchel change. A battle is saved only once it
## is over, so a treat offered during one waits for the result.
func _autosave() -> void:
	if save_store == null or battle.visible:
		return
	var save := SaveData.new()
	save.party = _known_companions
	save.inventory = inventory.contents()
	save.region = ExplorationWorld.REGION_ID
	save.player_position = world.player.position
	if save_store.write(save):
		return
	if inventory.visible:
		_report_item_result(save_store.notice)
	else:
		notice.text = save_store.notice
