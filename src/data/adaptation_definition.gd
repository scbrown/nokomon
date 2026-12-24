class_name AdaptationDefinition
extends Resource
## Something the familiar learns for good. It is known once the world fact
## `fact()` is true.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String


func fact() -> StringName:
	return StringName("adaptation_" + id)


## A small sign in the color of the mark that it leaves on the familiar.
func sign_picture() -> Texture2D:
	return load("res://assets/gen/skill_%s.png" % id)
