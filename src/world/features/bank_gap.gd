extends GapFeature
## Over the railway bank at the farms, between the road to the mill and the orchard. On foot
## the way leads round by the level crossing, at the other end of the line. The wind always
## comes up the bank, so the familiar gets over it from both sides.

const OVER := &"glided_bank"


func _init() -> void:
	fact = OVER
	for side: Array in [
		[Vector2(216, 355), Vector2(208, 358), Vector2(224, 358), Vector2(198, 352)],
		[Vector2(284, 473), Vector2(293, 476), Vector2(276, 470), Vector2(306, 480)],
	]:
		rods.append(FarmsLayout.at(side[0]))
		stands.append(FarmsLayout.at(side[1]))
		edges.append(FarmsLayout.at(side[2]))
		waits.append(FarmsLayout.at(side[3]))
	height = 24.0
	rod_lines = [
		"A rod, red and white, with two iron eyes. There is another on the far side of the bank.",
		"The surveyors had a line between them, to stand on and to hold on to. Somebody would have to take one over.",
	]
	arrival_lines = [
		"One strand for your boots, one for your hands, and the bank is behind you. The way round by the crossing is a long one.",
		"You pull at one end, and the whole line comes after you. {name} catches the last of it.",
	]


func setup() -> void:
	begin()
