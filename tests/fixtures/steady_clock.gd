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
##
## The test also gets a user folder of its own, empty and gone afterwards. So tests can run
## side by side, and none finds or changes the files of another one or of the player.

const STEADY := "steady"
## Where the engine looks for the user folder, on Linux and on Windows. A Mac has only HOME.
const USER_FOLDERS: PackedStringArray = ["XDG_DATA_HOME", "APPDATA"]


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
	# It is there as long as this variable. The number keeps two tests apart that begin at the same moment.
	var folder := DirAccess.create_temp("nokomon_user_%d_" % OS.get_process_id())
	for name in USER_FOLDERS + PackedStringArray(["HOME"] if OS.has_feature("macos") else []):
		OS.set_environment(name, folder.get_current_dir())
	var output := []
	var status := OS.execute(OS.get_executable_path(), arguments, output, true)
	print("".join(output))
	tree.quit(status)
	return true
