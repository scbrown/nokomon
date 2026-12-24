class_name GameSession
extends RefCounted
## One play-through: the party, the sanctuary, the satchel and the world state.
## Screens and world features change the game through it, then call save().

## Sent at the start of every save, so that `player_position` can be brought up
## to date.
signal saving
signal save_failed(message: String)
## The party has rested, at the clinic or after a lost battle. Sent before the
## save that follows, so facts set now are in it.
signal rested

const MAX_PARTY_SIZE := SaveData.MAX_PARTY_SIZE

## In order; the first creature that can battle is sent out.
var party: Array[CreatureInstance] = []
## Friends who stay beside the clinic because the party was full.
var sanctuary: Array[CreatureInstance] = []
var inventory := InventoryModel.new()
## Loading replaces this object, but only before any world feature is set up.
var world_state := WorldState.new()
var player_position := Vector2.ZERO
## Where the game is saved; null keeps nothing.
var store: SaveStore
## A battle is saved only once it is over: save() does nothing until then.
var in_battle := false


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
	saving.emit()
	if store.write(_make_save()):
		return true
	save_failed.emit(store.notice)
	return false


## A new friend joins the party, or the sanctuary when the party is full.
## Returns whether it joined the party.
func add_friend(creature: CreatureInstance) -> bool:
	var has_room := party.size() < MAX_PARTY_SIZE
	(party if has_room else sanctuary).append(creature)
	return has_room


## The creature to send into battle, or null when every one has fainted.
func next_fighter() -> CreatureInstance:
	for creature in party:
		if not creature.is_fainted():
			return creature
	return null


func needs_care() -> bool:
	return not patients().is_empty()


## Those in the party who are hurt or have a status.
func patients() -> Array[CreatureInstance]:
	return party.filter(func(creature: CreatureInstance) -> bool:
		return creature.current_hp < creature.max_hp() or not creature.status.is_empty()
	)


func heal_party() -> void:
	for creature in party:
		creature.current_hp = creature.max_hp()
		creature.status = &""
	rested.emit()


# What goes from the session into a save and back is decided in the next two
# functions and nowhere else.


func _make_save() -> SaveData:
	var data := SaveData.new()
	data.party = party
	data.sanctuary = sanctuary
	data.world = world_state
	data.inventory = inventory.entries()
	data.region = ExplorationWorld.REGION_ID
	data.player_position = player_position
	return data


func _read_save(data: SaveData) -> void:
	party = data.party
	sanctuary = data.sanctuary
	world_state = data.world
	inventory.replace_entries(data.inventory)
	player_position = data.player_position
