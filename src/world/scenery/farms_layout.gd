class_name FarmsLayout
extends RefCounted
## The farms west of Brassleaf: where the ground, the scenery and the places worth
## finding are. Only data: FarmScenery draws it, and the features farms.gd, farm_folk.gd
## and landmarks.gd bring it to life. Places are in source pixels from the upper left
## corner of the farms; at() turns them into places of the world.

## West of the town, so that the compass and every distance are right, and clear of the
## night around the clinic's rooms and the den. The road lies as high as the path in Brassleaf.
const CORNER := Vector2(-5280, -480)
const SIZE := Vector2(3840, 2400)
const AREA := Rect2(CORNER, SIZE)

## The road out to Brassleaf leaves the farms here, and whoever comes stands there.
const ROAD_END := Rect2(1268, 262, 12, 186)
const BY_ROAD_END := Vector2(1256, 300)
## The farmyard and the road to the town. Nothing wild comes here.
const YARD := Rect2(748, 100, 532, 246)
## The furrows between which Galewit nests.
const PLOUGH := Rect2(576, 32, 128, 176)
const NEST := Vector2(642, 128)
## Where the old path comes to the line. It cannot go on until somebody lets it.
const OLD_PATH := Rect2(436, 0, 100, 800)

## Where the railway took the earth for its bank, and the corner of turf that it left
## standing, which nobody can climb.
const SAND_PIT := Rect2(1132, 0, 148, 130)
const SHELF := Rect2(1207, 4, 69, 56)
## The slope where the young Galewits learn from the wind, and the grass below it.
const BIRD_SLOPE := Rect2(312, 400, 92, 96)

## Two facts that say what became of the old path. Both are false until PathDecision sets
## them; farms.gd then draws the farms anew. A lane has the underpass and a sown field.
const FIELD_LEFT := &"farms_field_left"
const UNDERPASS_BUILT := &"farms_underpass_built"

## The spawn that comes over to whoever is on the pasture, and takes food from the hand.
const FRIEND := &"lambcap"

## Set by the first steps on the farms.
const FOUND := &"farms_found"
## One for each place worth finding, see landmarks.gd.
const LANDMARKS: Array[StringName] = [&"landmark_mill", &"landmark_old_path", &"landmark_split_oak", &"landmark_ring"]

const GROUND: Array[String] = [
	"MMMMMMMMMMMMMMMPMMMMMMMMMMMMMMMMMMMMMMMMM",
	"MMMMMMBBBBBBBMMPMMSSSSSMMMMMMMMMMMMMMMMMM",
	"MMMMMMBBBBBBBMMPMMSSSSSMMMMMMMMMMMMMMMMMM",
	"MMMMMMBBBBBBBMPPMMSSSSSMMMMMMMMMMMMMMMMMM",
	"MMMMMMBBBBBBBMPPMMSSSSSMEEEEEEEEEEMMMMMMM",
	"MMMMMMBBBBBBBMPPMMSSSSSMEEEEEEEEEEMMMMMMM",
	"MMMMMMBBBBBBBMPPMMSSSSSMEEEEEEEEEEMMMMMMM",
	"MMMMMMMMMMMMMMMPMMMMMMMMEEEEPPEEEEMMMMMMM",
	"MMMMMMMMMMMMMMMPMMMMMMMMMEEEPPEEEMMMMMMMM",
	"MMMPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPP",
	"MMMMMMMMMMMMMMMPMMMMMMPPPPPPPPPPPPPPPPPPP",
	"MMMMMMMMMMMMMMMPMMMMMMMMMMMMMMMMMPPMMMMMM",
	"MMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMPPMMMMMM",
	"MMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMPPMMMMMM",
	"MMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMPPMMMMMM",
	"MMMMMMMMMPPPPPPPPPPPPPPPPPPPPPPPPPPMMMMMM",
	"MMMMMMMMMMMMMMMPMMMMMMMMMMMMMMMMMMMMMMMMM",
	"MMMMMMMMMMbbbbmpmbbbbMMMMMMMMMMMMMMMMMMMM",
	"MMMMMMMMMMbbbbmpmbbbbMMMMMMMMMMMMMMMMMMMM",
	"MMMMMMMMMMbbbbmpmbbbbMMMMMMMMMMMMMMMMMMMM",
	"MMMMMMMMMMbbbbmpmbbbbMMMMMMMMMMMMMMMMMMMM",
	"MMMMMMMMMMbbbbmppbbbbMMMTTTTTTMMMMMMMMMMM",
	"MMMMMMMMMMbbbbmppbbbbMMMTTTTTTMMMMMMMMMMM",
	"MMMMMMMMMMMMMMMPMMMMMMMMTTTTTTMMMMMMMMMMM",
	"MMMMMMMMMMMMMMMPPMMMMMMMMMMMMMMMMMMMMMMMM",
	"MMMMMMMMMMMMMMMPPMMMMMMMMMMMMMMMMMMMMMMMM",
]
const DITCHES: Array[Vector2i] = [
	Vector2i(22, 17), Vector2i(22, 18), Vector2i(22, 19), Vector2i(22, 20), Vector2i(22, 21),
	Vector2i(22, 22), Vector2i(22, 23), Vector2i(22, 24), Vector2i(22, 25),
]
const ALWAYS: Array[Array] = [
	# The line: embankment, its end, and the rails on level ground, with a crossing.
	["embankment", 0, 448], ["embankment", 32, 448], ["embankment", 64, 448], ["embankment_stony", 96, 448],
	["embankment", 128, 448], ["embankment", 160, 448], ["embankment", 192, 448], ["embankment_worn", 224, 448],
	["embankment", 256, 448], ["embankment", 288, 448], ["embankment", 320, 448], ["embankment", 352, 448],
	["embankment_stony", 384, 448], ["embankment", 416, 448], ["embankment", 544, 448], ["embankment_worn", 576, 448],
	["embankment", 608, 448], ["embankment_stony", 640, 448], ["embankment", 672, 448], ["embankment", 704, 448],
	["embankment", 736, 448], ["embankment", 768, 448], ["embankment_stony", 800, 448], ["embankment", 832, 448],
	["embankment", 864, 448], ["embankment_end", 944, 448], ["rail", 1016, 431], ["rail", 1032, 431],
	["rail", 1048, 431], ["rail", 1064, 431], ["rail", 1080, 431], ["rail", 1096, 431], ["rail", 1112, 431],
	["rail", 1128, 431], ["rail", 1144, 431], ["rail", 1160, 431], ["rail", 1176, 431], ["rail", 1192, 431],
	["rail", 1208, 431], ["rail", 1224, 431], ["rail", 1240, 431], ["rail", 1256, 431], ["rail", 1272, 431],
	["planks", 1056, 401], ["planks", 1088, 401], ["planks", 1056, 440], ["planks", 1088, 440],
	# The farmstead.
	["house", 830, 206], ["barn", 990, 222], ["cart", 905, 262], ["crate", 1062, 216], ["barrel", 752, 206],
	["barrel", 742, 212], ["haystack", 1096, 246], ["bench", 790, 226], ["basket", 880, 214],
	["signpost", 1226, 262], ["fence", 1150, 238], ["fence", 1182, 238],
	["hedge", 760, 40], ["hedge", 792, 40], ["hedge", 824, 40], ["hedge", 856, 40], ["hedge", 888, 40], ["hedge", 920, 40],
	["hedge", 952, 40], ["hedge", 984, 40], ["hedge", 1016, 40], ["hedge", 1048, 40], ["hedge_bush", 1072, 41],
	["sand_pit", 1202, 140], ["tree_apple", 1060, 98], ["tree_plum", 1204, 204], ["birch", 1250, 182], ["shrub_berry", 1112, 142],
	# The windmill at the west end of the road.
	["windmill", 110, 268], ["hedge", 16, 262], ["hedge_bush", 42, 263], ["barrel", 158, 262],
	# The ploughed field, open to the yard.
	["hedge_down", 556, 56], ["hedge_down", 556, 88], ["hedge_down", 556, 120], ["hedge_down", 556, 152],
	["hedge_down", 556, 184], ["hedge_down", 556, 216], ["hedge_bush", 556, 26], ["hedge_bush", 556, 226],
	["hedge", 588, 26], ["hedge", 620, 26], ["hedge", 652, 26], ["hedge", 684, 26], ["hedge_bush", 708, 26],
	["scarecrow", 590, 84],
	# The orchard behind its wall.
	["wall", 32, 512], ["wall", 64, 512], ["wall", 96, 512], ["wall_fallen", 128, 512],
	["wall", 160, 512], ["wall", 192, 512], ["wall", 224, 512], ["wall", 256, 512], ["wall_down", 280, 518],
	["wall_down", 280, 550], ["wall_down", 280, 582], ["wall_down", 280, 614], ["wall_end", 280, 638],
	["wall_down", 280, 716], ["wall_down", 280, 748], ["wall_down", 280, 780], ["wall", 16, 792], ["wall", 48, 792],
	["wall", 80, 792], ["wall", 112, 792], ["wall", 144, 792], ["wall", 176, 792], ["wall", 208, 792],
	["wall", 240, 792], ["wall", 272, 792],
	["tree_apple", 44, 594], ["tree_apple", 114, 594], ["tree_plum", 184, 594], ["tree_apple", 56, 666],
	["tree_plum", 126, 666], ["tree_apple", 196, 666], ["ladder", 70, 602], ["basket", 150, 610],
	# Along the old path: its stones, and the prints of everybody who used it.
	["waystone_spiral", 520, 60], ["waystone_tracks", 446, 226], ["waystone_antlers", 534, 356],
	["waystone_spiral", 444, 748], ["waystone_tracks", 560, 778], ["prints", 480, 100],
	["prints_b", 488, 170], ["prints", 478, 250], ["prints_b", 484, 330], ["prints", 482, 768],
	["hedge", 336, 518], ["hedge", 368, 518], ["hedge", 400, 518], ["hedge", 432, 518], ["hedge_bush", 454, 520],
	["hedge_bush", 318, 520], ["hedge", 544, 518], ["hedge", 576, 518], ["hedge", 608, 518], ["hedge", 640, 518],
	["hedge_bush", 524, 520], ["hedge_bush", 658, 520],
	# The hedge below the line, the split oak and the last of the harvest.
	["hedge_bush", 768, 540], ["hedge", 794, 538], ["hedge", 826, 538], ["hedge_bush", 852, 540],
	["hedge_bush", 930, 540], ["hedge", 956, 538], ["hedge_bush", 984, 540],
	["hedge_down", 984, 570], ["hedge_down", 984, 602], ["hedge_bush", 984, 622],
	["split_oak", 822, 640],
	["sheaves", 806, 700], ["sheaves", 842, 744], ["sheaves", 896, 702], ["haystack", 906, 760], ["cart", 800, 784],
	["birch", 1014, 786],
	# The slag heap at the head of the ditch, see the feature slag.gd.
	["slag_ground", 720, 668], ["ditch_boards", 721, 608], ["slag_heap", 719, 558], ["slag_board", 682, 534],
	# The pasture, closed to the south and east.
	["mushroom_ring", 1136, 692], ["birch", 1240, 610], ["tree_apple", 1244, 790], ["shrub_berry", 1090, 792],
	["hedge", 1136, 796], ["hedge", 1168, 796], ["hedge_bush", 1196, 797],
	["stones", 1050, 640], ["birch", 664, 796], ["birch", 392, 60],
]
const WHEN_SOWN: Array[Array] = [
	["gate", 488, 520],
]
const WHEN_LEFT: Array[Array] = [
	["prints", 480, 560], ["prints_b", 486, 620], ["prints", 480, 680], ["prints_b", 488, 725],
	["waystone_antlers", 520, 640], ["waystone_fallen", 428, 606],
]
const WHEN_CLOSED: Array[Array] = [
	["embankment", 448, 448], ["embankment_worn", 480, 448], ["embankment", 512, 448],
	["trampled", 482, 482], ["trampled", 476, 364],
]
const WHEN_OPEN: Array[Array] = [
	["underpass_floor", 480, 448], ["embankment_underpass", 480, 448], ["prints", 480, 482],
]

## The last row of the orchard, whose apples are left for the ones with antlers.
const LAST_ROW: Array[Array] = [["tree_plum", 44, 738], ["tree_apple", 114, 738], ["tree_apple", 184, 738], ["basket", 254, 702]]
## The herd is led west: cloth on stakes along the road, and nobody comes to the bank or
## through the gate any more. The apples are picked.
const LED_AROUND: Array[Array] = [
	["cloth_stake", 452, 262], ["cloth_stake", 512, 262], ["cloth_stake", 404, 262], ["cloth_stake", 356, 262], ["cloth_stake", 308, 262],
	["cloth_stake", 260, 262], ["cloth_stake", 212, 262], ["fence", 464, 330], ["fence", 496, 330],
	["hedge", 476, 518], ["hedge", 500, 518],
	["tree_plum", 44, 738], ["tree_apple", 114, 738], ["tree_apple", 184, 738], ["ladder", 122, 746], ["basket", 90, 760], ["basket", 146, 762], ["basket", 254, 702],
]
## The trees of the last row are the props of the arch now, and stakes keep the herd to its lane.
const LANE_CUT: Array[Array] = [
	["lane_stakes", 440, 560], ["lane_stakes", 440, 592], ["lane_stakes", 440, 624], ["lane_stakes", 440, 656], ["lane_stakes", 440, 688], ["lane_stakes", 440, 718],
	["lane_stakes", 536, 560], ["lane_stakes", 536, 592], ["lane_stakes", 536, 624], ["lane_stakes", 536, 656], ["lane_stakes", 536, 688], ["lane_stakes", 536, 718],
	["prints", 480, 560], ["prints_b", 486, 620], ["prints", 480, 680], ["prints_b", 488, 725],
	["tree_stump", 44, 738], ["tree_stump", 114, 738], ["tree_stump", 184, 738],
]


## The farms after this answer of PathDecision.
static func place(goes := PathDecision.UNDECIDED) -> FarmPlace:
	var result := FarmPlace.new()
	result.ground = GROUND
	result.ditches = DITCHES
	result.always = ALWAYS
	result.when_sown = WHEN_SOWN + LAST_ROW
	result.when_left = WHEN_LEFT + LAST_ROW
	result.when_closed = WHEN_CLOSED
	result.when_open = WHEN_OPEN
	match goes:
		PathDecision.AROUND:
			result.when_sown = LED_AROUND
			result.when_closed = WHEN_CLOSED.filter(func(thing: Array) -> bool: return thing[0] != "trampled")
		PathDecision.LANE:
			result.when_sown = LANE_CUT
			# Barley stands on both sides, and the path between is open.
			var ground: Array[String] = []
			for row in GROUND:
				ground.append(row.replace("m", "M").replace("p", "P"))
			result.ground = ground
	return result


## The place in the world for one of the farms.
static func at(inside: Vector2) -> Vector2:
	return CORNER + inside * ExplorationWorld.PIXEL


static func area(inside: Rect2) -> Rect2:
	return Rect2(at(inside.position), inside.size * ExplorationWorld.PIXEL)


static func is_in(position_value: Vector2, inside: Rect2) -> bool:
	return area(inside).has_point(position_value)
