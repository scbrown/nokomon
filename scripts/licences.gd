extends SceneTree
## Writes what the credits page of the game shows: NOTICES.txt, and the licences of the
## engine with its parts and of the letters. scripts/public_page.py puts them beside the game.
##
##     godot --headless --path . --script res://scripts/licences.gd -- FILE


func _init() -> void:
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string(text())
	file.close()
	quit()


static func text() -> String:
	return CreditsPage.text()
