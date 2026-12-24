extends SceneTree
## Writes a new creature, and says what it still needs:
##
##     godot --headless --path . --script res://workbench/new_creature.gd -- NAME AFFINITY PICTURE
##
## The picture is a .png with a clear background, drawn looking left. No file is written over.

const Checks := preload("res://workbench/creature_checks.gd")
const Maker := preload("res://workbench/creature_maker.gd")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var words := OS.get_cmdline_user_args()
	if words.size() != 3:
		print("Give a name, an affinity and a picture. Affinities: %s." % ", ".join(Maker.affinity_ids()))
		quit(2)
		return
	var made := Maker.make(words[0], StringName(words[1].capitalize()), words[2])
	for path in made.files:
		print("Written: ", path)
	if not made.refusal.is_empty():
		print(made.refusal)
		quit(1)
		return
	var creature := Maker.open(made.creature_file)
	# The catalog was read before there was this file.
	ContentCatalog._folders.erase("creatures")
	print("\nIt can battle now. What it still needs:")
	for problem in Checks.problems(creature):
		print("- ", problem)
	print("\nLook at it and try it: godot --path . res://workbench/workbench.tscn -- %s" % made.id)
	quit()
