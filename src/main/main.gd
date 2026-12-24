class_name Main
extends Node

@onready var world: ExplorationWorld = $ExplorationWorld
@onready var inventory: InventoryScreen = $Interface/InventoryScreen
@onready var party_screen: PartyScreen = $Interface/PartyScreen
@onready var battle: BattleScreen = $Interface/BattleScreen
@onready var progress: ProgressScreen = $Interface/ProgressScreen
@onready var dialogue: DialogueBox = $Interface/DialogueBox
@onready var prompt: PromptLabel = $Interface/Hud/Prompt
@onready var touch_controls: TouchControls = $TouchControls
@onready var notice: Label = $Interface/Hud/Notice

## Where the game is saved; null keeps nothing. Set it before adding Main to the
## tree to use another file.
var save_store: SaveStore
var session := GameSession.new()
## Keeps an item result on the HUD when the satchel closes.
var _item_result_shown := false
## Befriended in the battle that is still on; named when it is over.
var _new_friend: CreatureInstance


func _ready() -> void:
	if not OS.has_feature("web"):
		get_viewport().get_window().min_size = Vector2i(640, 360)
	inventory.hide()
	battle.battle_finished.connect(_on_battle_finished)
	battle.treat_requested.connect(_on_treat_requested)
	battle.creature_befriended.connect(_on_creature_befriended)
	inventory.close_requested.connect(_close_inventory)
	inventory.item_action_requested.connect(_on_item_action_requested)
	party_screen.session = session
	party_screen.dialogue = dialogue
	party_screen.close_requested.connect(_close_party)
	party_screen.wearer_chosen.connect(_on_wearer_chosen)
	dialogue.opened.connect(_update_player_input)
	dialogue.closed.connect(_update_player_input)
	world.encounter_requested.connect(_on_encounter_requested)
	world.sanctuary_requested.connect(_open_sanctuary)
	prompt.show_prompt("{move}  MOVE    {interact}  INTERACT    {open_inventory}  SATCHEL    {open_party}  PARTY")
	touch_controls.player = world.player
	touch_controls.needs_back = func() -> bool: return party_screen.visible and not dialogue.visible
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
	session.friends_changed.connect(_dress_world)
	progress.setup(session, dialogue, world)
	world.add_features(session, dialogue)


## Before the interface, where TAB would only move the focus.
func _input(event: InputEvent) -> void:
	if battle.visible or progress.visible or dialogue.visible:
		return
	if event.is_action_pressed("open_inventory"):
		_close_party()
		if inventory.visible:
			_close_inventory()
		else:
			_open_inventory()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("open_party"):
		inventory.hide()
		if party_screen.visible:
			_close_party()
		else:
			party_screen.open_party()
			_update_player_input()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if _is_covered():
		return
	if not world.try_interact():
		notice.text = "There is nothing close enough to interact with."


func _is_covered() -> bool:
	return inventory.visible or party_screen.visible or battle.visible or progress.visible or dialogue.visible


## The player walks only while nothing covers the world.
func _update_player_input() -> void:
	world.set_player_input_enabled(not _is_covered())


func _open_sanctuary() -> void:
	party_screen.open_sanctuary()
	_update_player_input()


func _close_party() -> void:
	party_screen.hide()
	_update_player_input()


func _open_inventory() -> void:
	inventory.show()
	world.set_player_input_enabled(false)


func _close_inventory() -> void:
	inventory.hide()
	_update_player_input()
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


func _on_battle_finished(player_won: bool) -> void:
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
	if _new_friend != null:
		_welcome_friend()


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
	_new_friend = creature
	session.add_friend(creature)


func _welcome_friend() -> void:
	var friend := _new_friend
	_new_friend = null
	var species := friend.definition.species_name
	friend.nickname = await dialogue.ask("%s is your friend now. What will you call it?" % species, friend.nickname)
	session.save()
	if session.sanctuary.has(friend):
		dialogue.say(friend.nickname, [
			"Your party is full, so %s goes ahead to the sanctuary beside the clinic." % friend.nickname
		])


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
	if not session.party.any(func(creature: CreatureInstance) -> bool: return creature.can_wear(item_id)):
		_report_item_result("No companion can wear %s yet. Befriend a Nokomon first." % definition.display_name)
		return
	inventory.hide()
	party_screen.open_wearer(definition)


## Back to the satchel, where the player began.
func _on_wearer_chosen(message: String) -> void:
	party_screen.hide()
	_open_inventory()
	if not message.is_empty():
		_report_item_result(message)


## The satchel covers the HUD while open, so show the result in both.
func _report_item_result(message: String) -> void:
	inventory.show_status(message)
	notice.text = message
	_item_result_shown = true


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
		_dress_world()
		notice.text = "Welcome back. Your journey continues."
	elif save_store != null and not save_store.notice.is_empty():
		notice.text = save_store.notice


## A creature in the world wears what the latest companion of its species wears.
func _dress_world() -> void:
	for definition in ContentCatalog.creatures():
		var worn := {}
		for companion in session.party:
			if companion.definition == definition:
				worn = companion.cosmetics
		world.dress_creature(definition.species_name, worn)


func _on_save_failed(message: String) -> void:
	if inventory.visible:
		_report_item_result(message)
	else:
		notice.text = message
