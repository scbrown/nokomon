extends SceneTree
## One test for each battle rule of docs/book/src/making/battle-rules.md and for each status.

const WILD := BattleState.Kind.WILD
const RIVAL := BattleState.Kind.RIVAL
const GUARDIAN := BattleState.Kind.GUARDIAN

var failures := 0
## Species ID -> a copy of it that grows evenly, see _creature().
var _even: Dictionary[StringName, CreatureDefinition] = {}


func _init() -> void:
	_test_actions()
	_test_withdrawing_goes_first()
	_test_switching_goes_before_moves()
	_test_priority_before_speed()
	_test_speed_and_ties()
	_test_damage_uses_affinity_level_and_stage()
	_test_stages_stop_at_three_and_end_on_leaving()
	_test_scorched()
	_test_poisoned()
	_test_soaked()
	_test_rooted()
	_test_dazed()
	_test_drowsy()
	_test_one_status_at_a_time()
	_test_statuses_after_the_battle()
	_test_damage_traits()
	_test_immunity_trait()
	_test_enter_trait()
	_test_turn_end_trait()
	_test_heal_and_cleanse()
	_test_guard()
	_test_counter()
	_test_punish_switch()
	_test_fresh()
	_test_calling_back()
	_test_hurry()
	_test_welcome()
	_test_free_replacement()
	_test_whole_parties()
	_test_offering_food()
	_test_opponent_choice()
	_test_intent_is_kept()
	_test_wild_ones_do_not_recover()
	print("battle engine: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_actions() -> void:
	var fainted := _creature(&"mossling", 5)
	fainted.current_hp = 0
	var battle := BattleState.create([_creature(&"ampust", 5), fainted, _creature(&"gloamoth", 5)], [_creature(&"mossling", 4)], WILD)
	_expect_equal(
		str(battle.available_actions(0)),
		"[move wraith_pounce, move locust_rasp, move tomb_dust, move shed_husk, switch to 2, offer, withdraw]",
		"moves, whoever can come in, food and withdrawing"
	)
	_expect_equal(battle.available_actions(1).size(), 4, "the opponent has only its moves")
	var before := str(battle.to_dict())
	for action: BattleAction in [
		BattleAction.use_move(&"leaf_flick"), BattleAction.switch_to(0), BattleAction.switch_to(1), BattleAction.switch_to(9),
	]:
		_expect_equal(battle.submit(action), [], "%s is refused" % action)
	_expect_equal(battle.replace_fainted(2), [], "nobody needs replacing")
	_expect_equal(str(battle.to_dict()), before, "a refused action changes nothing")
	for kind: BattleState.Kind in [RIVAL, GUARDIAN]:
		battle = BattleState.create([_creature(&"ampust", 5)], [_creature(&"mossling", 4)], kind)
		_expect_equal(battle.available_actions(0).size(), 4, "no food and no withdrawing in battle kind %d" % kind)
		_expect_equal(battle.submit(BattleAction.withdraw()), [], "withdrawing is refused")
		_expect_equal(battle.submit(BattleAction.offer()), [], "food is refused")


func _test_withdrawing_goes_first() -> void:
	var slow := _creature(&"srmimilghel", 1)
	var battle := BattleState.create([slow], [_creature(&"gloamoth", 9, [&"lamp_rush", &"lullwing"])], WILD)
	_expect_equal(_kinds(battle.submit(BattleAction.withdraw())), ["ended"], "nothing happens before it")
	_expect(battle.result() == &"withdrawn" and slow.current_hp == slow.max_hp(), "withdrawn without a scratch")
	_expect_equal(battle.available_actions(0), [], "nothing to do after the end")
	_expect_equal(battle.enemy_intent(), &"", "and no intent")


func _test_switching_goes_before_moves() -> void:
	var leaver := _creature(&"ampust", 5)
	var battle := BattleState.create(
		[leaver, _creature(&"cindervole", 5)], [_creature(&"gloamoth", 9, [&"lamp_rush", &"dew_rest"])], WILD
	)
	var events := battle.submit(BattleAction.switch_to(1))
	_expect_equal(_kinds(events), ["left", "entered", "move", "damage"], "even before a quick move")
	_expect(leaver.current_hp == leaver.max_hp() and _first(events, &"damage", 0).amount > 0, "the new one is hit")
	_expect_equal(battle.active(0).definition.id, &"cindervole", "it is on the field")


func _test_priority_before_speed() -> void:
	var slow := _creature(&"srmimilghel", 5, [&"gravel_spit", &"loam_shove", &"settle_in"])
	var battle := BattleState.create([slow], [_creature(&"ampust", 5, [&"wraith_pounce", &"dew_rest"])], WILD)
	_expect_equal(_movers(battle.submit(BattleAction.use_move(&"loam_shove"))), [1, 0], "the faster one first")
	_expect_equal(_movers(battle.submit(BattleAction.use_move(&"gravel_spit"))), [0, 1], "priority 1 beats speed")


func _test_speed_and_ties() -> void:
	for levels: Array in [[5, 5, [0, 1]], [5, 6, [1, 0]], [6, 5, [0, 1]]]:
		var battle := BattleState.create(
			[_creature(&"mossling", levels[0], [&"leaf_flick", &"dew_rest"])],
			[_creature(&"cindervole", levels[1], [&"scamper", &"dew_rest"])], WILD
		)
		# Both species have speed 8. Scamper has priority, so give it away.
		battle.active(1).learn(&"soot_kick")
		battle.active(1).equip([&"soot_kick", &"dew_rest"])
		_expect_equal(_movers(battle.submit(BattleAction.use_move(&"leaf_flick"))), levels[2], "levels %s" % [levels])
	# Burrs lower speed, so the tie of the first turn is lost in the second.
	var tied := BattleState.create(
		[_creature(&"mossling", 5)], [_creature(&"cindervole", 5, [&"burr_toss", &"dew_rest"])], WILD
	)
	_expect_equal(_movers(tied.submit(BattleAction.use_move(&"leaf_flick"))), [0, 1], "the player on a tie")
	_expect_equal(_movers(tied.submit(BattleAction.use_move(&"leaf_flick"))), [1, 0], "stages count for speed")


func _test_damage_uses_affinity_level_and_stage() -> void:
	# Loam Shove 10, Earth; Srmimilghel attack 11 + 5; Mossling defense 9 + 5.
	var target := _creature(&"mossling", 5, [&"stump_bump", &"dew_rest"])
	var battle := BattleState.create([_creature(&"srmimilghel", 5, [&"loam_shove", &"stoke"])], [target], WILD)
	_expect_equal(_first(battle.submit(BattleAction.use_move(&"loam_shove")), &"damage", 1).amount, 12, "10 + 16 - 14")
	battle.submit(BattleAction.use_move(&"stoke"))
	target.current_hp = target.max_hp()
	_expect_equal(_first(battle.submit(BattleAction.use_move(&"loam_shove")), &"damage", 1).amount, 18, "12 x 1.5")
	# Ember Nip 9 + 10 + 5 - 14, twice for Fire on Plant.
	battle = BattleState.create([_creature(&"cindervole", 5)], [_creature(&"mossling", 5)], WILD)
	var data: Dictionary = _first(battle.submit(BattleAction.use_move(&"ember_nip")), &"damage", 1)
	_expect(data.amount == 20 and data.effectiveness == 2.0, "affinity doubles it: %s" % data)


func _test_stages_stop_at_three_and_end_on_leaving() -> void:
	var enemy := _creature(&"mirewarden", 20, [&"reed_lash", &"dew_rest"])
	var friend := _creature(&"cindervole", 30)
	var battle := BattleState.create([friend, _creature(&"kilnvole", 30)], [enemy], WILD)
	var changes := []
	for turn in 4:
		friend.current_hp = friend.max_hp()
		var data: Dictionary = _first(battle.submit(BattleAction.use_move(&"stoke")), &"stage", 0)
		changes.append([data.stat, data.change, data.stage])
	_expect_equal(changes, [["attack", 1, 1], ["attack", 1, 2], ["attack", 1, 3], ["attack", 0, 3]], "three stages at most")
	battle.submit(BattleAction.switch_to(1))
	battle.submit(BattleAction.switch_to(0))
	var data: Dictionary = _first(battle.submit(BattleAction.use_move(&"stoke")), &"stage", 0)
	_expect_equal(data.stage, 1, "back to nothing after leaving the field")


func _test_scorched() -> void:
	var enemy := _creature(&"mossling", 5, [&"stump_bump", &"dew_rest"])
	var battle := BattleState.create([_creature(&"kilnvole", 5, [&"firebox_breath", &"stoke"])], [enemy], RIVAL)
	enemy.status = &"scorched"
	enemy.current_hp = 30
	var events := battle.submit(BattleAction.use_move(&"stoke"))
	# Stump Bump 8 + 15 - 16 would be 7.
	_expect_equal(_first(events, &"damage", 0).amount, 5, "three quarters of the damage")
	_expect_equal(_first(events, &"damage", 1), {"amount": 3, "hp": 29, "cause": &"scorched", "effectiveness": 1.0, "weakness": &""}, "a twelfth of 38, after 2 from Dew Drinker")
	for turn in 4:
		events = battle.submit(BattleAction.use_move(&"stoke"))
		_expect_equal(_last(events, &"damage", 1).amount, 3, "the same each turn")
	_expect_equal(enemy.status, &"scorched", "it does not end by itself")


func _test_poisoned() -> void:
	var enemy := _creature(&"mirewarden", 10, [&"reed_lash", &"dew_rest"])
	var friend := _creature(&"srmimilghel", 30, [&"loam_shove", &"scale_dust", &"settle_in"])
	var battle := BattleState.create([friend, _creature(&"mossbarrow", 30)], [enemy], RIVAL)
	var losses := []
	losses.append(_last(battle.submit(BattleAction.use_move(&"scale_dust")), &"damage", 1).amount)
	for turn in 5:
		enemy.current_hp = enemy.max_hp()
		losses.append(_last(battle.submit(BattleAction.use_move(&"settle_in")), &"damage", 1).amount)
	_expect_equal(losses, [4, 8, 12, 16, 16, 16], "1/16 of 64, then more, at most 4/16")
	# On the bench it takes nothing, and it does not start again from 1/16.
	var sick := _creature(&"mirewarden", 10)
	sick.status = &"poisoned"
	battle = BattleState.create([sick, _creature(&"mossbarrow", 30)], [_creature(&"mossling", 1)], RIVAL)
	losses = [_last(battle.submit(BattleAction.use_move(&"still_pool")), &"status_ended", 0).get("status")]
	_expect_equal(losses, [&"poisoned"], "it can be cleansed")
	sick.status = &"poisoned"
	losses = [_last(battle.submit(BattleAction.use_move(&"brook_spout")), &"damage", 0).amount]
	battle.submit(BattleAction.switch_to(1))
	var on_bench := sick.current_hp
	battle.submit(BattleAction.use_move(&"old_growth"))
	_expect_equal(sick.current_hp, on_bench, "nothing is lost on the bench")
	losses.append(_last(battle.submit(BattleAction.switch_to(0)), &"damage", 0).amount)
	_expect_equal(losses, [4, 8], "it goes on where it stopped")


func _test_soaked() -> void:
	var enemy := _creature(&"cindervole", 5, [&"soot_kick", &"dew_rest"])
	var battle := BattleState.create([_creature(&"brackenewt", 5, [&"brook_spout", &"reed_lash", &"still_pool"])], [enemy], RIVAL)
	enemy.status = &"scorched"
	_expect_equal(_movers(battle.submit(BattleAction.use_move(&"reed_lash"))), [1, 0], "13 is faster than 12")
	enemy.current_hp = enemy.max_hp()
	var events := battle.submit(BattleAction.use_move(&"brook_spout"))
	_expect(_first(events, &"status_ended", 1).status == &"scorched" and enemy.status == &"soaked", "it puts out the fire")
	_expect_equal(_last(events, &"damage", 1).cause, &"brook_spout", "so no more burning")
	enemy.current_hp = enemy.max_hp()
	_expect_equal(_movers(battle.submit(BattleAction.use_move(&"reed_lash"))), [0, 1], "half of 13 is slower")

	# 9 + 17 - 14, two thirds of it after Staring Wings, then half as much again.
	var hits := []
	for status: StringName in [&"", &"soaked"]:
		var target := _creature(&"gloamoth", 5)
		target.status = status
		battle = BattleState.create([_creature(&"sparchin", 5, [&"static_prick", &"bristle"])], [target], RIVAL)
		hits.append(_first(battle.submit(BattleAction.use_move(&"static_prick")), &"damage", 1))
	_expect_equal(hits.map(func(hit: Dictionary) -> int: return hit.amount), [8, 12], "Electric deals 1.5 times the damage")
	_expect_equal(hits.map(func(hit: Dictionary) -> StringName: return hit.weakness), [&"", &"soaked"], "and the event says why")
	var said := hits.map(func(hit: Dictionary) -> String: return BattleText.sentence(BattleEvent.new(&"damage", 1, hit), "It", "It", ""))
	_expect(said[1].contains("Being Soaked makes it worse.") and not said[0].contains("Soaked"), "and so does the text: %s" % [said])

	# An opponent that sees it chooses the Electric technique, though another has more power.
	for status: StringName in [&"", &"soaked"]:
		var target := _creature(&"brackenewt", 5)
		target.status = status
		battle = BattleState.create([target], [_creature(&"sparchin", 5, [&"rail_spark", &"stump_bump", &"bristle"])], RIVAL)
		_expect_equal(battle._opponent_action().move_id, &"rail_spark" if status == &"soaked" else &"stump_bump", "the opponent against '%s'" % status)


func _test_rooted() -> void:
	var friend := _creature(&"mirewarden", 20, [&"reed_lash", &"still_pool"])
	var battle := BattleState.create(
		[friend, _creature(&"ampust", 5)], [_creature(&"mossling", 5, [&"ivy_snare", &"dew_rest"])], WILD
	)
	_expect(_can(battle, "switch to 1") and _can(battle, "withdraw"), "free at first")
	battle.submit(BattleAction.use_move(&"still_pool"))
	_expect_equal(friend.status, &"rooted", "caught")
	var held := 0
	while not _can(battle, "withdraw") and held < 9:
		_expect(not _can(battle, "switch to 1") and _can(battle, "offer"), "it cannot switch, but food can be offered")
		_expect_equal(battle.submit(BattleAction.withdraw()), [], "withdrawing is refused")
		_expect_equal(battle.submit(BattleAction.switch_to(1)), [], "switching is refused")
		battle.active(1).current_hp = battle.active(1).max_hp()
		battle.submit(BattleAction.use_move(&"reed_lash"))
		held += 1
	_expect_equal(held, 3, "for three turns")


func _test_dazed() -> void:
	var friend := _creature(&"mirewarden", 20, [&"reed_lash", &"still_pool"])
	var battle := BattleState.create([friend], [_creature(&"ampust", 5, [&"tomb_dust", &"dew_rest"])], WILD)
	battle.submit(BattleAction.use_move(&"reed_lash"))
	_expect_equal(friend.status, &"dazed", "Dazed")
	# Mirewarden is faster here and had moved, so this turn does not count.
	var blocked := 0
	while not _can(battle, "move still_pool") and blocked < 9:
		_expect(_can(battle, "move reed_lash"), "techniques still work")
		battle.active(1).current_hp = battle.active(1).max_hp()
		battle.submit(BattleAction.use_move(&"reed_lash"))
		blocked += 1
	_expect_equal(blocked, 3, "no Instinct for three turns")
	# Given just before the Instinct, it spoils that one, and this turn counts.
	friend = _creature(&"mirewarden", 20, [&"reed_lash", &"still_pool"])
	battle = BattleState.create([friend], [_creature(&"ampust", 20, [&"tomb_dust", &"dew_rest"])], WILD)
	var events := battle.submit(BattleAction.use_move(&"still_pool"))
	_expect_equal(_first(events, &"missed", 0), {"move": &"still_pool", "status": &"dazed"}, "the Instinct is lost")
	blocked = 1
	while not _can(battle, "move still_pool") and blocked < 9:
		battle.active(0).current_hp = battle.active(0).max_hp()
		battle.active(1).current_hp = battle.active(1).max_hp()
		battle.submit(BattleAction.use_move(&"reed_lash"))
		blocked += 1
	_expect_equal(blocked, 3, "three turns with the first")


func _test_drowsy() -> void:
	# The slower one makes the opponent miss the next turn.
	var enemy := _creature(&"mirewarden", 20, [&"reed_lash", &"dew_rest"])
	var battle := BattleState.create([_creature(&"gloamoth", 5)], [enemy], WILD)
	battle.active(0).current_hp = 999
	var events := battle.submit(BattleAction.use_move(&"lullwing"))
	_expect(_movers(events) == [1, 0] and enemy.status == &"drowsy", "it moved before it nodded off")
	_expect_equal(battle.enemy_intent(), &"", "no move is coming")
	events = battle.submit(BattleAction.use_move(&"dusk_wing"))
	_expect_equal(_first(events, &"missed", 1), {"move": &"reed_lash", "status": &"drowsy"}, "it misses this turn")
	_expect(enemy.status.is_empty() and battle.enemy_intent() == &"strike", "then it wakes")
	# The faster one makes it miss the same turn, and only that one.
	enemy = _creature(&"mirewarden", 5, [&"reed_lash", &"dew_rest"])
	battle = BattleState.create([_creature(&"gloamoth", 9)], [enemy], WILD)
	events = battle.submit(BattleAction.use_move(&"lullwing"))
	_expect(not _first(events, &"missed", 1).is_empty() and enemy.status.is_empty(), "missed and awake again")
	# The player's creature: it may try, and wakes even if it was not asked to.
	for action: BattleAction in [BattleAction.use_move(&"reed_lash"), BattleAction.offer()]:
		var friend := _creature(&"mirewarden", 20)
		friend.status = &"drowsy"
		battle = BattleState.create([friend], [_creature(&"gloamoth", 5, [&"dusk_wing", &"dew_rest"])], WILD)
		events = battle.submit(action)
		_expect(friend.status.is_empty() and _first(events, &"move", 0).is_empty(), "%s: a turn is lost" % action)


func _test_one_status_at_a_time() -> void:
	var enemy := _creature(&"mossbarrow", 20, [&"barrow_slam", &"dew_rest"])
	enemy.status = &"poisoned"
	var battle := BattleState.create([_creature(&"mossbarrow", 20, [&"ivy_snare", &"dew_rest"])], [enemy], WILD)
	var events := battle.submit(BattleAction.use_move(&"ivy_snare"))
	_expect_equal(_first(events, &"status_blocked", 1), {"status": &"rooted", "trait": &""}, "the old one stays")
	_expect_equal(enemy.status, &"poisoned", "still Poisoned")


func _test_statuses_after_the_battle() -> void:
	for status in ContentCatalog.statuses():
		var friend := _creature(&"mossling", 5)
		var benched := _creature(&"mossling", 5)
		friend.status = status.id
		benched.status = status.id
		var battle := BattleState.create([friend, benched], [_creature(&"mossling", 1)], RIVAL)
		battle.active(1).current_hp = 1
		battle.active(1).status = &"scorched"
		battle.submit(BattleAction.use_move(&"leaf_flick"))
		if status.misses_turn:
			battle.submit(BattleAction.use_move(&"leaf_flick"))
		_expect_equal(battle.result(), &"won", "won while %s" % status.id)
		var expected := status.id if status.id in [&"scorched", &"poisoned"] else &""
		_expect(friend.status == expected and benched.status == expected, "%s afterwards" % status.id)


func _test_damage_traits() -> void:
	# Last Ember: Fire techniques at a third of HP. Ember Nip as above, x 1.5.
	var vole := _creature(&"cindervole", 5)
	var battle := BattleState.create([vole], [_creature(&"mossling", 5)], WILD)
	vole.current_hp = 12
	_expect_equal(_first(battle.submit(BattleAction.use_move(&"ember_nip")), &"damage", 1).amount, 30, "hotter at 12 of 38")
	vole = _creature(&"cindervole", 5)
	battle = BattleState.create([vole], [_creature(&"mossling", 5)], WILD)
	vole.current_hp = 12
	_expect_equal(_first(battle.submit(BattleAction.use_move(&"scamper")), &"damage", 1).amount, 7, "but not other affinities")
	# Packed Loam: Leaf Flick 9 + 15 - 19, twice for Plant on Earth; x 0.75.
	var amounts := []
	for hp: int in [46, 23]:
		var loam := _creature(&"srmimilghel", 5, [&"loam_shove", &"dew_rest"])
		loam.current_hp = hp
		battle = BattleState.create([_creature(&"mossling", 5)], [loam], WILD)
		amounts.append(_first(battle.submit(BattleAction.use_move(&"leaf_flick")), &"damage", 1).amount)
	_expect_equal(amounts, [10, 8], "less damage from half HP down")


func _test_immunity_trait() -> void:
	var newt := _creature(&"brackenewt", 5)
	var battle := BattleState.create([_creature(&"cindervole", 5, [&"firebox_breath", &"stoke"])], [newt], WILD)
	var events := battle.submit(BattleAction.use_move(&"firebox_breath"))
	_expect_equal(_first(events, &"status_blocked", 1), {"status": &"scorched", "trait": &"slick_hide"}, "Slick Hide")
	_expect(newt.status.is_empty(), "never Scorched")


func _test_enter_trait() -> void:
	var battle := BattleState.create(
		[_creature(&"mossling", 5), _creature(&"gloamoth", 5)], [_creature(&"gloamoth", 5, [&"dusk_wing", &"dew_rest"])], WILD
	)
	var lowered := {"stat": "attack", "change": -1, "stage": -1, "cause": &"staring_wings"}
	_expect_equal(_kinds(battle.opening_events()), ["entered", "entered", "stage"], "both come in, then the traits")
	_expect_equal(_first(battle.opening_events(), &"stage", 0), lowered, "the opponent's wings")
	var events := battle.submit(BattleAction.switch_to(1))
	_expect_equal(_first(events, &"stage", 1), lowered, "the player's when it comes in")
	# When both fall at once the new opponent has nobody to look at yet.
	battle = _last_turn_of_both([_creature(&"ampust", 5)], [_creature(&"gloamoth", 5)])
	events = battle.submit(BattleAction.use_move(&"shed_husk"))
	_expect(battle.needs_replacement() and battle.active(1).definition.id == &"gloamoth", "both fell, the opponent's next is here")
	_expect(not events.any(func(event: BattleEvent) -> bool: return event.data.get("cause") == &"staring_wings"), "the trait waits")
	_expect_equal(_first(battle.replace_fainted(1), &"stage", 0), lowered, "and works on the replacement")


func _test_turn_end_trait() -> void:
	var friend := _creature(&"mossling", 5)
	var battle := BattleState.create([friend], [_creature(&"gloamoth", 1, [&"dusk_wing", &"dew_rest"])], WILD)
	battle.active(1).status = &"drowsy"
	friend.current_hp = 20
	var events := battle.submit(BattleAction.use_move(&"leaf_flick"))
	_expect_equal(_first(events, &"heal", 0), {"amount": 2, "hp": 22, "cause": &"dew_drinker"}, "a sixteenth of 38")
	friend.current_hp = friend.max_hp()
	battle.active(1).status = &"drowsy"
	events = battle.submit(BattleAction.use_move(&"burr_toss"))
	_expect(_first(events, &"heal", 0).is_empty(), "nothing to say at full HP")


func _test_heal_and_cleanse() -> void:
	var newt := _creature(&"mirewarden", 13, [&"reed_lash", &"clear_water"])
	var battle := BattleState.create([newt], [_creature(&"mossling", 1, [&"stump_bump", &"dew_rest"])], WILD)
	newt.status = &"poisoned"
	newt.current_hp = 10
	var events := battle.submit(BattleAction.use_move(&"clear_water"))
	_expect(_first(events, &"status_ended", 0).status == &"poisoned" and newt.status.is_empty(), "cleansed")
	var healed := [_first(events, &"heal", 0).amount]
	for turn in 3:
		battle.active(1).current_hp = battle.active(1).max_hp()
		healed.append(_first(battle.submit(BattleAction.use_move(&"reed_lash")), &"heal", 0).get("amount", 0))
	_expect_equal(healed, [9, 9, 9, 0], "an eighth of 70 at the end of three turns")
	newt = _creature(&"brackenewt", 8, [&"reed_lash", &"spring_sip"])
	battle = BattleState.create([newt], [_creature(&"mossling", 1)], WILD)
	newt.current_hp = 10
	_expect_equal(_first(battle.submit(BattleAction.use_move(&"spring_sip")), &"heal", 0).amount, 18, "0.35 of 50 at once")
	newt.current_hp = newt.max_hp() - 1
	battle.active(1).status = &"drowsy"
	_expect_equal(_first(battle.submit(BattleAction.use_move(&"spring_sip")), &"heal", 0).amount, 1, "never above the maximum")


func _test_guard() -> void:
	var dealt := []
	for move: StringName in [&"loam_shove", &"shed_husk", &"loam_shove"]:
		var friend := _creature(&"srmimilghel", 5, [&"loam_shove", &"shed_husk"])
		var battle := BattleState.create([friend], [_creature(&"ampust", 5, [&"wraith_pounce", &"dew_rest"])], WILD)
		if dealt.size() == 2:
			battle.submit(BattleAction.use_move(&"shed_husk"))
		dealt.append(_first(battle.submit(BattleAction.use_move(move)), &"damage", 0).amount)
	# Wraith Pounce 11 + 17 - 19.
	_expect_equal(dealt, [9, 4, 9], "0.4 of the damage, in that turn only")


func _test_counter() -> void:
	var friend := _creature(&"ampust", 5, [&"wraith_pounce", &"weighing_gaze"])
	var enemy := _creature(&"mirewarden", 20, [&"reed_lash", &"dew_rest"])
	var battle := BattleState.create([friend], [enemy], WILD)
	friend.current_hp = 999
	var plain: int = _first(battle.submit(BattleAction.use_move(&"wraith_pounce")), &"damage", 1).amount
	var events := battle.submit(BattleAction.use_move(&"weighing_gaze"))
	_expect(_first(events, &"damage", 1).is_empty(), "an Instinct deals no damage")
	_expect_equal(_first(events, &"counter_charged", 0).get("factor"), 3.0, "it was hit")
	enemy.current_hp = enemy.max_hp()
	# 11 + 17 - 35 is raised to 1 before it counts three times.
	_expect_equal(_first(battle.submit(BattleAction.use_move(&"wraith_pounce")), &"damage", 1).amount, plain * 3, "three times")
	_expect_equal(_first(battle.submit(BattleAction.use_move(&"wraith_pounce")), &"damage", 1).amount, plain, "only once")
	enemy.status = &"drowsy"
	events = battle.submit(BattleAction.use_move(&"weighing_gaze"))
	_expect(_first(events, &"counter_charged", 0).is_empty(), "nothing hit it")
	_expect_equal(_first(battle.submit(BattleAction.use_move(&"wraith_pounce")), &"damage", 1).amount, plain, "so no counter")


func _test_punish_switch() -> void:
	# Undertow 11 + 16 - 14 on Mossling, halved by Plant.
	var hunter := _creature(&"brackenewt", 5, [&"undertow", &"dew_rest"])
	var leaver := _creature(&"mossling", 5)
	var newcomer := _creature(&"mirewarden", 5)
	var battle := BattleState.create([leaver, newcomer], [hunter], WILD)
	_expect_equal(_first(battle.submit(BattleAction.use_move(&"dew_rest")), &"damage", 0).amount, 7, "as usual when it stays")
	var events := battle.submit(BattleAction.switch_to(1))
	_expect_equal(_kinds(events), ["move", "damage", "left", "entered"], "struck before it leaves, and only then")
	_expect_equal(_first(events, &"damage", 0).amount, 13, "twice as hard")
	_expect_equal(newcomer.current_hp, newcomer.max_hp(), "the new one is spared")
	battle.submit(BattleAction.switch_to(0))
	leaver.current_hp = 1
	events = battle.submit(BattleAction.switch_to(1))
	_expect_equal(_kinds(events), ["move", "damage", "fainted", "left", "entered"], "it can fall on the way out")
	_expect(not battle.needs_replacement() and battle.active(0) == newcomer, "the switch goes on")


## Whoever is sent in by choice takes a quarter of the damage in that turn, and its first
## technique does half as much again. Nobody is fresh who begins or comes in for one that fell.
func _test_fresh() -> void:
	var enemy := _creature(&"srmimilghel", 5, [&"loam_shove", &"settle_in"])
	var friend := _creature(&"ampust", 5, [&"wraith_pounce", &"shed_husk"])
	var second := _creature(&"ampust", 5, [&"wraith_pounce", &"shed_husk"])
	var third := _creature(&"ampust", 5, [&"wraith_pounce", &"shed_husk"])
	var battle := BattleState.create([friend, second, third], [enemy], RIVAL)
	_expect(battle.opening_events().all(func(event: BattleEvent) -> bool: return not event.data.get("fresh", false)), "nobody begins fresh")
	var events := battle.submit(BattleAction.use_move(&"wraith_pounce"))
	var blow: int = _first(events, &"damage", 0).amount
	var strike: int = _first(events, &"damage", 1).amount
	_expect_equal(strike, 9, "11 + 17 - 19")
	events = battle.submit(BattleAction.switch_to(1))
	_expect(_first(events, &"entered", 0).fresh, "whoever is sent in is fresh")
	_expect_equal(_first(events, &"damage", 0).amount, roundi(blow * 0.25), "a quarter of the blow")
	battle = BattleState.from_dict(battle.to_dict())
	enemy = battle.active(1)
	enemy.current_hp = enemy.max_hp()
	events = battle.submit(BattleAction.use_move(&"wraith_pounce"))
	_expect_equal(_first(events, &"damage", 1).amount, 14, "half as hard again, also in a saved battle")
	_expect_equal(_first(events, &"damage", 0).amount, blow, "it is hit as usual after that turn")
	enemy.current_hp = enemy.max_hp()
	events = battle.submit(BattleAction.use_move(&"wraith_pounce"))
	_expect_equal(_first(events, &"damage", 1).amount, strike, "only the first technique")
	battle.active(0).current_hp = 1
	battle.submit(BattleAction.use_move(&"wraith_pounce"))
	events = battle.replace_fainted(2)
	_expect(not _first(events, &"entered", 0).fresh, "whoever comes in for one that fell is not")
	enemy.current_hp = enemy.max_hp()
	events = battle.submit(BattleAction.use_move(&"wraith_pounce"))
	_expect_equal([_first(events, &"damage", 0).amount, _first(events, &"damage", 1).amount], [blow, strike], "and is hit and hits as usual")


## The rival calls back whoever has the worse of it, once, for one who has the better of it,
## and says so before the player chooses.
func _test_calling_back() -> void:
	# Plant against Water, Earth and Fire.
	var plain := func(kind: BattleState.Kind, moves: Array[StringName] = [&"leaf_flick", &"swarm_descent", &"dew_rest"]) -> BattleState:
		return BattleState.create(
			[_creature(&"mossling", 5, moves), _creature(&"brackenewt", 5)],
			[_creature(&"brackenewt", 6), _creature(&"srmimilghel", 6), _creature(&"cindervole", 6)], kind
		)
	var battle: BattleState = plain.call(RIVAL)
	_expect_equal(battle.enemy_intent(), &"switch", "it is announced")
	var before := str(battle.to_dict())
	battle.enemy_intent()
	_expect_equal(str(battle.to_dict()), before, "asking changes nothing")
	var usual: int = _first((plain.call(GUARDIAN) as BattleState).submit(BattleAction.use_move(&"swarm_descent")), &"damage", 1).amount
	var newt := battle.active(1)
	var events := battle.submit(BattleAction.use_move(&"swarm_descent"))
	_expect_equal(_kinds(events).slice(0, 2), ["move", "damage"], "struck before it leaves")
	_expect_equal(_first(events, &"damage", 1).amount, usual * 2, "by what punishes it, twice as hard")
	_expect_equal(newt.max_hp() - newt.current_hp, usual * 2, "and it is the one who leaves")
	_expect(battle.active(1).definition.id == &"cindervole", "for the one who has the better of Plant")
	_expect_equal(battle.active(1).current_hp, battle.active(1).max_hp(), "who is spared")
	_expect(_first(events, &"entered", 1).fresh and _movers(events) == [0], "fresh, and that was the rival's turn")

	battle = plain.call(RIVAL)
	events = battle.submit(BattleAction.use_move(&"leaf_flick"))
	_expect_equal(_kinds(events).slice(0, 4), ["left", "entered", "move", "damage"], "any other technique meets the new one")
	_expect(battle.active(1).current_hp == battle.active(1).max_hp() - _first(events, &"damage", 1).amount, "who takes it")
	var calls := 1
	for turn in 12:
		if not battle.result().is_empty() or battle.needs_replacement():
			break
		# Whoever is in now has the worse of it again.
		var action := BattleAction.switch_to(1 - battle._active[0])
		if not battle.available_actions(0).any(action.equals):
			break
		battle = BattleState.from_dict(battle.to_dict())
		calls += int(battle.enemy_intent() == &"switch")
		battle.submit(action)
	_expect_equal(calls, 1, "only once in a battle, also in a saved one")

	for kind: BattleState.Kind in [WILD, GUARDIAN]:
		_expect(plain.call(kind).enemy_intent() != &"switch", "nobody calls back those who are on their own")
	battle = plain.call(RIVAL)
	battle.active(1).status = &"rooted"
	_expect(battle.enemy_intent() != &"switch", "whoever is Rooted stays")
	battle = plain.call(RIVAL)
	battle.active(1).current_hp = 1
	_expect(battle.enemy_intent() != &"switch", "whoever is spent goes on")
	battle = BattleState.create([_creature(&"mossling", 5)], [_creature(&"srmimilghel", 6), _creature(&"srmimilghel", 6)], RIVAL)
	_expect(battle.enemy_intent() != &"switch", "nobody is sent in who suits no better")


## The next technique comes first, whatever the other one has, and only that one.
func _test_hurry() -> void:
	var friend := _creature(&"frazel", 11, [&"hoar_bite", &"breathing_hole"])
	var enemy := _creature(&"ampust", 11, [&"wraith_pounce", &"shed_husk"])
	enemy.definition = enemy.definition.duplicate()
	enemy.definition.speed = 99
	var battle := BattleState.create([friend], [enemy], WILD)
	var strike := BattleAction.use_move(&"hoar_bite")
	_expect_equal(_movers(battle.submit(strike)), [1, 0], "it is slower")
	friend.current_hp = friend.max_hp()
	enemy.current_hp = enemy.max_hp()
	_expect(_kinds(battle.submit(BattleAction.use_move(&"breathing_hole"))).has("hurrying"), "it gets ready")
	battle = BattleState.from_dict(battle.to_dict())
	battle.active(0).current_hp = friend.max_hp()
	battle.active(1).current_hp = enemy.max_hp()
	battle.active(1).definition = enemy.definition
	_expect_equal(_movers(battle.submit(strike)), [0, 1], "then it is first, also in a saved battle")
	battle.active(0).current_hp = friend.max_hp()
	battle.active(1).current_hp = enemy.max_hp()
	_expect_equal(_movers(battle.submit(strike)), [1, 0], "once")


## It waits for whoever comes in next, by choice or for one that fell, and for nobody after.
func _test_welcome() -> void:
	for falls: bool in [false, true]:
		var friend := _creature(&"tarrier", 11, [&"rat_shake", &"warm_place"])
		var second := _creature(&"mossling", 11)
		second.current_hp = 10
		var battle := BattleState.create([friend, second], [_creature(&"ampust", 11, [&"wraith_pounce", &"shed_husk"])], WILD)
		_expect(_kinds(battle.submit(BattleAction.use_move(&"warm_place"))).has("welcome_ready"), "a place is ready")
		battle = BattleState.from_dict(battle.to_dict())
		second = battle._parties[0][1].creature
		var events: Array[BattleEvent]
		if falls:
			battle.active(0).current_hp = 0
			events = battle.replace_fainted(1)
		else:
			events = battle.submit(BattleAction.switch_to(1))
		var amount := roundi(second.max_hp() * 0.3)
		_expect_equal(_first(events, &"heal", 0).get("amount"), amount, "whoever comes in recovers")
		_expect_equal(_first(events, &"heal", 0).get("hp"), 10 + amount, "really")
		if not falls:
			battle.active(0).current_hp = 10
			battle.submit(BattleAction.switch_to(0))
			events = battle.submit(BattleAction.switch_to(1))
			_expect(not events.any(func(event: BattleEvent) -> bool: return event.data.get("cause") == &"warm_place"), "only the first who comes")


func _test_free_replacement() -> void:
	var friend := _creature(&"mossling", 5)
	var second := _creature(&"cindervole", 5)
	var enemy := _creature(&"ampust", 5, [&"wraith_pounce", &"dew_rest"])
	var battle := BattleState.create([friend, second, _creature(&"mossling", 5)], [enemy], RIVAL)
	friend.current_hp = 1
	var events := battle.submit(BattleAction.use_move(&"leaf_flick"))
	_expect(_kinds(events).back() == "fainted" and _movers(events) == [1], "it falls before it can move")
	_expect(battle.needs_replacement() and battle.result().is_empty(), "another can come in")
	_expect_equal(battle.available_actions(0), [], "nothing else is possible")
	_expect_equal(battle.enemy_intent(), &"", "no intent until then")
	_expect_equal(battle.replace_fainted(0), [], "not the fainted one")
	_expect_equal(_kinds(battle.replace_fainted(1)), ["entered"], "it comes in")
	_expect(not battle.needs_replacement() and second.current_hp == second.max_hp(), "without being hit")
	# The opponent's next one comes in by itself, in party order.
	battle = BattleState.create([_creature(&"ampust", 5)], [_creature(&"mossling", 1), _creature(&"cindervole", 2)], RIVAL)
	battle.active(1).current_hp = 1
	events = battle.submit(BattleAction.use_move(&"wraith_pounce"))
	_expect_equal(_kinds(events), ["move", "damage", "fainted", "entered"], "it comes in at the end of the turn")
	_expect_equal(battle.active(1).definition.id, &"cindervole", "the next one")


func _test_whole_parties() -> void:
	var friends: Array[CreatureInstance] = [_creature(&"mossling", 5), _creature(&"mossling", 5)]
	var enemies: Array[CreatureInstance] = [_creature(&"ampust", 5), _creature(&"ampust", 5)]
	var battle := BattleState.create(friends, enemies, RIVAL)
	friends[0].current_hp = 1
	battle.submit(BattleAction.use_move(&"leaf_flick"))
	_expect_equal(battle.result(), &"", "one is not the party")
	battle.replace_fainted(1)
	friends[1].current_hp = 1
	_expect_equal(_kinds(battle.submit(BattleAction.use_move(&"leaf_flick"))).back(), "ended", "the last event")
	_expect(battle.result() == &"lost" and not battle.needs_replacement(), "lost with the last one")

	friends = [_creature(&"ampust", 5)]
	enemies = [_creature(&"mossling", 1), _creature(&"mossling", 1)]
	battle = BattleState.create(friends, enemies, RIVAL)
	enemies[0].current_hp = 1
	battle.submit(BattleAction.use_move(&"wraith_pounce"))
	_expect_equal(battle.result(), &"", "another opponent is left")
	enemies[1].current_hp = 1
	battle.submit(BattleAction.use_move(&"wraith_pounce"))
	_expect_equal(battle.result(), &"won", "won with the last one")

	battle = _last_turn_of_both([], [])
	battle.submit(BattleAction.use_move(&"shed_husk"))
	_expect(battle.active(0).is_fainted() and battle.active(1).is_fainted(), "both have fallen")
	_expect_equal(battle.result(), &"lost", "nobody is left to go on with")


## Both creatures on the field fall to poison at the end of a turn in which the
## player uses Shed Husk.
func _last_turn_of_both(friends: Array[CreatureInstance], enemies: Array[CreatureInstance]) -> BattleState:
	var friend := _creature(&"mirewarden", 5, [&"pond_slap", &"shed_husk"])
	var enemy := _creature(&"mirewarden", 5, [&"pond_slap", &"dew_rest"])
	var party: Array[CreatureInstance] = [friend]
	var enemy_party: Array[CreatureInstance] = [enemy]
	var battle := BattleState.create(party + friends, enemy_party + enemies, RIVAL)
	friend.status = &"poisoned"
	enemy.status = &"poisoned"
	# Low HP would make the opponent rest, unless it did so the turn before.
	battle._parties[1][0].last_move = &"dew_rest"
	# Pond Slap 9 + 19 - 20, softened to 3; then poison takes 54 / 16.
	friend.current_hp = 6
	enemy.current_hp = 3
	return battle


func _test_offering_food() -> void:
	var curious := _creature(&"mossling", 4)
	var battle := BattleState.create([_creature(&"ampust", 5)], [curious], WILD)
	curious.status = &"rooted"
	var events := battle.submit(BattleAction.offer())
	_expect_equal(_kinds(events), ["offered", "ended"], "accepted at once")
	_expect(battle.result() == &"befriended" and curious.current_hp == curious.max_hp(), "a friend, not healed or hurt")
	_expect(curious.status.is_empty(), "the battle's statuses are over")
	# Wary ones are calm at 0.7 of their HP, fierce ones at 0.4.
	for limit: Array in [[&"cindervole", 25, 26], [&"gloamoth", 14, 15]]:
		for hp: int in [limit[2], limit[1]]:
			var creature := _creature(limit[0], 4)
			creature.current_hp = hp
			battle = BattleState.create([_creature(&"ampust", 5)], [creature], WILD)
			events = battle.submit(BattleAction.offer())
			var is_ready: bool = hp == limit[1]
			_expect_equal(battle.result(), &"befriended" if is_ready else &"", "%s at %d" % [limit[0], hp])
			if not is_ready:
				_expect_equal(_first(events, &"offered", 1).hint, creature.definition.recruitment.hint, "it says why")
				_expect_equal(_movers(events), [1], "and uses its turn")
	var newt := _creature(&"brackenewt", 4)
	newt.current_hp = 1
	battle = BattleState.create([_creature(&"ampust", 5)], [newt], WILD)
	battle.submit(BattleAction.offer())
	_expect_equal(battle.result(), &"", "one that needs help does not want food")


func _test_opponent_choice() -> void:
	_expect_equal(_choices(&"cindervole", [&"scamper", &"flue_gust", &"ember_nip", &"dew_rest"], &"mossling", 1), [&"ember_nip"], "strong affinity")
	_expect_equal(_choices(&"mossling", [&"leaf_flick", &"stump_bump", &"dew_rest"], &"brackenewt", 1), [&"leaf_flick"], "strong affinity")
	# Ivy Snare 7 + 4 beats Barrow Slam only while it can root.
	_expect_equal(
		_choices(&"mossling", [&"stump_bump", &"ivy_snare", &"dew_rest"], &"mossbarrow", 3),
		[&"ivy_snare", &"stump_bump", &"stump_bump"], "no status on top of another"
	)
	# Ampust is never Drowsy: one try shows it.
	_expect_equal(
		_choices(&"gloamoth", [&"lamp_rush", &"lullwing"], &"ampust", 3),
		[&"lullwing", &"lamp_rush", &"lamp_rush"], "a status that was seen to fail is not tried again"
	)
	_expect_equal(_choices(&"kilnvole", [&"ember_nip", &"stoke"], &"srmimilghel", 3), [&"stoke", &"ember_nip", &"ember_nip"], "it raises its stages once")
	_expect_equal(_choices(&"mossling", [&"leaf_flick", &"dew_rest"], &"brackenewt", 3, 0.5), [&"dew_rest", &"leaf_flick", &"dew_rest"], "it heals when low, not twice in a row")
	var rests := _choices(&"mossling", [&"leaf_flick", &"dew_rest"], &"brackenewt", 12, 0.5).count(&"dew_rest")
	_expect_equal(rests, 3, "and three times at most, so that it cannot hold out for ever")
	_expect_equal(_choices(&"ampust", [&"wraith_pounce", &"shed_husk"], &"mirewarden", 2, 0.5), [&"shed_husk", &"wraith_pounce"], "or guards")
	_expect_equal(_choices(&"mirewarden", [&"pond_slap", &"still_pool"], &"mirewarden", 2, 1.0, &"poisoned"), [&"still_pool", &"pond_slap"], "or ends its status")


## What the opponent uses in its first turns, when its HP is set to `hp_part`
## before each of them.
func _choices(
	id: StringName, moves: Array[StringName], against: StringName, turns: int, hp_part := 1.0, status := &""
) -> Array[StringName]:
	var enemy := _creature(id, 5, moves)
	var friend := _creature(against, 40)
	friend.learn(&"settle_in")
	friend.equip([friend.equipped_moves[0], &"settle_in"])
	var battle := BattleState.create([friend], [enemy], RIVAL)
	enemy.status = status
	var result: Array[StringName] = []
	for turn in turns:
		enemy.current_hp = int(enemy.max_hp() * hp_part)
		result.append(_first(battle.submit(BattleAction.use_move(&"settle_in")), &"move", 1).get("move", &""))
	return result


## The player's choice cannot change what was shown.
func _test_intent_is_kept() -> void:
	for move: StringName in [&"lullwing", &"dew_rest", &"stoke", &"shed_husk"]:
		var expected: StringName = {
			&"lullwing": &"hinder", &"dew_rest": &"recover", &"stoke": &"guard", &"shed_husk": &"guard",
		}[move]
		# Only wild ones take food, and those do not recover.
		var recovers := expected == &"recover"
		for choice in 3 if recovers else 4:
			var enemy := _creature(&"kilnvole", 5, [&"ember_nip", move])
			if move in [&"dew_rest", &"shed_husk"]:
				enemy.current_hp = 20
			var battle := BattleState.create([_creature(&"mirewarden", 5), _creature(&"ampust", 5)], [enemy], RIVAL if recovers else WILD)
			_expect_equal(battle.enemy_intent(), expected, "the intent of %s" % move)
			var events := battle.submit([
				BattleAction.use_move(&"reed_lash"), BattleAction.use_move(&"still_pool"),
				BattleAction.switch_to(1), BattleAction.offer(),
			][choice])
			var data := _first(events, &"move", 1)
			_expect(data.get("move") == move and data.get("kind") == expected, "%s after choice %d" % [move, choice])


## A wild healer would only make its battle longer.
func _test_wild_ones_do_not_recover() -> void:
	for kind: BattleState.Kind in [WILD, RIVAL]:
		var enemy := _creature(&"mossling", 5, [&"leaf_flick", &"dew_rest"])
		enemy.current_hp = 5
		var battle := BattleState.create([_creature(&"mossling", 5)], [enemy], kind)
		_expect_equal(battle.enemy_intent(), &"strike" if kind == WILD else &"recover", "low on HP in battle %d" % kind)


## A creature that knows and has equipped exactly these moves, or its own.
## The species as if it grew evenly, two HP and one of each other a level, so that the sums here
## stay those of the engine; test_growth.gd holds how each species really grows.
func _creature(id: StringName, level: int, moves: Array[StringName] = []) -> CreatureInstance:
	if not _even.has(id):
		var even := ContentCatalog.creature(id).duplicate() as CreatureDefinition
		for index in CreatureDefinition.GROWTHS.size():
			even.set(CreatureDefinition.GROWTHS[index], CreatureDefinition.EVEN_GROWTH[index])
		_even[id] = even
	var creature := CreatureInstance.new(_even[id], level)
	if not moves.is_empty():
		for move in moves:
			creature.learn(move)
		_expect(creature.equip(moves), "%s can use %s" % [id, moves])
	return creature


func _can(battle: BattleState, action: String) -> bool:
	return battle.available_actions(0).any(func(available: BattleAction) -> bool: return str(available) == action)


func _kinds(events: Array[BattleEvent]) -> Array:
	return events.map(func(event: BattleEvent) -> String: return String(event.kind))


## The sides that used a move, in order.
func _movers(events: Array[BattleEvent]) -> Array:
	return events.filter(func(event: BattleEvent) -> bool: return event.kind == &"move").map(
		func(event: BattleEvent) -> int: return event.side
	)


## The data of the first event of this kind on this side, or an empty one.
func _first(events: Array[BattleEvent], kind: StringName, side: int) -> Dictionary:
	for event in events:
		if event.kind == kind and event.side == side:
			return event.data
	return {}


func _last(events: Array[BattleEvent], kind: StringName, side: int) -> Dictionary:
	var reversed := events.duplicate()
	reversed.reverse()
	return _first(reversed, kind, side)


func _expect_equal(actual: Variant, expected: Variant, message: String) -> void:
	_expect(actual == expected, "%s: expected %s, got %s" % [message, expected, actual])


func _expect(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error("FAIL: " + message)
