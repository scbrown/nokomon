class_name AdaptationDefinition
extends Resource
## Something the familiar learns for good. It is known once the world fact
## `fact()` is true.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String


func fact() -> StringName:
	return StringName("adaptation_" + id)
