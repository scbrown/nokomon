extends "res://tests/test_move_balance.gd"
## The same search for Drovewyrm, against everybody.


func _measured() -> Array[StringName]:
	return [&"drovewyrm"]


func _foes() -> Array[StringName]:
	return SPECIES + ([&"sparchin", &"lambcap", &"galewit", &"frazel"] as Array[StringName])
