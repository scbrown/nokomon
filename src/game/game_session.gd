class_name GameSession
extends RefCounted
## One play-through: the party, the sanctuary, the satchel and the world state.
## Screens and world features change the game through it, then call save().

## Sent at the start of every save, so that `player_position` can be brought up
## to date.
signal saving
signal save_failed(message: String)
## Who is in the party or the sanctuary, their order, or what anybody wears, the
## familiar too.
signal friends_changed
## Somebody has just been won over, and joined the party or went to the sanctuary.
signal friend_joined(friend: CreatureInstance, in_party: bool)
## The party has rested, at the clinic, in the sanctuary or after a lost battle. Sent before the
## save that follows, so facts set now are in it.
signal rested
## The storyteller says this beside the main story, see Telling.
signal told(line: String)

const MAX_PARTY_SIZE := SaveData.MAX_PARTY_SIZE

## In order; the first creature that can battle is sent out.
var party: Array[CreatureInstance] = []
## Friends who stay beside the clinic because the party was full.
var sanctuary: Array[CreatureInstance] = []
var inventory := InventoryModel.new()
## Loading replaces this object, but only before any world feature is set up.
var world_state := WorldState.new()
## Never in the party. Replaced together with the world state, which keeps it.
var familiar := Familiar.new(world_state)
## The time of day and the weather. Kept in the world state, and replaced with it.
var clock := WorldClock.new()
## What the player knows about creatures. Replaced together with the world state.
var journal := FieldJournal.new(world_state)
var player_position := Vector2.ZERO
## Where the game is saved; null keeps nothing.
var store: SaveStore
## The names of the packs that were on when the game was saved, and are not now.
var missing_packs: PackedStringArray = []
## Whether the creature of a spawn is tired after a battle. The world sets it, see
## WildCreatures; without a world nobody is asked.
var is_resting := Callable()
## A battle is saved only once it is over: save() does nothing until then.
var in_battle := false


## What to do next, for whoever stands at `place`: the same in the satchel, the pause menu and
## the questions of the field journal.
func goal(place := Vector2.INF) -> String:
	return StoryGuide.line(party, world_state, place, is_resting)


## The same for the line at the top, which is empty where the goal is not meant.
func goal_at_top(place: Vector2) -> String:
	return StoryGuide.line_at(place, party, world_state, is_resting)


## Take up the saved game. False means there is none to use, and nothing changed.
func continue_game() -> bool:
	if store == null:
		return false
	var data := store.load_save()
	if data == null:
		return false
	_read_save(data)
	return true


func save() -> bool:
	if store == null or in_battle:
		return false
	note_friends()
	saving.emit()
	if store.write(_make_save()):
		return true
	save_failed.emit(store.notice)
	return false


## A new friend joins the party, or the sanctuary when the party is full.
## Returns whether it joined the party.
func add_friend(creature: CreatureInstance) -> bool:
	var has_room := party.size() < MAX_PARTY_SIZE
	if has_room:
		party.append(creature)
	else:
		creature.heal()
		sanctuary.append(creature)
	friends_changed.emit()
	friend_joined.emit(creature, has_room)
	return has_room


## Everybody who travels along or stays at the sanctuary.
func friends() -> Array[CreatureInstance]:
	return party + sanctuary


## Write new friends into the journal, and those who have grown up.
func note_friends() -> void:
	journal.note_friends(friends())


## Two party members change places. The first place leads.
func swap_places(first: int, second: int) -> void:
	var creature := party[first]
	party[first] = party[second]
	party[second] = creature
	friends_changed.emit()


## A party member and a friend in the sanctuary change places. The index after
## the last one is a free place, so that a friend can also just stay or come
## along. Whoever stays rests. Refused, and nothing changes, when the party would
## be too large or have nobody left who can battle.
func exchange(party_index: int, sanctuary_index: int) -> bool:
	var staying := party[party_index] if party_index < party.size() else null
	var coming := sanctuary[sanctuary_index] if sanctuary_index < sanctuary.size() else null
	var next_party := party.duplicate()
	if staying != null:
		next_party.erase(staying)
	if coming != null:
		next_party.insert(mini(party_index, next_party.size()), coming)
	var can_battle := next_party.any(func(creature: CreatureInstance) -> bool: return not creature.is_fainted())
	if next_party.size() > MAX_PARTY_SIZE or not can_battle:
		return false
	party = next_party
	if coming != null:
		sanctuary.erase(coming)
	if staying != null:
		staying.heal()
		sanctuary.insert(mini(sanctuary_index, sanctuary.size()), staying)
	friends_changed.emit()
	return true


## The friend or the familiar who wears this accessory, or null. Where several wear one of
## it, the first of them: the familiar, then the party, then the sanctuary.
func wearer_of(accessory_id: StringName) -> Wearer:
	var wearers := wearers_of(accessory_id)
	return null if wearers.is_empty() else wearers[0]


## Everybody who wears one of this accessory, in the order of wearer_of().
func wearers_of(accessory_id: StringName) -> Array[Wearer]:
	return _wearers().filter(func(candidate: Wearer) -> bool: return candidate.cosmetics.values().has(accessory_id))


## So many can wear this accessory at a time: as many as the satchel holds of it, and one
## where it holds none.
func pairs_of(accessory_id: StringName) -> int:
	var entry := inventory.find_entry(accessory_id)
	return 1 if entry == null else maxi(1, entry.quantity)


## Who gives this accessory up when `who` puts it on: nobody while one of it is still free,
## and nobody for whoever wears one already.
func giving_up(who: Wearer, accessory_id: StringName) -> Wearer:
	var others := wearers_of(accessory_id)
	if others.has(who):
		return null
	return others[0] if others.size() >= pairs_of(accessory_id) else null


## Put an accessory on. As many wear it at a time as the satchel holds, so when all are
## in use it comes off one who wore it, see giving_up().
func dress(who: Wearer, accessory_id: StringName) -> bool:
	if not who.can_wear(accessory_id):
		return false
	var wearer := giving_up(who, accessory_id)
	if wearer != null:
		wearer.take_off(AttachmentPoints.accessory_point(accessory_id))
	who.wear(accessory_id)
	friends_changed.emit()
	return true


func undress(who: Wearer, point_name: StringName) -> void:
	if who.take_off(point_name):
		friends_changed.emit()


func _wearers() -> Array[Wearer]:
	var result: Array[Wearer] = [familiar]
	for creature in friends():
		result.append(creature)
	return result


## The creature to send into battle, or null when every one has fainted.
func next_fighter() -> CreatureInstance:
	for creature in party:
		if not creature.is_fainted():
			return creature
	return null


func needs_care() -> bool:
	return not patients().is_empty()


## Those in the party whom a rest would do good: hurt, with a status, or tired from
## tending somebody.
func patients() -> Array[CreatureInstance]:
	return party.filter(func(creature: CreatureInstance) -> bool:
		return creature.current_hp < creature.max_hp() or not creature.status.is_empty() or creature.has_tended
	)


## One member tends another, or itself. Returns the HP restored, or -1 if refused.
func tend(healer: int, patient: int) -> int:
	return Tending.tend(party[healer], party[patient])


func heal_party() -> void:
	for creature in party:
		creature.heal()
	rested.emit()


## Rest until this part of the day begins, and wake with everybody well.
func sleep_until(part: WorldClock.Part) -> void:
	clock.sleep_until(part)
	heal_party()


## The game as a save would hold it now, with the player at `at`, without writing
## anything or changing anything. A bug report carries this.
func snapshot(at: Vector2) -> Dictionary:
	var data := _make_save(false)
	data.player_position = at
	var encoded := data.encode()
	# As _make_save() writes them, without touching the world state.
	encoded.world[String(WorldClock.DAY_FACT)] = clock.day
	encoded.world[String(WorldClock.SECONDS_FACT)] = int(clock.seconds)
	return encoded


# What goes from the session into a save and back is decided in the next two
# functions and nowhere else.


## `writes_clock` false leaves the time of day out of the world state, for snapshot().
func _make_save(writes_clock := true) -> SaveData:
	var data := SaveData.new()
	data.party = party
	data.sanctuary = sanctuary
	if writes_clock:
		clock.write_facts(world_state)
	data.world = world_state
	data.inventory = inventory.entries()
	data.region = ExplorationWorld.REGION_ID
	data.player_position = player_position
	data.packs = Packs.names_on()
	return data


func _read_save(data: SaveData) -> void:
	party = data.party
	sanctuary = data.sanctuary
	world_state = data.world
	familiar = Familiar.new(world_state)
	clock = WorldClock.from_facts(world_state)
	journal = FieldJournal.new(world_state)
	inventory.replace_entries(data.inventory)
	player_position = data.player_position
	missing_packs.clear()
	for id in data.packs:
		if not Packs.names_on().has(id):
			missing_packs.append(data.packs[id])
	_undress_doubles()


## Older games let several friends wear the same accessory, more than the satchel holds of
## it. The latest keep it.
func _undress_doubles() -> void:
	var worn := {}
	var wearers := _wearers()
	wearers.reverse()
	for who in wearers:
		for point_name: StringName in who.cosmetics.keys():
			var accessory_id: StringName = who.cosmetics[point_name]
			worn[accessory_id] = worn.get(accessory_id, 0) + 1
			if worn[accessory_id] > pairs_of(accessory_id):
				who.take_off(point_name)
