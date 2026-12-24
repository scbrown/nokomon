extends "res://tests/fixtures/old_saves/old_save_test.gd"
## Games that older versions have saved in a room, at the edge of the world, or where something
## has been built since. tests/fixtures/old_saves/README.md says where the saves come from.


func _saves() -> Dictionary[String, StringName]:
	return {
		"ef2a50cc/in_the_icehouse": StoryGuide.FIRST_FRIEND,
		"ef2a50cc/in_the_den": StoryGuide.FIRST_FRIEND,
		"ef2a50cc/in_the_glade": StoryGuide.FIRST_FRIEND,
		"ef2a50cc/over_the_pond": StoryGuide.FIRST_FRIEND,
		"ef2a50cc/edge_nook": StoryGuide.FIRST_FRIEND,
		"ef2a50cc/edge_farms": StoryGuide.FIRST_FRIEND,
		"ef2a50cc/built_tree": StoryGuide.FIRST_FRIEND,
		"ef2a50cc/built_wall": StoryGuide.FIRST_FRIEND,
		"ef2a50cc/built_shelf": StoryGuide.FIRST_FRIEND,
	}
