extends RefCounted
## For every test that lets the game run: exactly one step of a sixtieth of a second
## for each frame, however busy the computer is.
##
##     const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
##
##     func _run() -> void:
##         if SteadyClock.start_again(self):
##             return
##
## Without it the engine goes by the clock on the wall. A slow frame is then followed
## by many steps at once, so a key stays down too long, and what counts frames (a
## fade, an animation) and what counts steps (walking) get out of time with each other.
## It is also faster, because nothing waits for that clock.

const STEADY := "steady"


## Only the command line can ask for this clock. So a test that was started without
## it runs once more with it, and this one ends with the same result. False when the
## clock is steady already and the test can go on.
static func start_again(tree: SceneTree) -> bool:
	if STEADY in OS.get_cmdline_user_args():
		return false
	var arguments := PackedStringArray(["--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://")])
	if DisplayServer.get_name() == "headless":
		arguments.append("--headless")
	arguments.append_array(["--script", tree.get_script().resource_path, "--", STEADY])
	arguments.append_array(OS.get_cmdline_user_args())
	var output := []
	var status := OS.execute(OS.get_executable_path(), arguments, output, true)
	print("".join(output))
	tree.quit(status)
	return true
