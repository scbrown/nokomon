extends "res://tests/fixtures/old_saves/old_save_test.gd"
## Games that older versions have saved after the water decision and at the farms.
## tests/fixtures/old_saves/README.md says where they come from.


func _saves() -> Dictionary[String, StringName]:
	return {
		"37f21e93/water_decided": StoryGuide.BURROW,
		"ef2a50cc/at_the_farms": StoryGuide.FIRST_FRIEND,
		"ef2a50cc/before_the_old_path": StoryGuide.CROSSING,
		"ef2a50cc/path_through": StoryGuide.BURROW,
		"ef2a50cc/farms_done": StoryGuide.CROSSING,
	}
