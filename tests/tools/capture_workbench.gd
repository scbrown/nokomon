extends SceneTree
## Pictures of the workbench, into an existing folder:
## godot --path . --resolution 1280x720 --script res://tests/tools/capture_workbench.gd -- <folder>
##
## The new creature in them is written into a temporary folder.

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")
const Maker := preload("res://workbench/creature_maker.gd")
const SHOWN: Array[StringName] = [&"frazel", &"ampust", &"mossbarrow"]
const SPRITE := "res://assets/gen/sparchin_idle_0.png"

var _bench: Control
var _folder: String


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	_folder = DrawSeldom.words()[0]
	_bench = load("res://workbench/workbench.tscn").instantiate()
	root.add_child(_bench)
	for id in SHOWN:
		if ContentCatalog.creature(id) == null:
			continue
		_bench.open(id)
		for page: String in _bench.PAGES:
			_bench.open_page(page)
			await _save("%s-%s" % [id, page.to_lower()])
	await _with_an_error()
	await _a_new_one()
	quit()


## One picture is gone, and one name is wrong.
func _with_an_error() -> void:
	var broken: CreatureDefinition = ContentCatalog.creature(&"mossling").duplicate()
	broken.set_path_cache("res://src/data/creatures/mossling.tres")
	var poses := broken.battle_poses.duplicate()
	poses.erase(&"hit")
	broken.battle_poses = poses
	broken.learnset = {&"leaf_flick": 1, &"burr_toss": 1, &"stump_bump": 1, &"dew_rest": 1, &"ivy_snair": 6}
	_bench.show_creature(broken)
	_bench.open_page("LOOKS")
	await _save("with-an-error")


## From the empty form to a battle.
func _a_new_one() -> void:
	var temporary := DirAccess.create_temp("nokomon_workbench_pictures")
	var trial := temporary.get_current_dir()
	_bench.open_page("NEW")
	var page: Control = _bench._pages["NEW"]
	page.root = trial
	page.species_name.text = "Thistlekin"
	page.picture.text = "/drawings/thistlekin.png"
	page._choose(&"Plant")
	await _save("new-1-form")
	var made := Maker.make("Thistlekin", &"Plant", SPRITE, trial)
	_bench.show_creature(Maker.open(made.creature_file))
	_bench.open_page("LOOKS")
	await _save("new-2-what-is-missing")
	_bench.open_page("BATTLE")
	await _save("new-3-against-whom")
	(_bench._pages["BATTLE"].content.get_node("Battle") as Button).pressed.emit()
	while _bench.battle.menu.get_child_count() == 0:
		await process_frame
	await _save("new-4-battle")


func _save(picture: String) -> void:
	for frame in 5:
		await process_frame
	await DrawSeldom.save(self, _folder.path_join(picture + ".png"))
