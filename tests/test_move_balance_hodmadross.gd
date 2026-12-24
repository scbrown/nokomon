extends "res://tests/test_move_balance.gd"
## The same search for Hodmadross, against everybody.


func _measured() -> Array[StringName]:
	return [&"hodmadross"]


func _foes() -> Array[StringName]:
	return SPECIES + ([&"sparchin", &"lambcap", &"galewit", &"frazel", &"drovewyrm"] as Array[StringName])
