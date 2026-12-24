class_name MoveDefinition
extends Resource
## A technique, or an Instinct: a tactical move that never deals damage.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
## An AffinityDefinition ID.
@export var affinity: StringName
@export var is_instinct := false
## 0 deals no damage.
@export var power := 0
## Higher goes first, before speed is compared.
@export var priority := 0
@export var effects: Array[MoveEffect] = []


func has_effect(kind: MoveEffect.Kind) -> bool:
	for effect in effects:
		if effect.kind == kind:
			return true
	return false
