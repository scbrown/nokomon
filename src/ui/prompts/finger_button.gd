class_name FingerButton
extends Button
## A button in a strap that is lower than a finger needs. It looks as it always does, and a
## finger finds it a little above and below as well.


func _has_point(point: Vector2) -> bool:
	return FingerSize.area_of(self).has_point(point)
