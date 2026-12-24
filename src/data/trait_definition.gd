class_name TraitDefinition
extends Resource
## A passive ability. `hook` says when it works and how the numbers are used.

enum Hook {
	## Its techniques deal `amount` times the damage.
	DAMAGE_DEALT,
	## It takes `amount` times the damage.
	DAMAGE_TAKEN,
	## It cannot get `status`.
	STATUS_IMMUNITY,
	## On entering the field, `stat` moves by `amount` stages: its own with
	## `on_self`, otherwise the opponent's.
	ENTER,
	## At the end of each turn on the field it restores `amount` of maximum HP.
	TURN_END,
}

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var hook := Hook.DAMAGE_DEALT
@export var amount := 1.0
## For the damage hooks: only techniques of this affinity, or all when empty.
@export var affinity: StringName
## Works only while HP is at or below this part of maximum HP.
@export_range(0.0, 1.0) var hp_at_most := 1.0
## For STATUS_IMMUNITY: a StatusDefinition ID.
@export var status: StringName
## For ENTER.
@export_enum("attack", "defense", "speed") var stat := "attack"
@export var on_self := true
