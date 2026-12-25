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
	_test_places()
	_test_cosmetics()
	_test_two_pairs()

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


func _test_places() -> void:
	var session := GameSession.new()
	var changes: Array[int] = [0]
	session.friends_changed.connect(func() -> void: changes[0] += 1)
	for level in range(1, 9):
		session.add_friend(CreatureInstance.new(MOSSLING, level))
	_expect(changes[0] == 8, "each new friend is announced")
	_expect(_levels(session.party) == [1, 2, 3, 4, 5, 6] and _levels(session.sanctuary) == [7, 8], "two went ahead")

	session.swap_places(0, 3)
	_expect(_levels(session.party) == [4, 2, 3, 1, 5, 6] and session.next_fighter().level == 4, "the first one leads")

	session.party[1].receive_damage(9)
	session.party[1].status = &"poisoned"
	_expect(session.exchange(1, 0), "a member and a friend change places")
	_expect(_levels(session.party) == [4, 7, 3, 1, 5, 6] and _levels(session.sanctuary) == [2, 8], "both keep the place")
	var resting := session.sanctuary[0]
	_expect(resting.current_hp == resting.max_hp() and resting.status.is_empty(), "whoever stays rests")
	_expect(not session.exchange(6, 0) and session.party.size() == 6, "a seventh does not fit")
	_expect(session.exchange(5, 2) and _levels(session.sanctuary) == [2, 8, 6], "one stays, nobody comes")
	_expect(session.exchange(5, 1) and _levels(session.party) == [4, 7, 3, 1, 5, 8], "one comes along")

	# Someone who can battle always stays.
	while session.party.size() > 2:
		session.exchange(0, session.sanctuary.size())
	session.party[0].receive_damage(999)
	var before := _levels(session.party)
	changes[0] = 0
	_expect(not session.exchange(1, session.sanctuary.size()), "the last one who can battle stays")
	_expect(_levels(session.party) == before and changes[0] == 0, "and nothing has changed")
	_expect(session.exchange(1, 0), "unless another who can battle comes")
	_expect(session.exchange(0, session.sanctuary.size()), "a fainted one may stay")
	_expect(session.party.size() == 1 and not session.exchange(0, session.sanctuary.size()), "the party is never empty")


func _test_cosmetics() -> void:
	var session := GameSession.new()
	for index in 7:
		session.add_friend(CreatureInstance.new(MOSSLING, index + 1))
	var first := session.party[0]
	var away := session.sanctuary[0]
	_expect(session.wearer_of(&"copper_goggles") == null, "nobody wears the goggles")
	_expect(session.dress(first, &"copper_goggles") and session.dress(first, &"green_neckerchief"), "head and neck")
	_expect(session.wearer_of(&"copper_goggles") == first, "the wearer")
	_expect(session.dress(away, &"copper_goggles"), "a friend in the sanctuary puts them on")
	_expect(session.wearer_of(&"copper_goggles") == away, "one friend at a time")
	_expect(first.cosmetics == {&"neck": &"green_neckerchief"}, "only the goggles came off")
	session.undress(first, &"neck")
	_expect(first.cosmetics.is_empty(), "taken off")
	var guardian := CreatureInstance.new(ContentCatalog.creature(&"antlermoth"), 5)
	_expect(not session.dress(guardian, &"copper_goggles") and session.wearer_of(&"copper_goggles") == away, "refused without a place for it")

	# The familiar shares the same things, and its outfit is saved.
	_expect(session.dress(session.familiar, &"copper_goggles") and away.cosmetics.is_empty(), "the familiar takes the goggles")
	_expect(session.wearer_of(&"copper_goggles") == session.familiar, "and is their wearer")
	session.dress(session.familiar, &"knitted_scarf")
	_expect(Familiar.new(session.world_state).cosmetics == {&"head": &"copper_goggles", &"neck": &"knitted_scarf"}, "kept in the world state")
	_expect(session.party.size() == 6 and session.sanctuary.size() == 1, "without a place in the party")
	session.undress(session.familiar, &"neck")
	_expect(Familiar.new(session.world_state).cosmetics.size() == 1, "taken off")
	session.dress(away, &"copper_goggles")
	_expect(session.familiar.cosmetics.is_empty() and Familiar.new(session.world_state).cosmetics.is_empty(), "and given up")
	var odd := WorldState.new()
	odd.set_fact(&"familiar_head", "crown")
	odd.set_fact(&"familiar_neck", "bowler_hat")
	_expect(Familiar.new(odd).cosmetics.is_empty(), "nothing unknown, and nothing on the wrong point")

	# An older save, where two friends wear the same goggles.
	first.wear(&"copper_goggles")
	var folder := DirAccess.create_temp("nokomon_doubles_test")
	session.store = SaveStore.new(folder.get_current_dir().path_join("save.json"))
	session.save()
	var next := GameSession.new()
	next.store = session.store
	_expect(next.continue_game(), "continued")
	_expect(next.party[0].cosmetics.is_empty() and next.sanctuary[0].cosmetics.size() == 1, "the latest friend keeps them")


## As many can wear an accessory at a time as the satchel holds of it: with two pairs of
## spectacles the familiar and a friend, or two friends. One comes off somebody only when all
## are in use. Undressing, exchanging places and saving keep the second pair where it is.
func _test_two_pairs() -> void:
	const SPECTACLES := &"railway_spectacles"
	var session := GameSession.new()
	for index in 7:
		session.add_friend(CreatureInstance.new(MOSSLING, index + 1))
	var first := session.party[0]
	var second := session.party[1]
	var point := AttachmentPoints.accessory_point(SPECTACLES)
	var pair := ContentCatalog.item(SPECTACLES)
	session.inventory.add_item(pair)
	_expect(session.dress(session.familiar, SPECTACLES) and session.dress(first, SPECTACLES), "one pair: worn")
	_expect(session.wearers_of(SPECTACLES) == ([first] as Array[Wearer]) and session.familiar.cosmetics.is_empty(), "one pair, one at a time")
	session.inventory.add_item(pair)
	_expect(session.pairs_of(SPECTACLES) == 2, "two pairs in the satchel")
	_expect(session.giving_up(session.familiar, SPECTACLES) == null, "nobody has to give up the second pair")
	_expect(session.dress(session.familiar, SPECTACLES) and first.cosmetics.get(point) == SPECTACLES, "the familiar and a friend wear a pair each")
	_expect(session.wearers_of(SPECTACLES).size() == 2 and session.wearer_of(SPECTACLES) != null, "two wearers")
	_expect(session.giving_up(second, SPECTACLES) == session.familiar, "with both in use, somebody gives one up")
	_expect(session.dress(second, SPECTACLES) and session.familiar.cosmetics.is_empty(), "and only then")
	_expect(first.cosmetics.get(point) == SPECTACLES and second.cosmetics.get(point) == SPECTACLES, "two friends wear a pair each")
	_expect(session.giving_up(first, SPECTACLES) == null and session.giving_up(second, SPECTACLES) == null, "whoever wears one gives nothing up")
	session.undress(first, point)
	_expect(session.wearers_of(SPECTACLES) == ([second] as Array[Wearer]), "one taken off, the other stays on")
	_expect(session.exchange(1, 0) and session.sanctuary.has(second) and second.cosmetics.get(point) == SPECTACLES, "a friend who goes to the sanctuary keeps them on")
	_expect(session.dress(first, SPECTACLES) and session.wearers_of(SPECTACLES).size() == 2, "and the other pair is free again")
	var folder := DirAccess.create_temp("nokomon_pairs_test")
	session.store = SaveStore.new(folder.get_current_dir().path_join("save.json"))
	session.save()
	var next := GameSession.new()
	next.store = session.store
	_expect(next.continue_game(), "continued")
	_expect(next.wearers_of(SPECTACLES).size() == 2, "both pairs are worn after loading: %d" % next.wearers_of(SPECTACLES).size())
	# A save in which three wear what there are two of: the latest two keep them.
	session.familiar.wear(SPECTACLES)
	session.save()
	next = GameSession.new()
	next.store = session.store
	_expect(next.continue_game(), "continued again")
	_expect(next.familiar.cosmetics.is_empty() and next.wearers_of(SPECTACLES).size() == 2, "three for two pairs: the latest two keep them")


func _levels(creatures: Array[CreatureInstance]) -> Array:
	return creatures.map(func(creature: CreatureInstance) -> int: return creature.level)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
