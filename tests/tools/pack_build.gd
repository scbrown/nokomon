extends Node
## Runs inside a finished game, added from outside by pack_build.py as an autoload. Tells what the packs
## have changed in the game, whenever that is different. It changes nothing itself.

const CREATURE := "res://src/data/creatures/mossling.tres"
const HOUSE := "res://assets/gen/scenery_house_red_lit.png"

var _told := ""


func _process(_delta: float) -> void:
	var owner := get_viewport().gui_get_focus_owner()
	var screen := get_tree().current_scene
	var now := JSON.stringify({
		"chosen": owner.text if owner is Button else "",
		"attack": load(CREATURE).attack,
		"house": hash(load(HOUSE).get_image().get_data()),
		"sounds": Sound._node._others.keys() if Sound._node != null else [],
		"packs": Packs.all().map(func(pack: PackFile) -> Dictionary: return {"name": pack.name, "on": Packs.is_on(pack), "problem": pack.problem}),
		"screen": screen.name if screen != null else "",
		"message": screen._message.text if screen is StartMenu else screen.notice.text if screen is Main else "",
	})
	if now != _told:
		_told = now
		print("pack: ", now)
