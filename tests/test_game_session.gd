extends SceneTree

const AMPUST: CreatureDefinition = preload("res://src/data/creatures/ampust.tres")
const MOSSLING: CreatureDefinition = preload("res://src/data/creatures/mossling.tres")

var failures := 0
var _session: GameSession


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var session := GameSession.new()
	for index in GameSession.MAX_PARTY_SIZE:
		_expect(session.add_friend(CreatureInstance.new(MOSSLING, 3)), "there is room in the party")
	var seventh := CreatureInstance.new(AMPUST, 5)
	_expect(not session.add_friend(seventh), "a full party sends a friend to the sanctuary")
	_expect(session.sanctuary == [seventh] and session.party.size() == 6, "the seventh friend is kept")

	# Who battles, and who needs care.
	_expect(not session.needs_care(), "a new party is healthy")
	_expect(session.next_fighter() == session.party[0], "the first creature battles")
	session.party[0].receive_damage(999)
	_expect(session.next_fighter() == session.party[1], "a fainted creature is passed over")
	_expect(session.needs_care(), "a fainted creature needs care")
	for creature in session.party:
		creature.receive_damage(999)
	_expect(session.next_fighter() == null, "nobody can battle")
	session.heal_party()
	_expect(not session.needs_care(), "everyone is healed")
	for creature in session.party:
		_expect(creature.current_hp == creature.max_hp(), "full HP")

	session.party[5].status = &"poisoned"
	_expect(session.needs_care(), "a status needs care at full HP")
	session.heal_party()
	_expect(session.party[5].status.is_empty() and not session.needs_care(), "the status is cured")

	_expect(not session.continue_game() and not session.save(), "without a store nothing is loaded or saved")
	_test_saving(session)

	var state := WorldState.new()
	state.set_fact(&"pool_snags_cleared", 2)
	state.set_fact(&"familiar_name", "Wick")
	var read := WorldState.decode(JSON.parse_string(JSON.stringify(state.encode())))
	_expect(read.encode() == state.encode(), "world facts survive a trip through JSON")
	_expect(read.get_fact(&"rival_beaten") == false, "an unknown fact is false")

	print("game session: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_saving(session: GameSession) -> void:
	var folder := DirAccess.create_temp("nokomon_session_test")
	var path := folder.get_current_dir().path_join("save.json")
	session.store = SaveStore.new(path)
	# Through a member: a session whose own signal holds it is never freed.
	_session = session
	session.saving.connect(func() -> void: _session.player_position = Vector2(70, 90))
	session.world_state.set_fact(&"rival_beaten", true)
	session.in_battle = true
	_expect(not session.save() and not FileAccess.file_exists(path), "nothing is saved during a battle")
	session.in_battle = false
	_expect(session.save(), "saved")

	var next := GameSession.new()
	next.store = SaveStore.new(path)
	_expect(next.continue_game(), "continued")
	_session = null
	_expect(next.party.size() == 6 and next.player_position == Vector2(70, 90), "party and place are kept")
	_expect(next.sanctuary.size() == 1 and next.sanctuary[0].definition == AMPUST, "the sanctuary is kept")
	_expect(next.world_state.get_fact(&"rival_beaten") == true, "world facts are kept")

	var messages: Array[String] = []
	next.save_failed.connect(func(message: String) -> void: messages.append(message))
	next.store = SaveStore.new(path.get_base_dir().path_join("missing/save.json"))
	_expect(not next.save() and messages.size() == 1, "a failed save is reported")


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
