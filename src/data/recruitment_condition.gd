class_name RecruitmentCondition
extends Resource
## What a wild creature needs before it befriends the player.

enum Kind {
	## Accepts a treat at any time.
	TREAT,
	## Accepts a treat once its HP is at or below `calm_hp` of maximum HP.
	CALM_THEN_TREAT,
	## Must be watched quietly for `seconds`. {name} in the hint is the familiar.
	OBSERVE,
	## Needs help in the world: the world fact `fact` must reach `fact_count`.
	HELP,
}

@export var id: StringName
@export var kind := Kind.TREAT
@export_range(0.0, 1.0) var calm_hp := 1.0
@export var seconds := 0.0
## A WorldState key.
@export var fact: StringName
@export var fact_count := 0
## Tells the player what the creature needs, without naming numbers.
@export_multiline var hint: String
