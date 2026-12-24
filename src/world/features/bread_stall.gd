extends WorldFeature
## The bread stall east of the clinic, with barley loaves from the farms. What a loaf costs and
## how many there are shows what became of the old path. The coins go into a tin.
##
## Beside the bread there is what other places give: mushrooms from Fernwood, cress from the
## pool, and butter on ice. Habitats says what there is today.

const FEET := Vector2(852, 846)
const BASE := Rect2(-28, -12, 56, 13)
const REACH := 84.0
const PICTURES := {
	PathDecision.UNDECIDED: "bread_stall_before",
	PathDecision.THROUGH: "bread_stall_through",
	PathDecision.AROUND: "bread_stall_around",
	PathDecision.LANE: "bread_stall_lane",
}
const SPEAKER := "The bread stall"
const LINES := {
	PathDecision.UNDECIDED: [
		"Barley loaves from the farms. Two copper dots on the board: twopence each, and the coins go into the tin.",
		"Below them somebody has written: the harvest hangs on the field by the bank.",
	],
	PathDecision.THROUGH: [
		"Four copper dots on the board. One loaf is left, and a line of flour where the others were.",
		"Below the price somebody has written: one for each house, please.",
	],
	PathDecision.AROUND: [
		"Two copper dots on the board, more loaves than houses, and two baskets of apples under the table.",
	],
	PathDecision.LANE: [
		"Three copper dots on the board. The loaves are smaller than they were, and there are fewer.",
		"Below the price somebody has drawn a tiny pair of antlers, and somebody else has rubbed out half of it.",
	],
}
## With the whole harvest in, one loaf is left over for whoever has slept here.
const LOAF := &"moss_biscuit"
const LOAF_READY := &"stall_loaf_ready"
const LOAF_LINES: PackedStringArray = ["One end of a loaf lies apart on a cloth: for the friends of whoever walks the farthest. You put it into the satchel."]
const LOAF_FULL: PackedStringArray = ["One end of a loaf lies apart for you. Your satchel has no room for it."]

## In front of the stall. The mushrooms have a basket every day, and sometimes nothing in it.
const MUSHROOMS_FEET := Vector2(822, 861)
const CRESS_FEET := Vector2(930, 861)
const BUTTER_FEET := Vector2(876, 861)
const MUSHROOM_LINES := {
	true: "A basket of mushrooms from Fernwood stands beside the bread, picked this morning.",
	false: "The mushroom basket is empty. \"Fernwood is all upset today,\" somebody has written. \"Perhaps tomorrow.\"",
}
const CRESS_LINE := "And cress in bunches, dripping wet. It grows at the pool again."
const BUTTER_LINE := "Butter lies on a block from the icehouse, and does not run."

var _stall: Sprite2D
var _mushrooms: Sprite2D
var _cress: Sprite2D
var _butter: Sprite2D


func setup() -> void:
	y_sort_enabled = true
	_stall = WorldArt.stand(self, WorldArt.generated(PICTURES[PathDecision.UNDECIDED]), FEET)
	_mushrooms = WorldArt.stand(self, WorldArt.generated("habitat_goods_empty"), MUSHROOMS_FEET)
	_cress = WorldArt.stand(self, WorldArt.generated("habitat_goods_cress"), CRESS_FEET)
	_butter = WorldArt.stand(self, WorldArt.generated("habitat_goods_butter"), BUTTER_FEET)
	session.world_state.changed.connect(func(key: StringName) -> void:
		if key == PathDecision.FACT or String(key).begins_with("habitat_"):
			_show_state()
	)
	session.clock.turned.connect(_show_state)
	session.rested.connect(func() -> void:
		if PathDecision.made(session.world_state) == PathDecision.AROUND:
			session.world_state.set_fact(LOAF_READY, true)
	)
	_show_state()


func mark_over(player_position: Vector2) -> Vector2:
	return WorldArt.over(_stall) if player_position.distance_to(FEET) <= REACH else NOBODY


func interact(player_position: Vector2) -> bool:
	if player_position.distance_to(FEET) > REACH:
		return false
	var goes := PathDecision.made(session.world_state)
	var lines := PackedStringArray(LINES[goes])
	if goes == PathDecision.AROUND and session.world_state.get_fact(LOAF_READY):
		if session.inventory.add_item(ContentCatalog.item(LOAF)) == 0:
			lines.append_array(LOAF_FULL)
		else:
			session.world_state.set_fact(LOAF_READY, false)
			session.save()
			lines.append_array(LOAF_LINES)
	dialogue.say(SPEAKER, lines + _goods_lines())
	return true


func blocks(position_value: Vector2) -> bool:
	return Rect2(FEET + BASE.position * ExplorationWorld.PIXEL, BASE.size * ExplorationWorld.PIXEL).has_point(position_value)


func _show_state() -> void:
	_stall.texture = WorldArt.generated(PICTURES[PathDecision.made(session.world_state)])
	_mushrooms.texture = WorldArt.generated("habitat_goods_mushrooms" if Habitats.has_mushrooms(session) else "habitat_goods_empty")
	_cress.visible = Habitats.has_cress(session)
	_butter.visible = Habitats.has_butter(session)


func _goods_lines() -> PackedStringArray:
	var lines: PackedStringArray = [MUSHROOM_LINES[Habitats.has_mushrooms(session)]]
	if Habitats.has_cress(session):
		lines.append(CRESS_LINE)
	if Habitats.has_butter(session):
		lines.append(BUTTER_LINE)
	return lines
