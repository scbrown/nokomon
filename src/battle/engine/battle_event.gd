class_name BattleEvent
extends RefCounted
## One thing that happened, for the screen to show. Events come in the order they
## happened. `side` is whose creature it happened to: 0 the player's, 1 the
## opponent's. The numbers in `data` are the ones after the event, because the
## creatures themselves already hold the end of the turn.
##
## kind             data
## entered          index (in the party), hp, status, fresh (it was sent in by choice)
## left             index
## move             move, kind (strike, guard, hinder, recover)
## missed           move, status (the reason why nothing happens)
## damage           amount, hp, cause (a move or status ID), effectiveness,
##                  weakness (the status that made it worse, or empty)
## heal             amount (0 when nothing was missing), hp, cause (a move or trait ID)
## stage            stat, change (0 at the limit), stage, cause (a move or trait ID)
## status           status
## status_blocked   status, trait (empty when the present status is the reason)
## status_ended     status
## recovering       turns (it will heal at the end of each of them)
## guarded          factor (for damage taken this turn)
## counter_ready    factor (waiting for a hit this turn)
## counter_charged  factor (for its next technique)
## hurrying         - (its next technique comes first)
## welcome_ready    - (whoever comes in next on this side recovers)
## fainted          -
## offered          accepted, hint (what it needs, when it refuses)
## ended            result; side is always 0

var kind: StringName
var side: int
var data: Dictionary


func _init(event_kind: StringName, event_side: int, event_data := {}) -> void:
	kind = event_kind
	side = event_side
	data = event_data


func _to_string() -> String:
	return "%d %s %s" % [side, kind, data]
