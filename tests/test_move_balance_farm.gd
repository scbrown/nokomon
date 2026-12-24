extends "res://tests/test_move_balance.gd"
## The same search for the creatures of the farmland, but for the fungi.


func _measured() -> Array[StringName]:
	return [&"sparchin", &"galewit", &"frazel", &"levinback"]
