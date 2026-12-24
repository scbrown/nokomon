class_name DecisionDefinition
extends Resource
## One thing that the player can decide, as the Field Journal tells it: for whom,
## what came of it and what it cost. A choice with two ends has a file for each.

@export var id: StringName
## Place in the journal, lowest first.
@export var sort_order := 0
## The WorldState key, and what it holds once this was decided.
@export var fact: StringName
@export var value: String
@export var title: String
@export var made_for: String
@export_multiline var outcome: String
## Follows "The price: ".
@export_multiline var price: String
@export var picture: Texture2D


func is_made(world_state: WorldState) -> bool:
	return str(world_state.get_fact(fact, "")) == value
