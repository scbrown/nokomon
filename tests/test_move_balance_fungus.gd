extends "res://tests/test_move_balance.gd"
## The same search for the two that heal by grazing, whose duels are the longest.


func _measured() -> Array[StringName]:
	return [&"lambcap", &"ringram"]
