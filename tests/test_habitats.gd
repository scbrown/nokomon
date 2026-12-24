extends SceneTree
## The habitats remember. First the rules of Habitats alone: somebody who plays normally
## changes nothing by battling, a place that is hunted empty recovers in one night, and
## the two decisions, the snags, friends and gathered things each show.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_places()
	_test_normal_play()
	_test_hunting()
	_test_recovery()
	_test_pool()
	_test_farms_and_ice()
	_test_friends()
	_test_visits()
	_test_gathered()
	_test_town()
	_test_old_save()
	print("habitats: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_places() -> void:
	for place: Array in [
		[Vector2(1180, 430), Habitats.FERNWOOD], [Vector2(1470, 700), Habitats.FERNWOOD], [Vector2(1650, 840), Habitats.POOL],
		[Vector2(690, 1020), Habitats.ICEHOUSE], [IcehouseInside.at(IcehouseInside.BED), Habitats.ICEHOUSE],
		[PondInside.at(PondInside.BY_WAY_IN), Habitats.POND], [FarmsLayout.at(FarmsLayout.NEST), Habitats.FARMS],
		[Vector2(430, 500), &""], [Vector2(2300, 640), &""], [ClinicInside.at(ClinicInside.DOCTOR), &""],
	]:
		_expect(Habitats.at(place[0]) == place[1], "%s is in '%s', not '%s'" % [place[0], place[1], Habitats.at(place[0])])
	for home: Array in [
		[&"mossling", Habitats.FERNWOOD], [&"mossbarrow", Habitats.FERNWOOD], [&"drovewyrm", Habitats.FERNWOOD],
		[&"brackenewt", Habitats.POOL], [&"mirewarden", Habitats.POOL], [&"lambcap", Habitats.FARMS],
		[&"frazel", Habitats.ICEHOUSE], [&"ampust", &""],
	]:
		_expect(Habitats.home_of(home[0]) == home[1], "%s is at home in '%s'" % [home[0], Habitats.home_of(home[0])])


## Ten wild battles are the most that the way to Corin takes, see design/verification/pace.
func _test_normal_play() -> void:
	var session := _new_session()
	var before := _all_of(session)
	_beat(session, 10)
	_expect(Habitats.ease_in(session, Habitats.FERNWOOD) == Habitats.Ease.CALM, "ten battles in one place are no hunt")
	_expect(_all_of(session) == before, "and nobody minds: %s" % [_all_of(session)])
	_expect(Habitats.patches_in(session, Habitats.FERNWOOD) == 3, "but the ground tells of them")
	# Day after day.
	for day in range(2, 8):
		session.clock.day = day
		_beat(session, 9)
		_expect(Habitats.ease_in(session, Habitats.FERNWOOD) == Habitats.Ease.CALM, "nine each day are no hunt either, day %d" % day)


func _test_hunting() -> void:
	var session := _new_session()
	var finches := Habitats.small_ones_in(session, Habitats.FERNWOOD)
	_beat(session, Habitats.WARY_FROM)
	_expect(Habitats.ease_in(session, Habitats.FERNWOOD) == Habitats.Ease.WARY, "then they get wary")
	_expect(Habitats.small_ones_in(session, Habitats.FERNWOOD) < finches, "with fewer about")
	_expect(Habitats.nerve_in(session, Habitats.FERNWOOD) > 1.0, "and all of them sooner on their feet")
	_expect(not Habitats.has_mushrooms(session), "nobody picks mushrooms there")
	_beat(session, Habitats.HUSHED_FROM - Habitats.WARY_FROM)
	_expect(Habitats.ease_in(session, Habitats.FERNWOOD) == Habitats.Ease.HUSHED, "and in the end it is quiet")
	_expect(Habitats.small_ones_in(session, Habitats.FERNWOOD) == 0, "with nobody about")
	_expect(Habitats.patient(session) == &"cindervole", "the last one lies at the clinic: %s" % Habitats.patient(session))
	for elsewhere: StringName in [Habitats.POOL, Habitats.FARMS, Habitats.POND, Habitats.ICEHOUSE]:
		_expect(Habitats.ease_in(session, elsewhere) == Habitats.Ease.CALM, "%s has not heard of it" % elsewhere)
	# Nobody can be frightened so far that they cannot be met any more.
	_expect(WaryBehavior.FLEE_DISTANCE * Habitats.NERVES.values().max() < WaryBehavior.NOTICE_DISTANCE, "whoever is seen can still be won")


func _test_recovery() -> void:
	var session := _new_session()
	_beat(session, 60)
	_expect(Habitats.ease_in(session, Habitats.FERNWOOD) == Habitats.Ease.HUSHED, "a whole day of it")
	session.clock.day += 1
	_expect(Habitats.ease_in(session, Habitats.FERNWOOD) == Habitats.Ease.CALM, "one night is enough, whatever it was")
	_expect(Habitats.patient(session).is_empty(), "the nest is free again")
	_expect(Habitats.patches_in(session, Habitats.FERNWOOD) == 0 and Habitats.sprouts_in(session, Habitats.FERNWOOD) == 3, "something green comes up")
	session.clock.day += 1
	_expect(Habitats.sprouts_in(session, Habitats.FERNWOOD) == 0 and Habitats.flowers_in(session, Habitats.FERNWOOD) == 3, "and flowers")
	_beat(session, 1)
	_expect(Habitats.flowers_in(session, Habitats.FERNWOOD) == 3, "which stay")
	_expect(Habitats.beaten_in(session, Habitats.FERNWOOD) == 1, "nothing is left of it after two nights")


func _test_pool() -> void:
	var session := _new_session()
	_expect(Habitats.water(session) == Habitats.Water.CHOKED and Habitats.small_ones_in(session, Habitats.POOL) == 0, "nobody lives in a choked pool")
	_expect(not Habitats.has_cress(session), "and nothing grows there")
	for cleared in range(1, 4):
		_change(session, &"pool_snags_cleared", cleared)
	_expect(Habitats.water(session) == Habitats.Water.FREE and Habitats.small_ones_in(session, Habitats.POOL) == 1, "the first frog comes at once")
	_expect(not Habitats.has_cress(session), "cress needs longer")
	session.clock.day += 1
	_expect(Habitats.small_ones_in(session, Habitats.POOL) == 3 and Habitats.has_cress(session), "a day later there are more, and cress")
	_change(session, WaterDecision.FACT, WaterDecision.TOWN)
	_expect(Habitats.water(session) == Habitats.Water.DRY and not Habitats.has_cress(session), "no water, no cress")
	_expect(Habitats.small_ones_in(session, Habitats.POND) == 0, "frogs are slow")
	session.clock.day += 1
	_expect(Habitats.small_ones_in(session, Habitats.POND) == 3, "but they get to the pond")
	session = _new_session()
	_change(session, WaterDecision.FACT, WaterDecision.POOL)
	session.clock.day += 1
	_expect(Habitats.small_ones_in(session, Habitats.POOL) == 4 and Habitats.small_ones_in(session, Habitats.POND) == 0, "with the spring in it the pool has the most, and the pond none")


func _test_farms_and_ice() -> void:
	var larks := {}
	for goes: String in [""] + PathDecision.ANSWERS:
		var session := _new_session()
		if not goes.is_empty():
			_change(session, PathDecision.FACT, goes)
			_expect(Habitats.small_ones_in(session, Habitats.FARMS) == larks[""], "'%s': on the same day nothing is different" % goes)
			session.clock.day += 1
		larks[goes] = Habitats.small_ones_in(session, Habitats.FARMS)
	_expect(larks["through"] > larks["lane"] and larks["lane"] > larks[""] and larks[""] > larks["around"], "larks go by the field: %s" % larks)
	var session := _new_session()
	_expect(Habitats.small_ones_in(session, Habitats.ICEHOUSE) == 0 and not Habitats.has_butter(session), "it is cold there, and nobody fetches ice")
	_change(session, &"befriended_frazel", true)
	session.clock.day += 1
	_expect(Habitats.small_ones_in(session, Habitats.ICEHOUSE) == 2 and Habitats.has_butter(session), "without the Frazel there are birds, and butter on ice")


func _test_friends() -> void:
	var session := _new_session()
	var before := Habitats.small_ones_in(session, Habitats.FARMS)
	session.world_state.set_fact(&"befriended_lambcap", true)
	session.party.append(_creature(&"lambcap"))
	_expect(Habitats.missing_from(session, Habitats.FARMS) == 1 and Habitats.small_ones_in(session, Habitats.FARMS) == before - 1, "one who has gone is missed")
	session.sanctuary.append(session.party.pop_back())
	_expect(Habitats.missing_from(session, Habitats.FARMS) == 0, "but not one who comes to visit")
	for spawn in ContentCatalog.spawns():
		session.world_state.set_fact(spawn.fact(), true)
	session.world_state.set_fact(Habitats.NEWT_JOINED, true)
	session.sanctuary.clear()
	for habitat: StringName in [Habitats.FERNWOOD, Habitats.FARMS]:
		_expect(Habitats.small_ones_in(session, habitat) > 0, "whoever befriends everybody empties no place: %s" % habitat)
	session = _new_session()
	session.world_state.set_fact(&"befriended_mossling", true)
	_expect(Habitats.missing_from(session, Habitats.FERNWOOD) == 0, "another Mossling has moved in")


func _test_visits() -> void:
	var session := _new_session()
	var tuft := _creature(&"mossling")
	var ember := _creature(&"kilnvole")
	var reed := _creature(&"mirewarden")
	session.sanctuary.append_array([tuft, ember, reed, _creature(&"ampust")])
	_expect(Habitats.away(session).is_empty(), "by day all of them are in the sanctuary")
	_expect(Habitats.nerve_in(session, Habitats.FERNWOOD) < 1.0, "their old neighbours are a little braver")
	session.clock.seconds = WorldClock.start_of(WorldClock.Part.EVENING) + 1.0
	var first := Habitats.visitor_in(session, Habitats.FERNWOOD)
	_expect(first in [tuft, ember] and Habitats.visitor_in(session, Habitats.POOL) == reed, "in the evening one goes home for a visit")
	_expect(Habitats.at_the_sanctuary(session).size() == 2 and not Habitats.at_the_sanctuary(session).has(first), "and is not in the sanctuary")
	session.clock.day += 1
	_expect(Habitats.visitor_in(session, Habitats.FERNWOOD) != first, "they take turns")
	session.world_state.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	_expect(Habitats.visitor_in(session, Habitats.POOL) == null and Habitats.visitor_in(session, Habitats.POND) == reed, "without a pool it goes to the pond")
	_beat(session, Habitats.HUSHED_FROM)
	_expect(Habitats.visitor_in(session, Habitats.FERNWOOD) == null, "nobody visits a place that is hunted empty")
	session.clock.seconds = WorldClock.start_of(WorldClock.Part.NIGHT)
	_expect(Habitats.away(session).is_empty(), "at night everybody is back")


func _test_gathered() -> void:
	var session := _new_session()
	var before := Habitats.small_ones_in(session, Habitats.FERNWOOD)
	_change(session, &"gathered_empty_cocoon", true)
	_expect(Habitats.is_picked(session, Habitats.FERNWOOD) and Habitats.small_ones_in(session, Habitats.FERNWOOD) == before - 1, "what is taken is missed")
	session.clock.day += Habitats.DAYS_TO_REGROW
	_expect(not Habitats.is_picked(session, Habitats.FERNWOOD) and Habitats.small_ones_in(session, Habitats.FERNWOOD) == before, "for a short while")


func _test_town() -> void:
	var session := _new_session()
	_expect(Habitats.has_mushrooms(session) and Habitats.patient(session).is_empty(), "on the first morning there are mushrooms and two free nests")


## A save from before all this has the great facts and no days.
func _test_old_save() -> void:
	var session := _new_session()
	session.world_state.set_fact(&"pool_snags_cleared", 3)
	session.world_state.set_fact(PathDecision.FACT, PathDecision.THROUGH)
	_expect(Habitats.has_settled(session, Habitats.POOL) and Habitats.small_ones_in(session, Habitats.POOL) == 3, "what was done long ago has grown")
	_expect(Habitats.small_ones_in(session, Habitats.FARMS) == 4 and Habitats.ease_in(session, Habitats.FARMS) == Habitats.Ease.CALM, "on the farms, too")
	session.world_state.set_fact(Habitats.BEATEN + Habitats.FERNWOOD, "many")
	session.world_state.set_fact(Habitats.BEATEN_KIND + Habitats.FERNWOOD, "nobody")
	_expect(Habitats.beaten_in(session, Habitats.FERNWOOD) == 0, "a damaged fact is none")


# --- Helpers -----------------------------------------------------------------


func _new_session() -> GameSession:
	var session := GameSession.new()
	session.party.append(_creature(&"ampust"))
	return session


func _creature(species: StringName) -> CreatureInstance:
	return CreatureInstance.new(ContentCatalog.creature(species), 5)


func _beat(session: GameSession, count: int, place := Vector2(1300, 700), species := &"cindervole") -> void:
	for index in count:
		Habitats.note_beaten(session, place, species)


## As the feature does it.
func _change(session: GameSession, fact: StringName, value: Variant) -> void:
	session.world_state.set_fact(fact, value)
	Habitats.note_fact(session, fact)


## All that the player could notice.
func _all_of(session: GameSession) -> Array:
	var result := [Habitats.has_mushrooms(session), Habitats.has_cress(session), Habitats.has_butter(session), Habitats.patient(session)]
	for habitat in Habitats.ALL:
		result.append_array([Habitats.small_ones_in(session, habitat), Habitats.nerve_in(session, habitat)])
	return result


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + label)
