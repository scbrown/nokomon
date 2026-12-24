extends "res://tests/test_move_balance.gd"
## The same search for the creatures of the farmland, against everybody.

const FARM: Array[StringName] = [&"sparchin", &"lambcap", &"galewit", &"frazel"]
const FARM_EVOLVED: Array[StringName] = [&"levinback", &"ringram"]


func _measured() -> Array[StringName]:
	return FARM + FARM_EVOLVED


func _foes() -> Array[StringName]:
	return SPECIES + FARM
