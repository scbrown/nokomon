class_name Main
extends Node

@onready var world: ExplorationWorld = $ExplorationWorld
@onready var inventory: InventoryScreen = $Interface/InventoryScreen
@onready var party_screen: PartyScreen = $Interface/PartyScreen
@onready var battle: BattleScreen = $Interface/BattleScreen
@onready var journal: JournalScreen = $Interface/JournalScreen
@onready var progress: ProgressScreen = $Interface/ProgressScreen
@onready var dialogue: DialogueBox = $Interface/DialogueBox
@onready var prompt: KeyLine = $Interface/Hud/Prompt
@onready var touch_controls: TouchControls = $TouchControls
@onready var notice: NoticeLine = $Interface/Hud/Notice
@onready var pause: PauseMenu = $Interface/PauseMenu

## The fact that the player was told how to look at the party and dress a friend.
const PARTY_EXPLAINED := &"party_explained"
const NOTHING_NEAR := "There is nothing close enough to interact with."
## The fact that a battle has said how its text goes on.
const PACE_EXPLAINED := &"battle_pace_explained"
## What winning these battles changes for good.
const VICTORIES: Dictionary[BattleState.Kind, StringName] = {
	BattleState.Kind.RIVAL: &"rival_beaten", BattleState.Kind.GUARDIAN: &"guardian_calmed",
}

## So long a walk may go without a save. Whatever happens is saved at once; this is for
## the place and the time of day when somebody simply closes the game.
const WALK_SECONDS := 10.0
## Whoever has stopped is saved there, but not more often than this. A browser says nothing
## when its tab is closed.
const STOP_SECONDS := 1.0

## Where the game is saved; null keeps nothing. Set it before adding Main to the
## tree to use another file.
var save_store: SaveStore
var session := GameSession.new()
## Keeps an item result on the HUD when the satchel closes.
var _item_result_shown := false
## Whoever is asked who wears something was in the world before, and not in the satchel.
var _asked_in_world := false
## Seconds in which the player could walk since the last save.
var _walked := 0.0
## False once a save has failed: the player knows, and need not hear it every few seconds.
var _saves_walks := true


func _ready() -> void:
	inventory.hide()
	inventory.close_requested.connect(_close_inventory)
	inventory.item_action_requested.connect(_on_item_action_requested)
	party_screen.session = session
	party_screen.dialogue = dialogue
	party_screen.close_requested.connect(_close_party)
	party_screen.wearer_chosen.connect(_on_wearer_chosen)
	journal.session = session
	journal.close_requested.connect(_close_journal)
	dialogue.session = session
	dialogue.who_talks = func() -> Array[Rect2]:
		var is_world_covered := battle.visible or progress.visible or party_screen.visible or inventory.visible or journal.visible
		return [] as Array[Rect2] if is_world_covered else world.who_talks()
	dialogue.opened.connect(_update_player_input)
	dialogue.opened.connect(func() -> void: world.player.make_room())
	dialogue.closed.connect(_update_player_input)
	world.battle_runner = _run_battle
	world.friendship_rewarder = _reward_friendship
	world.sanctuary_requested.connect(_open_sanctuary)
	world.outfit_requested.connect(_ask_for_wearer)
	pause.visibility_changed.connect(func() -> void:
		if pause.visible:
			prompt.note_used(&"pause")
	)
	world.friend_welcomed.connect(_explain_party)
	touch_controls.player = world.player
	touch_controls.needs_back = func() -> bool: return party_screen.visible and not dialogue.visible
	# Only the running game uses the player's save. A test or tool that adds this
	# scene itself is not the current scene, so it cannot touch that file.
	if save_store == null and get_tree().current_scene == self:
		save_store = SaveStore.new()
	session.store = save_store
	if save_store != null:
		Settings.open(save_store.path)
		Packs.open(save_store.path)
	session.saving.connect(func() -> void:
		session.player_position = world.player.position
		_walked = 0.0
	)
	session.save_failed.connect(_on_save_failed)
	session.party.append(CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5))
	session.inventory.replace_entries(inventory.contents())
	var has_continued := _continue_from_save()
	session.note_friends()
	session.journal.noted.connect(notice.add)
	session.told.connect(notice.add)
	session.inventory.changed.connect(_show_satchel_contents)
	inventory.contents_changed.connect(_on_satchel_changed)
	progress.setup(session, dialogue, world)
	notice.setup(session, world)
	prompt.setup(session, world, touch_controls)
	pause.setup(session, world)
	world.add_features(session, dialogue)
	BugReporter.describe = _describe_for_report
	BugReporter.can_show_answer = _can_show_answer
	BugReporter.touch_pause = touch_controls.button_rect.bind(&"pause")
	BugReporter.on_touch_control = touch_controls.is_on_control
	battle._chosen.connect(BugReporter.note_battle)
	BugReporter.begin("load" if has_continued else "new_game", session.snapshot(world.player.position))


func _process(delta: float) -> void:
	if world.player.input_enabled:
		_walked += delta
		var has_stopped := world.player.velocity == Vector2.ZERO and world.player.position != session.player_position
		if _walked >= (STOP_SECONDS if has_stopped else WALK_SECONDS):
			_save_walk()


## The window closes, or the browser shows another page and may never come back to this.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		if is_node_ready() and _walked > 0.0:
			_save_walk()


## Not before the familiar has its name: without a save the opening scene comes again.
func _save_walk() -> void:
	if _saves_walks and not session.familiar.called().is_empty():
		session.save()


## Before the interface, where TAB would only move the focus.
func _input(event: InputEvent) -> void:
	if battle.visible or progress.visible or dialogue.visible:
		return
	if event.is_action_pressed("open_inventory"):
		journal.hide()
		_close_party()
		if inventory.visible:
			_close_inventory()
		else:
			_open_inventory()
			prompt.note_used(&"open_inventory")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("open_party"):
		inventory.hide()
		journal.hide()
		if party_screen.visible:
			_close_party()
		else:
			party_screen.open_party()
			prompt.note_used(&"open_party")
			Sound.play(&"world/satchel")
			_update_player_input()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	# While somebody bows or a door opens another text would let the player go too early.
	if _is_covered() or not world.player.input_enabled:
		return
	if world.try_interact():
		prompt.note_used(&"interact")
		return
	# With nothing at hand, the key cuts the guide's hint short.
	if Sound.spoken_line().is_empty():
		notice.text = NOTHING_NEAR
	else:
		Sound.stop_speaking()


func _is_covered() -> bool:
	return inventory.visible or journal.visible or party_screen.visible or battle.visible or progress.visible or dialogue.visible


## The player walks only while nothing covers the world. Whatever covers it proves that
## something was near.
func _update_player_input() -> void:
	if _is_covered() and notice.text == NOTHING_NEAR:
		notice.text = ""
	world.set_player_input_enabled(not _is_covered())


func _open_sanctuary() -> void:
	party_screen.open_sanctuary()
	_update_player_input()


func _ask_for_wearer(item_id: StringName) -> void:
	_asked_in_world = true
	party_screen.open_wearer(ContentCatalog.item(item_id))
	_update_player_input()


func _close_party() -> void:
	party_screen.hide()
	_update_player_input()


## Back to the satchel, where it was opened.
func _close_journal() -> void:
	journal.hide()
	_open_inventory()


func _open_inventory() -> void:
	inventory.show()
	Sound.play(&"world/satchel")
	inventory.show_status(StoryGuide.line(session.party, session.world_state, world.player.position))
	world.set_player_input_enabled(false)


func _close_inventory() -> void:
	inventory.hide()
	Sound.play(&"world/satchel", 0.85)
	_update_player_input()
	if not _item_result_shown:
		notice.text = "Satchel closed."
	_item_result_shown = false


## Every battle in the game goes through here, see ExplorationWorld.battle().
func _run_battle(opponents: Array[CreatureInstance], kind: BattleState.Kind) -> StringName:
	if session.next_fighter() == null:
		_wake_at_clinic("Nobody in your party can battle.")
		return &"lost"
	session.in_battle = true
	world.set_player_input_enabled(false)
	$Interface/Hud.hide()
	battle.clock = session.clock
	battle.teaches_pace = not session.world_state.get_fact(PACE_EXPLAINED)
	session.world_state.set_fact(PACE_EXPLAINED, true)
	battle.words_to_begin = Telling.battle_begins(session, kind, opponents[0].definition.id)
	battle.words_for_spent = Telling.words_for_spent(session.world_state)
	BugReporter.begin("battle", session.snapshot(world.player.position), _battle_for_report(opponents, kind))
	var result: StringName = await battle.fight(session.party, opponents, kind, session.inventory, world.battle_place())
	session.in_battle = false
	if battle.words_for_spent.is_empty():
		Telling.note_spent(session.world_state)
	session.journal.note_battle(battle.fought, battle.faced, kind, world.battle_place())
	await _settle_battle(result, kind, opponents)
	return result


## What a battle leaves behind, before the player may walk again.
func _settle_battle(result: StringName, kind: BattleState.Kind, opponents: Array[CreatureInstance]) -> void:
	match result:
		&"befriended":
			var friend := opponents[0]
			var joined := session.add_friend(friend)
			notice.text = "%s %s." % [
				friend.nickname, "joins your party" if joined else "goes ahead to the sanctuary behind the clinic"
			]
		&"won":
			notice.text = "You have won the battle."
			# Now, so that it is in the same save as the EXP.
			if VICTORIES.has(kind):
				session.world_state.set_fact(VICTORIES[kind], true)
			elif kind == BattleState.Kind.WILD:
				Habitats.note_beaten(session, world.player.position, opponents[0].definition.id)
		&"withdrawn":
			notice.text = "You withdrew safely."
	if result == &"won" or result == &"befriended":
		await progress.after_battle(battle.fought, opponents, kind)
	_update_player_input()
	$Interface/Hud.show()
	if result == &"lost":
		var beaten := opponents.filter(func(creature: CreatureInstance) -> bool: return creature.is_fainted())
		_wake_at_clinic("Nobody in your party could go on.", beaten)
	else:
		session.save()
	if result == &"befriended":
		await _welcome_friend(opponents[0])


## Befriending gives the same EXP as a battle won. Nobody fought for this friend, so
## the one who leads gets what a fighter would.
func _reward_friendship(friend: CreatureInstance) -> void:
	var leading: Array[CreatureInstance] = []
	var leader := session.next_fighter()
	if leader != null:
		leading.append(leader)
	$Interface/Hud.hide()
	await progress.after_battle(leading, [friend], BattleState.Kind.WILD, "A NEW FRIEND")
	_update_player_input()
	$Interface/Hud.show()


## A lost battle costs nothing but the walk. It brings no EXP either, because everybody
## has fainted. Whoever has `beaten` somebody all the same hears why.
func _wake_at_clinic(reason: String, beaten: Array[CreatureInstance] = []) -> void:
	session.heal_party()
	world.get_node("Clinic").wake_up()
	notice.text = "You wake at the clinic. Your party is healed."
	session.save()
	var lines: PackedStringArray = [reason + " You were carried back here to rest."]
	if not beaten.is_empty():
		var names := " and ".join(beaten.map(func(creature: CreatureInstance) -> String: return creature.nickname))
		lines.append("So you did beat %s. But whoever faints remembers little of a battle, so there is no EXP for it." % names)
	lines.append("Everyone is well again. Take care out there.")
	dialogue.say("Doctor", lines)


func _welcome_friend(friend: CreatureInstance) -> void:
	var species := friend.definition.species_name
	friend.nickname = await dialogue.ask("%s is your friend now. What will you call it?" % species, friend.nickname)
	session.save()
	if session.sanctuary.has(friend):
		await dialogue.say(friend.nickname, [
			"Your party is full, so %s goes ahead to the sanctuary behind the clinic." % friend.nickname
		])
	_explain_party()


## Said once in a game, after the first friend that food has won over.
func _explain_party() -> void:
	if session.world_state.get_fact(PARTY_EXPLAINED):
		return
	session.world_state.set_fact(PARTY_EXPLAINED, true)
	session.save()
	dialogue.say("", [
		Prompts.fill("Press {open_party} to look at your party.") + " There you choose who leads and which moves each friend uses.",
		"OUTFIT puts something from your satchel on a friend, or on %s. It is for looks only." % session.familiar.called(),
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
	if definition == null:
		return
	if item_id == FieldJournal.ITEM:
		inventory.hide()
		Sound.play(&"world/satchel", 1.15)
		journal.place = world.player.position
		journal.near = world.species_near(world.player.position)
		journal.open()
		return
	if item_id == ItemUse.LETTER:
		inventory.hide()
		await world.get_node("Clinic").read_letter()
		_open_inventory()
		return
	if definition.category != InventoryItemDefinition.Category.COSMETICS:
		_report_item_result(ItemUse.answer(definition, session.world_state, world.player.position))
		return
	inventory.hide()
	_asked_in_world = false
	party_screen.open_wearer(definition)


## Back to where the player began: the world or the satchel.
func _on_wearer_chosen(message: String) -> void:
	if _asked_in_world:
		_close_party()
		notice.text = message if not message.is_empty() else "It waits in your satchel."
		return
	party_screen.hide()
	_open_inventory()
	if not message.is_empty():
		_report_item_result(message)


## The satchel covers the HUD while open, so show the result in both.
func _report_item_result(message: String) -> void:
	inventory.show_status(message)
	notice.text = message
	_item_result_shown = true


## Whether a saved game was taken up.
func _continue_from_save() -> bool:
	if session.continue_game():
		_show_satchel_contents()
		world.place_player(session.player_position)
		notice.text = _welcome() if save_store.notice.is_empty() else save_store.notice
		return true
	if save_store != null and not save_store.notice.is_empty():
		notice.text = save_store.notice
	return false


## Whoever played with a pack hears that it is not there now. The game itself is the same.
func _welcome() -> String:
	match session.missing_packs.size():
		0:
			return "Welcome back. Your journey continues."
		1:
			return "Welcome back. The pack %s is not on now." % session.missing_packs[0]
	return "Welcome back. %d of your packs are not on now." % session.missing_packs.size()


func _on_save_failed(message: String) -> void:
	_saves_walks = false
	if inventory.visible:
		_report_item_result(message)
	else:
		notice.text = message


# --- For a bug report, see BugReporter ---


## What a battle begins with: who fights whom, and how.
func _battle_for_report(opponents: Array[CreatureInstance], kind: BattleState.Kind) -> Dictionary:
	var fighters := SaveData.new()
	fighters.party = session.party
	fighters.sanctuary = opponents
	fighters.region = ExplorationWorld.REGION_ID
	return {"kind": kind, "place": String(world.battle_place()), "creatures": fighters.encode()}


func _describe_for_report() -> Dictionary:
	var at := world.player.position
	var now := {"save": session.snapshot(at), "battle": null}
	if battle.visible and battle.state != null:
		var shown := ReportFormat.battle_summary(battle.state)
		shown["choosing"] = battle.menu.get_child_count() > 0
		var focused := get_viewport().gui_get_focus_owner()
		shown["focus"] = String(focused.name) if focused != null and battle.is_ancestor_of(focused) else ""
		now.battle = shown
	return {
		"place": {"region": String(ExplorationWorld.REGION_ID), "position": [at.x, at.y], "screen": _screen_for_report()},
		"now": now,
	}


func _can_show_answer() -> bool:
	return world.player.input_enabled and not pause.visible and not _is_covered()


func _screen_for_report() -> String:
	for shown: Array in [
		[battle, "battle"], [dialogue, "talk"], [progress, "progress"], [inventory, "satchel"],
		[party_screen, "party"], [journal, "journal"], [pause, "pause"],
	]:
		if shown[0].visible:
			return shown[1]
	return "world"
