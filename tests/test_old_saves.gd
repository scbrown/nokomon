extends "res://tests/fixtures/old_saves/old_save_test.gd"
## Games that older versions have saved on the way to the water decision.
## tests/fixtures/old_saves/README.md says where they come from.


func _saves() -> Dictionary[String, StringName]:
	return {
		"ef2a50cc/name_given": StoryGuide.FIRST_FRIEND,
		"ef2a50cc/first_friend": StoryGuide.POOL,
		"ef2a50cc/glow_learned": StoryGuide.MORE_FRIENDS,
		"ef2a50cc/in_the_clinic": StoryGuide.POOL,
		"37f21e93/name_given": StoryGuide.FIRST_FRIEND,
		"37f21e93/newt_joined": StoryGuide.LESSON,
		"37f21e93/in_the_clinic": StoryGuide.POOL,
		"37f21e93/in_the_hollow": StoryGuide.REST,
	}
