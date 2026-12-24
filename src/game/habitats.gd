class_name Habitats
extends RefCounted
## What the pool, Fernwood, the farms, the ice pond and the icehouse remember of what the
## player did there, and what follows from it now. Only rules: no nodes, no input, no
## timers. Most of it is worked out from facts that are saved anyway: the two decisions,
## the snags, who was befriended and who lives in the sanctuary. The few facts of its own
## say when something happened. A save without them is one where nothing happened lately.
##
## Nothing here is a number for the player, and nothing here changes a battle, its EXP or
## how soon a creature comes back. The world shows it, see features/habitats.gd.

const FERNWOOD := &"fernwood"
const POOL := &"pool"
const FARMS := &"farms"
const POND := &"pond"
const ICEHOUSE := &"icehouse"
const ALL: Array[StringName] = [POOL, FERNWOOD, FARMS, POND, ICEHOUSE]

## How a place takes it when creatures are beaten there again and again on one day.
enum Ease { CALM, WARY, HUSHED }
## The pool as it is now.
enum Water { CHOKED, OPENED, FREE, FULL, DRY }

## Each of these is followed by the ID of a habitat.
const BEATEN := "habitat_beaten_"
const BEATEN_DAY := "habitat_beaten_day_"
const BEATEN_KIND := "habitat_beaten_kind_"
## Patches of trampled ground on which flowers stand now.
const FLOWERS := "habitat_flowers_"
const CHANGED_DAY := "habitat_changed_day_"
const TAKEN_DAY := "habitat_taken_day_"

## Beaten in one place on one day. Whoever goes where the hints say beats up to ten wild
## ones before Corin, in all places together, so they stay below both.
const WARY_FROM := 11
const HUSHED_FROM := 15
const MOST_BEATEN := 20
## So many are forgotten every night: after one night everybody is at ease again.
const FORGOTTEN_BY_NIGHT := 10
## So many leave a patch of trampled ground.
const FOR_A_PATCH := 3
const MOST_PATCHES := 3
## The ground is green again on the next morning, and in flower on the one after it.
const DAYS_TO_FLOWER := 2
## What was picked is back after so many days.
const DAYS_TO_REGROW := 2

## How much sooner wild creatures take notice of the player, and how much longer they take
## to trust them.
const NERVES: Dictionary[Ease, float] = {Ease.CALM: 1.0, Ease.WARY: 1.35, Ease.HUSHED: 1.7}
## Where a friend from here has told of the player, everybody is a little braver.
const NERVE_AMONG_FRIENDS := 0.8

## The fact and the habitat that it changes for good.
const CHANGES: Dictionary[StringName, StringName] = {
	&"water_goes_to": POOL, &"pool_snags_cleared": POOL, &"old_path_goes": FARMS, &"befriended_frazel": ICEHOUSE,
}
## What is picked for the milliner, and where it is missed for a while.
const PICKED: Dictionary[StringName, StringName] = {
	&"gathered_marsh_marigold": POOL, &"gathered_empty_cocoon": FERNWOOD,
}
const NEWT_JOINED := &"brackenewt_joined"
const SNAGS := 3

## The pool with its banks, and the corner of the lane where a Mirewarden may come out.
const POOL_AREAS: Array[Rect2] = [Rect2(1482, 501, 360, 348), Rect2(1458, 825, 180, 60)]
## In front of the icehouse, with its keeper and the sledge.
const ICEHOUSE_AREA := Rect2(516, 846, 324, 240)


# --- Places ------------------------------------------------------------------


## The habitat that a place in the world belongs to, or nothing.
static func at(place: Vector2) -> StringName:
	if PondInside.has_place(place):
		return POND
	if IcehouseInside.has_place(place) or ICEHOUSE_AREA.has_point(place):
		return ICEHOUSE
	if ExplorationWorld.is_at_farms(place):
		return FARMS
	if POOL_AREAS.any(func(area: Rect2) -> bool: return area.has_point(place)):
		return POOL
	var forest := Rect2(ExplorationWorld.SETTLEMENT_RIGHT, 0, ExplorationWorld.HOLLOW_X - ExplorationWorld.SETTLEMENT_RIGHT, ExplorationWorld.WORLD_SIZE.y)
	return FERNWOOD if forest.has_point(place) else &""


## Where a species comes from, or nothing. Whoever has grown up comes from where they were small.
static func home_of(species: StringName) -> StringName:
	var first := _first_form(species)
	for spawn in ContentCatalog.spawns():
		if spawn.creature == first:
			return at(spawn.position)
	return &""


static func _first_form(species: StringName) -> StringName:
	var before := FieldJournal.form_before(species)
	return species if before == null else _first_form(before.id)


# --- What happened -----------------------------------------------------------


## The player has beaten a wild creature here.
static func note_beaten(session: GameSession, place: Vector2, species: StringName) -> void:
	var habitat := at(place)
	if habitat.is_empty():
		return
	var facts := session.world_state
	var flowers := flowers_in(session, habitat)
	var beaten := beaten_in(session, habitat)
	# The kind goes first and the day last, so whoever waits for the count finds it all.
	facts.set_fact(BEATEN_KIND + habitat, String(species))
	facts.set_fact(FLOWERS + habitat, flowers)
	facts.set_fact(BEATEN_DAY + habitat, session.clock.day)
	facts.set_fact(BEATEN + habitat, mini(beaten + 1, MOST_BEATEN))


## A fact has changed. Some of them are a change of a habitat, and that has its day.
static func note_fact(session: GameSession, fact: StringName) -> void:
	if CHANGES.has(fact):
		session.world_state.set_fact(CHANGED_DAY + CHANGES[fact], session.clock.day)
		if fact == WaterDecision.FACT:
			# Whoever lived in the pool goes to the pond, or need not.
			session.world_state.set_fact(CHANGED_DAY + POND, session.clock.day)
	elif PICKED.has(fact) and session.world_state.get_fact(fact):
		session.world_state.set_fact(TAKEN_DAY + PICKED[fact], session.clock.day)


# --- How it is now -----------------------------------------------------------


## How many wild ones were beaten here lately.
static func beaten_in(session: GameSession, habitat: StringName) -> int:
	return maxi(0, _number(session, BEATEN, habitat) - FORGOTTEN_BY_NIGHT * _days_since(session, BEATEN_DAY, habitat))


static func ease_in(session: GameSession, habitat: StringName) -> Ease:
	var beaten := beaten_in(session, habitat)
	if beaten >= HUSHED_FROM:
		return Ease.HUSHED
	return Ease.WARY if beaten >= WARY_FROM else Ease.CALM


## Patches of ground that are trampled now, from today's battles.
static func patches_in(session: GameSession, habitat: StringName) -> int:
	return _patches(session, habitat) if _days_since(session, BEATEN_DAY, habitat) == 0 else 0


## And those of yesterday, where something green comes up.
static func sprouts_in(session: GameSession, habitat: StringName) -> int:
	return _patches(session, habitat) if _days_since(session, BEATEN_DAY, habitat) == 1 else 0


## Turned ground is good for flowers. They stay.
static func flowers_in(session: GameSession, habitat: StringName) -> int:
	var flowers := _number(session, FLOWERS, habitat)
	if _days_since(session, BEATEN_DAY, habitat) >= DAYS_TO_FLOWER:
		flowers = maxi(flowers, _patches(session, habitat))
	return flowers


static func _patches(session: GameSession, habitat: StringName) -> int:
	return clampi(_number(session, BEATEN, habitat) / FOR_A_PATCH, 0, MOST_PATCHES)


## A night has gone by since the last great change. In an older save it was long ago.
static func has_settled(session: GameSession, habitat: StringName) -> bool:
	return _days_since(session, CHANGED_DAY, habitat) >= 1


## Something was picked here a short while ago.
static func is_picked(session: GameSession, habitat: StringName) -> bool:
	return _days_since(session, TAKEN_DAY, habitat) < DAYS_TO_REGROW


static func water(session: GameSession) -> Water:
	match WaterDecision.made(session.world_state):
		WaterDecision.TOWN:
			return Water.DRY
		WaterDecision.POOL:
			return Water.FULL
	var cleared := int(session.world_state.get_fact(&"pool_snags_cleared", 0))
	if cleared >= SNAGS:
		return Water.FREE
	return Water.OPENED if cleared > 0 else Water.CHOKED


static func is_ice_fetched(session: GameSession) -> bool:
	return session.world_state.get_fact(ContentCatalog.spawn(&"frazel").fact())


## How much sooner or later than elsewhere a wild creature is wary of the player.
static func nerve_in(session: GameSession, habitat: StringName) -> float:
	var nerve := NERVES[ease_in(session, habitat)]
	return nerve if visitors_for(session, habitat).is_empty() else nerve * NERVE_AMONG_FRIENDS


## Small animals here by day: frogs at the pool and the pond, birds elsewhere.
static func small_ones_in(session: GameSession, habitat: StringName) -> int:
	var most := 0
	var settled := has_settled(session, habitat)
	match habitat:
		FERNWOOD:
			most = 4
		POOL:
			# In a dry pool these are the finches on the thistles.
			match water(session):
				Water.OPENED:
					most = 1
				Water.FREE, Water.DRY:
					most = 3 if settled else 1
				Water.FULL:
					most = 4 if settled else 2
		FARMS:
			most = 2
			if settled:
				most = {PathDecision.THROUGH: 4, PathDecision.AROUND: 1, PathDecision.LANE: 3}.get(PathDecision.made(session.world_state), 2)
		POND:
			most = 3 if water(session) == Water.DRY and settled else 0
		ICEHOUSE:
			most = 2 if is_ice_fetched(session) and settled else 0
	if most == 0:
		return 0
	# It was the Frazel that kept the birds from the icehouse.
	var missing := missing_from(session, habitat) if habitat != ICEHOUSE else 0
	most = maxi(1, most - missing - int(is_picked(session, habitat)))
	match ease_in(session, habitat):
		Ease.WARY:
			return ceili(most / 2.0)
		Ease.HUSHED:
			return 0
	return most


# --- Friends from here -------------------------------------------------------


## Creatures of this place who have gone with the player for good, while nobody of their
## kind lives in the sanctuary, from where they come to visit. At most two count.
static func missing_from(session: GameSession, habitat: StringName) -> int:
	var missing := 0
	for spawn in ContentCatalog.spawns():
		if spawn.always_another or at(spawn.position) != habitat:
			continue
		var is_gone: bool = session.world_state.get_fact(spawn.fact())
		if spawn.creature == &"brackenewt":
			is_gone = session.world_state.get_fact(NEWT_JOINED)
		var has_kin := session.sanctuary.any(
			func(friend: CreatureInstance) -> bool: return _first_form(friend.definition.id) == spawn.creature
		)
		# Another of its kind has moved in already.
		var has_heir := ContentCatalog.spawns().any(
			func(other: SpawnDefinition) -> bool: return other.after == spawn.id
		)
		missing += int(is_gone and not has_kin and not has_heir)
	return mini(missing, 2)


## Friends in the sanctuary who like to come here in the evening. When the pool is dry its
## own go to the pond.
static func visitors_for(session: GameSession, habitat: StringName) -> Array[CreatureInstance]:
	var is_dry := water(session) == Water.DRY
	return session.sanctuary.filter(func(friend: CreatureInstance) -> bool:
		var home := home_of(friend.definition.id)
		if home == POOL and is_dry:
			home = POND
		return home == habitat
	)


## Who is here now, or null. They take turns, one each evening, and nobody comes to a place
## that has gone quiet.
static func visitor_in(session: GameSession, habitat: StringName) -> CreatureInstance:
	if session.clock.part() != WorldClock.Part.EVENING:
		return null
	return visitor_on(session, habitat, session.clock.day)


## Who comes on the evening of this day.
static func visitor_on(session: GameSession, habitat: StringName, day: int) -> CreatureInstance:
	var friends := visitors_for(session, habitat)
	if friends.is_empty() or ease_in(session, habitat) == Ease.HUSHED:
		return null
	return friends[day % friends.size()]


## Friends who are not in the sanctuary now, because they are visiting.
static func away(session: GameSession) -> Array[CreatureInstance]:
	var result: Array[CreatureInstance] = []
	for habitat in ALL:
		var visitor := visitor_in(session, habitat)
		if visitor != null:
			result.append(visitor)
	return result


## Those who are there.
static func at_the_sanctuary(session: GameSession) -> Array[CreatureInstance]:
	var gone := away(session)
	return session.sanctuary.filter(func(friend: CreatureInstance) -> bool: return not gone.has(friend))


# --- What the town has of it -------------------------------------------------


## The habitat that is worst off, if one is not at ease now, or nothing.
static func uneasy(session: GameSession) -> StringName:
	var worst := &""
	for habitat in ALL:
		if ease_in(session, habitat) != Ease.CALM and (worst.is_empty() or beaten_in(session, habitat) > beaten_in(session, worst)):
			worst = habitat
	return worst


## The species of the wild creature that lies at the clinic now, or nothing.
static func patient(session: GameSession) -> StringName:
	var habitat := uneasy(session)
	if habitat.is_empty():
		return &""
	var species := StringName(str(session.world_state.get_fact(BEATEN_KIND + habitat, "")))
	return species if ContentCatalog.creature(species) != null else &""


## Somebody picks mushrooms in Fernwood, as long as it is quiet there.
static func has_mushrooms(session: GameSession) -> bool:
	return ease_in(session, FERNWOOD) == Ease.CALM


## Cress wants clear water, and a day.
static func has_cress(session: GameSession) -> bool:
	return water(session) in [Water.FREE, Water.FULL] and has_settled(session, POOL) and ease_in(session, POOL) != Ease.HUSHED


static func has_butter(session: GameSession) -> bool:
	return is_ice_fetched(session) and has_settled(session, ICEHOUSE)


# -----------------------------------------------------------------------------


static func _number(session: GameSession, kind: String, habitat: StringName) -> int:
	var value: Variant = session.world_state.get_fact(StringName(kind + habitat), 0)
	return value if value is int else 0


## A very long time when there is no such day.
static func _days_since(session: GameSession, kind: String, habitat: StringName) -> int:
	var day := _number(session, kind, habitat)
	return maxi(0, session.clock.day - day) if day > 0 else 1000
