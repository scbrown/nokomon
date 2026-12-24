extends SceneTree
## The habitats remember. First the rules of Habitats alone: somebody who plays normally
## changes nothing by battling, a place that is hunted empty recovers in one night, and
## the two decisions, the snags, friends and gathered things each show. Then the notes of
## the journal, and the main scene with a temporary save: what is about, a friend who
## visits, the nest at the clinic, the baskets at the stall, and all of it after a restart.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Feature := preload("res://src/world/features/habitats.gd")
const Stall := preload("res://src/world/features/bread_stall.gd")

var failures := 0
var _folder: DirAccess
var _path: String
var _main: Main


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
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
	_test_place_notes()
	_test_small_life()
	_test_nerves()
	_folder = DirAccess.create_temp("nokomon_habitats_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _test_battle_counts()
	await _test_in_the_world()
	await _test_visit_in_the_world()
	await _test_after_restart()
	_test_places_are_free()
	_main.free()
	_folder = null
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


# --- The journal -------------------------------------------------------------


func _test_place_notes() -> void:
	var session := _new_session()
	for habitat in Habitats.ALL:
		_expect(PlaceNotes.TITLES.has(habitat) and PlaceNotes.LOOKS.has(habitat), "%s has a page" % habitat)
		_expect(PlaceNotes.lines(session, habitat).is_empty(), "nobody has been at %s, so nothing is written" % habitat)
	PlaceNotes.note_look(session, Habitats.POOL)
	var before := PlaceNotes.lines(session, Habitats.POOL)
	_expect(before.size() == 1, "one look, one line")
	_change(session, WaterDecision.FACT, WaterDecision.TOWN)
	_expect(PlaceNotes.lines(session, Habitats.POOL) == before, "the page does not know what the player has not seen")
	PlaceNotes.note_look(session, Habitats.POOL)
	_expect(PlaceNotes.lines(session, Habitats.POOL)[0] == PlaceNotes.LOOKS[Habitats.POOL]["dry"], "now they have")
	for what: String in ["picked", "frogs", "kingcups"]:
		PlaceNotes.note(session, Habitats.POOL, what)
	_expect(PlaceNotes.lines(session, Habitats.POOL).slice(1) == PackedStringArray([PlaceNotes.WORDS["picked"]]), "beside a dry bed the page speaks of no frogs: %s" % PlaceNotes.lines(session, Habitats.POOL))
	PlaceNotes.note(session, Habitats.POND, "frogs")
	PlaceNotes.note_look(session, Habitats.POND)
	_expect(PlaceNotes.lines(session, Habitats.POND).has(PlaceNotes.WORDS["frogs"]), "but at the pond it does")
	for what: String in ["finches", "trampled", "quiet"]:
		PlaceNotes.note(session, Habitats.FERNWOOD, what)
	PlaceNotes.note(session, Habitats.FERNWOOD, "finches")
	_expect(PlaceNotes.notes(session, Habitats.FERNWOOD) == PackedStringArray(["finches", "trampled", "quiet"]), "each is noted once")
	PlaceNotes.note(session, Habitats.FERNWOOD, "back")
	_expect(PlaceNotes.notes(session, Habitats.FERNWOOD) == PackedStringArray(["finches", "trampled", "back"]), "and a place that is well again says so")
	PlaceNotes.note(session, Habitats.FARMS, "back")
	_expect(PlaceNotes.notes(session, Habitats.FARMS).is_empty(), "nobody is back who was never gone")
	# No meter and no number, for any state.
	for habitat in Habitats.ALL:
		for text: String in PlaceNotes.LOOKS[habitat].values() + PlaceNotes.WORDS.values():
			_expect(not RegEx.create_from_string("[0-9%]").search(text), "no numbers: " + text)
	session.world_state.set_fact(PlaceNotes.NOTES + Habitats.POND, "frogs,nonsense")
	_expect(PlaceNotes.notes(session, Habitats.POND) == PackedStringArray(["frogs"]), "a damaged note is left out")


# --- Small animals -----------------------------------------------------------


func _test_small_life() -> void:
	var near := {}
	for nerve: float in [0.8, 1.0, 1.7]:
		var bird := SmallLife.new(SmallLife.Kind.BIRD, Vector2.ZERO, 7)
		bird.nerve = nerve
		var player := Vector2(600, 0)
		while bird.state != SmallLife.State.LEAVE and player.x > 0.0:
			player.x -= 2.0
			bird.step(1.0 / 60.0, player, true)
		near[nerve] = player.x
	_expect(near[0.8] < near[1.0] and near[1.0] < near[1.7], "how near they let somebody come: %s" % near)
	var finch := SmallLife.new(SmallLife.Kind.BIRD, Vector2.ZERO, 3)
	for step in 600:
		finch.step(1.0 / 60.0, Vector2(80, 0), false)
	_expect(finch.state != SmallLife.State.AWAY and finch.place.length() <= SmallLife.ROAM + 1.0, "whoever stands still is let alone")
	finch.step(1.0 / 60.0, Vector2(80, 0), true)
	_expect(finch.state == SmallLife.State.LEAVE and finch.has_left, "a step, and it is off")
	for step in 60 * 5:
		finch.step(1.0 / 60.0, Vector2(80, 0), true)
	_expect(finch.is_away() and finch.opacity() == 0.0, "and gone")
	for step in 60 * 12:
		finch.step(1.0 / 60.0, Vector2(900, 0), true)
	_expect(not finch.is_away() and finch.height == 0.0, "it comes back when nobody is there")


## How near wild creatures let somebody come, and that all of them can still be met.
func _test_nerves() -> void:
	var seconds := {}
	var fled := {}
	for nerve: float in [0.8, 1.0, 1.7]:
		var view := CreatureBehavior.PlayerView.new()
		var home := Rect2(-400, -400, 800, 800)
		var shy := WaryBehavior.new(home, 5)
		shy.nerve = nerve
		view.place = Vector2(299, 0)
		shy.step(0.01, Vector2.ZERO, view)
		while shy.state == CreatureBehavior.State.WATCH and view.place.x > 0.0:
			view.place.x -= 1.0
			shy.step(0.001, Vector2.ZERO, view)
		fled[nerve] = view.place.x
		shy = WaryBehavior.new(home, 5)
		shy.nerve = nerve
		view.place = Vector2(250, 0)
		seconds[nerve] = 0.0
		view.still_seconds = 0.0
		while shy.state != CreatureBehavior.State.SETTLED and seconds[nerve] < 10.0:
			seconds[nerve] += 0.05
			view.still_seconds += 0.05
			shy.step(0.05, Vector2.ZERO, view)
		var bold := CuriousBehavior.new(home, 5)
		bold.nerve = nerve
		var place := Vector2.ZERO
		view.place = Vector2(150, 0)
		for step in 300:
			place += bold.step(0.02, place, view) * 0.02
		_expect(bold.state == CreatureBehavior.State.WAIT, "a curious one still comes over, nerve %s" % nerve)
	_expect(fled[0.8] < fled[1.0] and fled[1.0] < fled[1.7], "a shy one runs sooner where many were beaten: %s" % fled)
	_expect(is_equal_approx(fled[1.0], WaryBehavior.FLEE_DISTANCE - 1.0), "and on a common day as ever: %s" % fled[1.0])
	_expect(seconds[0.8] < seconds[1.0] and seconds[1.0] < seconds[1.7] and seconds[1.7] < 2.5, "and trusts later, but it does: %s" % seconds)


# --- In the running game -----------------------------------------------------


func _start(facts := {}, sanctuary: Array[StringName] = [], day := 3, seconds := 200.0) -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_path)
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	_main.session.world_state.set_fact(&"party_explained", true)
	for fact: StringName in facts:
		_main.session.world_state.set_fact(fact, facts[fact])
	for species in sanctuary:
		_main.session.sanctuary.append(_creature(species))
	root.add_child(_main)
	_main.session.clock.day = day
	_main.session.clock.seconds = seconds
	_main.session.clock.turned.emit()
	await _wait(3)


func _feature() -> WorldFeature:
	return _main.world.get_node("Habitats")


## Somebody who beats a wild creature leaves that in the same save as the EXP.
func _test_battle_counts() -> void:
	await _start()
	_main.world.place_player(Vector2(1300, 640))
	for creature in _main.world._creatures:
		creature.leave(1000.0)
	await _settle_battle(&"withdrawn", BattleState.Kind.WILD, [_creature(&"mossling")])
	_expect(Habitats.beaten_in(_main.session, Habitats.FERNWOOD) == 0, "who withdraws has beaten nobody")
	await _settle_battle(&"won", BattleState.Kind.RIVAL, [_creature(&"gloamoth")])
	_expect(Habitats.beaten_in(_main.session, Habitats.FERNWOOD) == 0, "Corin's friends do not live here")
	await _settle_battle(&"won", BattleState.Kind.WILD, [_creature(&"mossling")])
	_expect(Habitats.beaten_in(_main.session, Habitats.FERNWOOD) == 1, "a wild one that was beaten counts")
	await _wait(3)
	_main.free()
	DirAccess.remove_absolute(_path)


func _test_in_the_world() -> void:
	await _start()
	var facts := _main.session.world_state
	_expect(_count(&"finch") == 4 and _count(&"lark") == 2 and _count(&"frog") == 0 and _count(&"wagtail") == 0, "on a common day")
	_expect(_stall()._mushrooms.texture == WorldArt.generated("habitat_goods_mushrooms") and not _stall()._cress.visible and not _stall()._butter.visible, "mushrooms beside the bread")
	var inside: ClinicInside = _main.world.get_node("Clinic").inside
	_expect(inside.free_nests() == 2, "two free nests")
	# From far away nobody sees anything.
	_main.world.place_player(Vector2(430, 500))
	await _wait(40)
	_expect(not PlaceNotes.has_been_anywhere(_main.session), "nothing is written about places without having been there")
	for wild in _main.world._creatures:
		wild.leave(1000.0)
	_main.world.place_player(Vector2(1149, 480))
	await _wait(40)
	_expect(PlaceNotes.notes(_main.session, Habitats.FERNWOOD).has("finches"), "the player has seen finches: %s" % PlaceNotes.notes(_main.session, Habitats.FERNWOOD))
	_expect(not PlaceNotes.has_been(_main.session, Habitats.FARMS), "and no farms")

	_beat(_main.session, Habitats.HUSHED_FROM)
	await _wait(40)
	_expect(_count(&"finch") == 0 and _count(&"lark") == 2, "after a day of battles Fernwood is quiet, and the farms are not")
	_expect(PlaceNotes.notes(_main.session, Habitats.FERNWOOD).has("quiet"), "which is noted")
	_expect(_wild("Cindervole").behavior_rules.nerve > 1.0, "wild ones are uneasy")
	_expect(_stall()._mushrooms.texture == WorldArt.generated("habitat_goods_empty"), "the basket is empty")
	_expect(inside.free_nests() == 1 and inside._kept.creature_id() == &"cindervole", "a wild one lies at the clinic")
	await _heal_with_one_nest(inside)
	_main.session.sleep_until(WorldClock.Part.MORNING)
	await _wait(3)
	_expect(_count(&"finch") == 4 and inside.free_nests() == 2, "after one night all of it is over")
	_expect(_stall()._mushrooms.texture == WorldArt.generated("habitat_goods_mushrooms"), "and somebody has picked mushrooms")
	_expect(_wild("Cindervole").behavior_rules.nerve == 1.0, "nobody is uneasy any more")

	for cleared in range(1, 4):
		facts.set_fact(&"pool_snags_cleared", cleared)
	facts.set_fact(&"befriended_frazel", true)
	await _wait(3)
	_expect(_count(&"frog") == 1 and not _stall()._cress.visible, "the first frog is in the pool")
	_main.session.sleep_until(WorldClock.Part.MORNING)
	await _wait(3)
	_expect(_count(&"frog") == 3 and _count(&"wagtail") == 2, "a day later there are more, and birds at the icehouse")
	_expect(_prints_at_the_pool() == ["frog"], "and the prints of the frogs are there in the morning: %s" % [_prints_at_the_pool()])
	_expect(_stall()._cress.visible and _stall()._butter.visible, "cress and butter are for sale")
	_expect(_stall()._goods_lines().size() == 3, "the board tells of all three")
	facts.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	_main.session.sleep_until(WorldClock.Part.MORNING)
	await _wait(3)
	_expect(_feature().small.filter(func(animal: SmallAnimal) -> bool: return animal.kind == &"frog").all(
		func(animal: SmallAnimal) -> bool: return Habitats.at(animal.life.spot) == Habitats.POND
	) and _count(&"frog") == 3, "from a dry pool they have gone to the pond")
	_expect(_prints_at_the_pool() == ["bird"], "and only birds leave prints there: %s" % [_prints_at_the_pool()])
	_main.free()
	DirAccess.remove_absolute(_path)


## The whole party is still healed, one after the other.
func _heal_with_one_nest(inside: ClinicInside) -> void:
	for species: StringName in [&"mossling", &"gloamoth"]:
		_main.session.party.append(_creature(species))
	for friend in _main.session.party:
		friend.current_hp = 1
	_main.world.get_node("Clinic")._see_doctor()
	var most := 0
	for step in 600:
		await _wait(1)
		most = maxi(most, inside._patients.size())
		if _main.dialogue.visible and step % 6 == 0:
			_go_on()
		if not _main.dialogue.visible and not _main.session.needs_care():
			break
	_expect(most == 1, "with a wild one in the other nest there is one at a time: %d" % most)
	_expect(not _main.session.needs_care(), "and everybody is well in the end")


func _test_visit_in_the_world() -> void:
	await _start({&"befriended_mossling": true}, [&"mossling", &"ampust"])
	var inside: ClinicInside = _main.world.get_node("Clinic").inside
	var tuft := _main.session.sanctuary[0]
	_expect(_feature().visitors.is_empty() and inside.guests.size() == 2, "by day both are in the sanctuary")
	_main.session.clock.sleep_until(WorldClock.Part.EVENING)
	await _wait(3)
	var visitors: Dictionary = _feature().visitors
	_expect(visitors.keys() == [Habitats.FERNWOOD] and visitors.values()[0].friend == tuft, "in the evening Mossling is in Fernwood")
	_expect(inside.guests.size() == 1 and inside.guests[0].friend != tuft, "and not in two places at once")
	if visitors.is_empty():
		_main.free()
		return
	for wild in _main.world._creatures:
		wild.leave(1000.0)
	_main.world.place_player(visitors[Habitats.FERNWOOD].feet() + Vector2(0, 45))
	await _wait(40)
	_expect(_main.world.mark_place() != WorldFeature.NOBODY and _main.world.try_interact(), "one can greet it")
	await _wait(2)
	_expect(_main.dialogue.visible, "and it answers")
	_expect(PlaceNotes.notes(_main.session, Habitats.FERNWOOD).has("visitor"), "the journal has it")
	while _main.dialogue.visible:
		_go_on()
		await _wait(6)
	_main.session.clock.sleep_until(WorldClock.Part.NIGHT)
	await _wait(3)
	_expect(_feature().visitors.is_empty() and inside.guests.size() == 2, "at night it is back")
	_main.session.clock.sleep_until(WorldClock.Part.MORNING)
	await _wait(40)
	_expect(PlaceNotes.notes(_main.session, Habitats.FERNWOOD).has("visited"), "its prints are there in the morning")


## The same scene goes on: what a place remembers is in the save.
func _test_after_restart() -> void:
	_beat(_main.session, Habitats.WARY_FROM)
	# The player looks around first, and the note of it is saved with the rest.
	await _wait(40)
	var before := _all_of(_main.session)
	var known := PlaceNotes.lines(_main.session, Habitats.FERNWOOD)
	_expect(_main.session.save(), "saved")
	_main.free()
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_path)
	root.add_child(_main)
	await _wait(3)
	_expect(_all_of(_main.session) == before and Habitats.ease_in(_main.session, Habitats.FERNWOOD) == Habitats.Ease.WARY, "a place remembers after a restart")
	_expect(PlaceNotes.lines(_main.session, Habitats.FERNWOOD) == known, "and the journal, too")


## Whoever visits stands where one can walk, and belongs to the place where they are.
func _test_places_are_free() -> void:
	for habitat: StringName in Feature.VISITS:
		var home: Rect2 = Feature.VISITS[habitat]
		for corner: Vector2 in [home.position, home.end, home.get_center()]:
			_expect(not _main.world._is_blocked(corner), "%s: a friend can stand at %s" % [habitat, corner])
			_expect(Habitats.at(corner) in [habitat, Habitats.FERNWOOD], "%s is at %s" % [corner, habitat])
	for habitat: StringName in Feature.PATCHES:
		for middle: Vector2 in Feature.PATCHES[habitat]:
			_expect(Habitats.at(middle) == habitat and not _main.world._is_blocked(middle), "%s: open ground at %s, in '%s'" % [habitat, middle, Habitats.at(middle)])


# --- Helpers -----------------------------------------------------------------


func _count(kind: StringName) -> int:
	return _feature().small.filter(func(animal: SmallAnimal) -> bool: return animal.kind == kind).size()


## Whose they are, each once.
func _prints_at_the_pool() -> Array:
	var kinds := {}
	for sprite: Node in _feature()._still.get_children():
		if sprite is Sprite2D and sprite.position in _feature().PRINTS[Habitats.POOL]:
			for kind: String in ["frog", "bird"]:
				if sprite.texture == WorldArt.generated("habitat_prints_" + kind):
					kinds[kind] = true
	return kinds.keys()


func _stall() -> WorldFeature:
	return _main.world.get_node("BreadStall")


func _wild(species_name: String) -> VisibleCreature:
	return _main.world.creature_named(species_name)


## As after a battle in the game, and on from the summary of the EXP.
func _settle_battle(result: StringName, kind: BattleState.Kind, opponents: Array[CreatureInstance]) -> void:
	_main._settle_battle(result, kind, opponents)
	for step in 20:
		await _wait(1)
		if not _main.progress.visible:
			return
		_main.progress._advance()
	_expect(false, "the summary comes to an end")


func _go_on() -> void:
	_main.dialogue._answered.emit(_main.dialogue._selected_option())


func _wait(steps: int) -> void:
	for step in steps:
		await physics_frame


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
