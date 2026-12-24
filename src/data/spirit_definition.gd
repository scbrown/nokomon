class_name SpiritDefinition
extends Resource
## Somebody who once lived or walked in a place, as the Field Journal tells it once the
## player has seen them. A spirit is no creature to battle or to win over.

@export var id: StringName
## Place in the journal, lowest first.
@export var sort_order := 0
@export var title: String
## Where they are seen, and at which hours.
@export var whereabouts: String
@export_multiline var story: String
## What a later decision has added to it: the fact, and the words for what it holds.
@export var after: StringName
@export var after_words: Dictionary[String, String] = {}
## One picture of their sheet.
@export var picture: AtlasTexture


## The WorldState key that is true once they were seen.
func fact() -> StringName:
	return StringName("spirit_seen_" + id)


func words(world_state: WorldState) -> String:
	var more: String = after_words.get(str(world_state.get_fact(after, "")), "") if not after.is_empty() else ""
	return story if more.is_empty() else "%s %s" % [story, more]
