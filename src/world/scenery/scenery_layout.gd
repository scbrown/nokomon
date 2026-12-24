class_name SceneryLayout
extends RefCounted
## Where the ground and the scenery of Brassleaf and Fernwood are. Only data:
## WorldScenery draws it. All places are in world units, on whole multiples of
## ExplorationWorld.PIXEL.

## The ground, one letter for every place where four tiles meet, 96 units apart:
## E earth, F forest floor, P path. The first letter is the corner of the world.
const GROUND: Array[String] = [
	"EEEEEEEEEFFFFFFFFFFFF",
	"EEEEEEEEEFFFFFFFFFFFF",
	"EEEEEEEEEEFFFFFFFFFFF",
	"EEEEEEEEEEFFFFFFFEEFF",
	"PPPPPPPEEFFFFFFFFFFFF",
	"PPPPPPPPPPPPPPFFFFFPP",
	"EEEEEPEEFFFFPFFFFFFPP",
	"EEEEEPEEFFFFPFFFFFFPP",
	"EEEEEPEEFFFFPFPFFFFPF",
	"EPPPPPPPPPPPPPPPPPPPF",
	"EEEEEEEEEFFFFPPFFPPFF",
	"FEEEEEEEEFFFFFFFFFFFF",
	"FFEEEEEEFFFFFFFFFFFFF",
]

## The upper left corner of the authored floor picture. Srmimilghel lives on it.
const FLOOR := Vector2(1215, 291)

## Where a path or the way out of the den runs into the picture, only grass grows on its border.
const FLOOR_OPENINGS: Array[Rect2] = [Rect2(1197, 426, 36, 108), Rect2(1311, 768, 84, 36), Rect2(1269, 285, 132, 24)]

## Free of small plants: what world features draw there needs the room.
const POOL := Rect2(1512, 549, 300, 306)
const KEEP_CLEAR: Array[Rect2] = [
	POOL,
	Rect2(666, 81, 204, 375),  # mill and garden
	Rect2(150, 411, 222, 141),  # locomotive
	Rect2(1500, 420, 312, 129),  # ferns to watch from
	Rect2(1815, 657, 105, 84),  # tracks at the pool
	Rect2(1176, 876, 138, 212),  # moss that keeps every step, and a lost collar
	Rect2(1458, 900, 144, 90),  # a way through the south thicket
	Rect2(846, 636, 216, 135),  # the burrow
	Rect2(1242, 249, 186, 54),  # the old stump
	Rect2(945, 54, 297, 270),  # the boulder and the glade behind it
	Rect2(1044, 570, 246, 120),  # the log across the path
	Rect2(762, 780, 186, 72),  # the bread stall
	Rect2(540, 846, 300, 204),  # the icehouse
	Rect2(636, 1020, 126, 68),  # the track to the ice pond
	Rect2(1680, 0, 132, 114),  # the way to the old graves
	Rect2(945, 786, 96, 102), Rect2(1425, 825, 270, 93), Rect2(1662, 804, 186, 108),  # on the old path
	# Where something lies buried.
	Rect2(852, 603, 96, 45), Rect2(1776, 354, 96, 45), Rect2(1545, 174, 96, 45), Rect2(1080, 315, 96, 45), Rect2(2202, 744, 96, 45),
]

## Trees stand so close here that nobody gets through, or would be seen there.
const THICKETS: Array[Rect2] = [
	# All around the glade behind the boulder, see boulder.gd.
	Rect2(888, 0, 87, 273), Rect2(975, 0, 210, 54), Rect2(1185, 0, 225, 273), Rect2(975, 240, 15, 33), Rect2(1089, 210, 96, 36),
	Rect2(1020, 960, 141, 128), Rect2(1335, 960, 585, 128),
]

## Picture, and where its lower middle stands.
const TOWN: Array[Array] = [
	["rail", 24, 582], ["rail", 72, 582], ["rail", 120, 582], ["rail", 168, 582],
	["rail", 216, 582], ["rail", 264, 582], ["rail", 312, 582], ["rail", 360, 582],
	["house_ochre_lit", 225, 351], ["house_red_lit", 303, 852], ["clinic", 633, 786],
	["planks", 633, 837],
	["bench", 390, 387], ["barrel", 93, 369], ["barrel", 57, 381], ["crate", 60, 336],
	["flowers_gold", 372, 366], ["grass", 153, 372],
	["crate", 903, 573],
	["signpost", 1029, 444], ["fence", 948, 447],
	["bench", 303, 930], ["bench", 537, 939],
	["fence", 96, 1002], ["fence", 192, 1002], ["fence", 288, 1002], ["fence", 384, 1002], ["fence", 480, 1002],
	["barrel", 132, 840],
	["tree_birch", 66, 804], ["tree_birch", 39, 126], ["shrub_fern", 402, 105], ["shrub_berry", 861, 1074], ["shrub_fern", 444, 1062],
	["shrub_berry", 27, 1068], ["shrub_fern", 141, 1080],
]
const FOREST: Array[Array] = [
	# North of the path, up to the Hollow.
	["tree_fir", 924, 114], ["tree_oak", 939, 189], ["tree_fir", 1275, 210],
	["tree_oak", 1281, 150], ["tree_birch", 1395, 159], ["tree_birch", 906, 243],
	["tree_oak", 1212, 207], ["tree_fir", 1290, 72], ["tree_birch", 1011, 60], ["tree_fir", 1101, 51], ["tree_fir", 1416, 84],
	["tree_oak", 1512, 78], ["tree_birch", 1608, 54], ["tree_fir", 1647, 90], ["tree_oak", 1836, 72], ["tree_fir", 1878, 96],
	["shrub_berry", 903, 378], ["shrub_fern", 1200, 291],
	# Beside the clinic.
	["shrub_berry", 1059, 864], ["shrub_fern", 951, 606], ["shrub_berry", 888, 984], ["shrub_fern", 1002, 981],
	["tree_birch", 867, 1173], ["tree_fir", 969, 1191], ["tree_oak", 1068, 1170],
	# South of the path.
	["tree_fir", 1149, 1200], ["tree_birch", 1395, 1083],
	["tree_oak", 1440, 1173], ["tree_fir", 1623, 1188], ["tree_birch", 1698, 1185],
	["shrub_fern", 1692, 1047], ["tree_oak", 1758, 1164], ["tree_fir", 1872, 1116], ["shrub_berry", 1839, 990],
	# Between the way south and the Hollow.
	["shrub_fern", 1887, 819], ["shrub_berry", 1896, 384], ["shrub_fern", 1488, 147], ["shrub_berry", 1851, 168],
	# Around the authored floor.
	["shrub_fern", 1233, 312], ["shrub_fern", 1455, 306], ["shrub_berry", 1554, 324],
	["shrub_berry", 1251, 585], ["shrub_fern", 1230, 789], ["shrub_berry", 1296, 804], ["shrub_fern", 1470, 801],
	["shrub_berry", 1575, 414],
]


static func things() -> Array[Array]:
	return TOWN + FOREST
