extends "res://workbench/pages/page.gd"
## At rest and in every pose, on both sides: as large as in a battle at 1280 x 720, and as
## small as in the smallest window.

const Checks := preload("res://workbench/creature_checks.gd")
const SIDES: Dictionary[int, String] = {
	BattleState.OPPONENT: "Against you, as large as in a battle",
	BattleState.PLAYER: "On your side",
}


func _fill() -> void:
	if creature.battle_texture == null:
		add_words("There is no picture to show.")
		return
	for side in SIDES:
		add_words(SIDES[side], &"BrassLabel")
		add_stands(_stands(side, Stand.BATTLE_SIZE))
	add_words("In the smallest window", &"BrassLabel")
	add_stands(_stands(BattleState.OPPONENT, Stand.SMALL) + _stands(BattleState.PLAYER, Stand.SMALL))


func _stands(side: int, zoom: int) -> Array:
	var stands := []
	for pose: StringName in [&""] + Checks.POSES:
		var words := "at rest" if pose.is_empty() else String(pose)
		# Without a picture of its own the resting one is squashed or leans.
		if not pose.is_empty() and creature.battle_poses.get(pose) == null:
			words += " (moved)"
		stands.append(Stand.new(CreatureInstance.new(creature, 1), side, pose, words if zoom == Stand.BATTLE_SIZE else "", zoom))
	return stands
