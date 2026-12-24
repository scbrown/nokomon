extends "res://workbench/pages/page.gd"
## Every cosmetic on it, and the points where they sit.

const Checks := preload("res://workbench/creature_checks.gd")
const OUTFIT: Array[StringName] = [&"bowler_hat", &"knitted_scarf"]


func _fill() -> void:
	if creature.battle_texture == null:
		add_words("There is no picture to dress.")
		return
	if not Checks.POINTS.keys().any(func(point: StringName) -> bool: return AttachmentPoints.point(creature.id, &"idle", 0, point) != null):
		add_words("It has no places for a hat or a scarf." if Checks.can_befriend(creature) else "It joins nobody, so it wears nothing.")
		return
	var line := add_line()
	add_words("Everything that it can wear", &"BrassLabel", line)
	for point in Stand.MARK_COLORS:
		var mark := Control.new()
		mark.custom_minimum_size = Vector2(24, 24)
		mark.draw.connect(func() -> void: Stand.draw_mark(mark, mark.size / 2, Stand.MARK_COLORS[point]))
		line.add_child(mark)
		var called := InventoryScreen.make_label(&"Label")
		called.text = "the point '%s'" % point
		line.add_child(called)
	var stands := [Stand.new(CreatureInstance.new(creature, 1), BattleState.OPPONENT, &"", "the points", Stand.BATTLE_SIZE, true)]
	for accessory: StringName in AttachmentPoints.accessory_ids():
		stands.append(_dressed([accessory], BattleState.OPPONENT, &"", ContentCatalog.item(accessory).display_name))
	add_stands(stands)
	add_words("A hat and a scarf in every pose, on your side", &"BrassLabel")
	stands = []
	for pose: StringName in [&""] + Checks.POSES:
		stands.append(_dressed(OUTFIT, BattleState.PLAYER, pose, "at rest" if pose.is_empty() else String(pose)))
	add_stands(stands)


func _dressed(accessories: Array[StringName], side: int, pose: StringName, words: String) -> Stand:
	var wearer := CreatureInstance.new(creature, 1)
	for accessory in accessories:
		wearer.wear(accessory)
	return Stand.new(wearer, side, pose, words)
