class_name BattleAction
extends RefCounted
## One choice for a turn. BattleState.available_actions() lists the ones allowed
## now; submit() takes one of those, or an equal one made here.

enum Kind { MOVE, SWITCH, OFFER, WITHDRAW }

var kind := Kind.MOVE
## For MOVE: a MoveDefinition ID.
var move_id: StringName
## For SWITCH: who comes in, by its place in the party.
var party_index := -1


static func use_move(id: StringName) -> BattleAction:
	var action := BattleAction.new()
	action.move_id = id
	return action


static func switch_to(index: int) -> BattleAction:
	var action := BattleAction.new()
	action.kind = Kind.SWITCH
	action.party_index = index
	return action


## Offer food to a wild creature. Whoever submits this takes the treat out of the
## satchel: the battle knows no items.
static func offer() -> BattleAction:
	var action := BattleAction.new()
	action.kind = Kind.OFFER
	return action


static func withdraw() -> BattleAction:
	var action := BattleAction.new()
	action.kind = Kind.WITHDRAW
	return action


func equals(other: BattleAction) -> bool:
	return kind == other.kind and move_id == other.move_id and party_index == other.party_index


func _to_string() -> String:
	match kind:
		Kind.MOVE:
			return "move %s" % move_id
		Kind.SWITCH:
			return "switch to %d" % party_index
		Kind.OFFER:
			return "offer"
	return "withdraw"
