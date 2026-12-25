extends SceneTree
## Fails on purpose, to show that one red test makes the whole check red.


func _init() -> void:
	push_error("FAIL: red on purpose")
	quit(1)
