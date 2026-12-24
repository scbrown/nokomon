class_name Main
extends Node

@onready var world: ExplorationWorld = $ExplorationWorld
@onready var inventory: InventoryScreen = $Interface/InventoryScreen
@onready var battle: BattleScreen = $Interface/BattleScreen
@onready var progress: ProgressScreen = $Interface/ProgressScreen
@onready var dialogue: DialogueBox = $Interface/DialogueBox
@onready var prompt: Label = $Interface/Hud/Prompt
@onready var notice: Label = $Interface/Hud/Notice

## Where the game is saved; null keeps nothing. Set it before adding Main to the
## tree to use another file.
var save_store: SaveStore
var session := GameSession.new()
## Keeps an item result on the HUD when the satchel closes.
var _item_result_shown := false
## _run_battle() is waiting for the screen, so nobody else reacts to its end.
var _in_important_battle := false


func _ready() -> void:
	if not OS.has_feature("web"):
		get_viewport().get_window().min_size = Vector2i(640, 360)
	inventory.hide()
	battle.battle_finished.connect(_on_battle_finished)
	battle.treat_requested.connect(_on_treat_requested)
	battle.creature_befriended.connect(_on_creature_befriended)
	inventory.close_requested.connect(_close_inventory)
	inventory.item_action_requested.connect(_on_item_action_requested)
	dialogue.opened.connect(world.set_player_input_enabled.bind(false))
	dialogue.closed.connect(world.set_player_input_enabled.bind(true))
	world.encounter_requested.connect(_on_encounter_requested)
	world.battle_runner = _run_battle
	prompt.text = "WASD / LEFT STICK  MOVE    F / A  INTERACT    TAB / Y  SATCHEL"
	notice.text = "Explore Brassleaf and approach a visible Nokomon."
	# Only the running game uses the player's save. A test or tool that adds this
	# scene itself is not the current scene, so it cannot touch that file.
	if save_store == null and get_tree().current_scene == self:
		save_store = SaveStore.new()
	session.store = save_store
	session.saving.connect(func() -> void: session.player_position = world.player.position)
	session.save_failed.connect(_on_save_failed)
	session.party.append(battle.player_creature)
	session.inventory.replace_entries(inventory.contents())
	_continue_from_save()
	session.inventory.changed.connect(_show_satchel_contents)
	inventory.contents_changed.connect(_on_satchel_changed)
	progress.setup(session, dialogue, world)
	world.add_features(session, dialogue)


## Before the interface, where TAB would only move the focus.
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("open_inventory") or battle.visible or dialogue.visible:
		return
	if inventory.visible:
		_close_inventory()
	else:
		_open_inventory()
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if inventory.visible or battle.visible or dialogue.visible:
		return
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
	var fighter := session.next_fighter()
	if fighter == null:
		_wake_at_clinic("Nobody in your party can battle.")
		return
	session.in_battle = true
	battle.set_player_creature(fighter)
	world.set_player_input_enabled(false)
	$Interface/Hud.hide()
	var companion := _companion_named(creature_name)
	battle.start_battle(creature_name, behavior, companion.cosmetics if companion != null else {})


## Battle these creatures one after another, on the screen that knows only one
## against one: whoever can still battle comes in when a creature has fainted.
## TODO: this makes way for the screen that plays a whole BattleState.
func _run_battle(opponents: Array[CreatureInstance], kind: BattleState.Kind) -> StringName:
	var fighters: Array[CreatureInstance] = []
	session.in_battle = true
	_in_important_battle = true
	world.set_player_input_enabled(false)
	$Interface/Hud.hide()
	for opponent in opponents:
		while not opponent.is_fainted() and session.next_fighter() != null:
			var fighter := session.next_fighter()
			if not fighters.has(fighter):
				fighters.append(fighter)
			battle.set_player_creature(fighter)
			battle.start_important_battle(opponent)
			await battle.battle_finished
	_in_important_battle = false
	session.in_battle = false
	var won := session.next_fighter() != null
	if won:
		await progress.after_battle(fighters, opponents, kind)
	world.set_player_input_enabled(true)
	$Interface/Hud.show()
	if won:
		session.save()
		return &"won"
	_wake_at_clinic("Nobody in your party can battle any more.")
	return &"lost"


func _on_battle_finished(player_won: bool) -> void:
	if _in_important_battle:
		return
	session.in_battle = false
	if player_won:
		await progress.after_battle([battle.player_creature], [battle.enemy_creature], BattleState.Kind.WILD)
	world.set_player_input_enabled(true)
	$Interface/Hud.show()
	if not player_won and battle.player_creature.is_fainted():
		_wake_at_clinic("%s can no longer battle." % battle.player_creature.nickname)
		return
	if player_won:
		notice.text = "Encounter resolved. Companions: %d." % session.party.size()
	else:
		notice.text = "You withdrew safely."
	session.save()


## A lost battle costs nothing but the walk.
func _wake_at_clinic(reason: String) -> void:
	session.heal_party()
	world.place_player(ExplorationWorld.CLINIC_DOOR)
	notice.text = "You wake at the clinic. Your party is healed."
	session.save()
	dialogue.say("Doctor", [reason + " You were carried back here to rest.", "Everyone is well again. Take care out there."])


func _on_treat_requested() -> void:
	battle.resolve_treat_offer(session.inventory.remove_item(&"moss_biscuit") > 0)


func _on_creature_befriended(creature: CreatureInstance) -> void:
	session.add_friend(creature)


## The session owns the satchel and the screen shows a copy. When the player
## sorts it there, the session takes over the new order, which shows it again
## and so comes back here to be saved.
func _on_satchel_changed() -> void:
	if inventory.contents() == session.inventory.entries():
		session.save()
	else:
		session.inventory.replace_entries(inventory.contents())


func _show_satchel_contents() -> void:
	inventory.restore_contents(session.inventory.entries())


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
	session.save()


## The satchel covers the HUD while open, so show the result in both.
func _report_item_result(message: String) -> void:
	inventory.show_status(message)
	notice.text = message
	_item_result_shown = true


## The most recently befriended companion that can wear the accessory.
func _latest_wearer(item_id: StringName) -> CreatureInstance:
	for index in range(session.party.size() - 1, -1, -1):
		if session.party[index].can_wear(item_id):
			return session.party[index]
	return null


func _companion_named(species_name: String) -> CreatureInstance:
	for index in range(session.party.size() - 1, -1, -1):
		var companion := session.party[index]
		if companion != battle.player_creature and companion.definition.species_name == species_name:
			return companion
	return null


func _continue_from_save() -> void:
	if session.continue_game():
		_show_satchel_contents()
		world.place_player(session.player_position)
		var fighter := session.next_fighter()
		battle.set_player_creature(fighter if fighter != null else session.party[0])
		for companion in session.party:
			if not companion.cosmetics.is_empty():
				world.dress_creature(companion.definition.species_name, companion.cosmetics)
		notice.text = "Welcome back. Your journey continues."
	elif save_store != null and not save_store.notice.is_empty():
		notice.text = save_store.notice


func _on_save_failed(message: String) -> void:
	if inventory.visible:
		_report_item_result(message)
	else:
		notice.text = message
