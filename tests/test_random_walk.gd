extends SceneTree
## Lets tests/tools/random_walker.gd play for a while, always the same way, and
## expects no fault. Run that tool with another seed and more inputs to look for
## longer; it prints how each fault came about.

const RANDOM_SEED := 1
const INPUTS := 1500


func _init() -> void:
	var output: Array[String] = []
	var status := OS.execute(OS.get_executable_path(), [
		"--headless", "--path", ProjectSettings.globalize_path("res://"), "--fixed-fps", "60",
		"--script", "res://tests/tools/random_walker.gd", "--", str(RANDOM_SEED), str(INPUTS),
	], output, true)
	print("\n".join(output))
	var is_good := status == 0 and "\n".join(output).contains(" 0 fault(s)")
	if not is_good:
		push_error("FAIL: the random walk ended with %d" % status)
	quit(0 if is_good else 1)
