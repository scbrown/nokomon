class_name MoveEffect
extends Resource
## One thing a move does besides its damage. A move's effects happen in order,
## after its damage. `on_self` chooses the user, otherwise the opponent.

enum Kind {
	## Move `stat` by `amount` stages; negative lowers it.
	STAGE,
	## Give `status`, for `turns` turns or, when 0, for the status's own length.
	STATUS,
	## Restore `amount` of maximum HP: at once, or at the end of each of the next
	## `turns` turns when that is not 0.
	HEAL,
	## End the status.
	CLEANSE,
	## Multiply damage taken for the rest of this turn by `amount`.
	GUARD,
	## Prepare a counter: if a technique hits the user this turn, the user's next
	## technique deals `amount` times its damage. This deals no damage itself.
	COUNTER,
	## If the opponent is switching out this turn, strike it before it leaves, for
	## `amount` times the damage.
	PUNISH_SWITCH,
	## The user's next technique comes before every other move, whatever its priority.
	HURRY,
	## Whoever comes in next on the user's side gets back `amount` of maximum HP.
	WELCOME,
}

@export var kind := Kind.STAGE
@export var on_self := false
## For STAGE.
@export_enum("attack", "defense", "speed") var stat := "attack"
@export var amount := 0.0
## For STATUS: a StatusDefinition ID.
@export var status: StringName
@export var turns := 0
