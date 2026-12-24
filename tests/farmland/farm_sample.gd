class_name FarmSample
extends Node2D
## A sample of the farms west of Brassleaf, 40 x 25 tiles, to look at and walk in:
##
##     godot --path . tests/farmland/farm_sample.tscn
##
## Interact shows the next of the four states: field sown or left, embankment closed
## or with an underpass. It is no part of the game's story; the map of the farms
## comes later and may look different.

const TILES := Vector2i(40, 25)
const PIXEL := ExplorationWorld.PIXEL
const PLAYER_START := Vector2(1470, 1000)
## Who they are, and where their feet stand, in world units.
const CREATURES := {
	"Mossling": Vector2(1320, 990),
	"Cindervole": Vector2(2250, 1500),
	"Brackenewt": Vector2(1230, 1434),
}
const GROUND: Array[String] = [
	"MMMMMMMMMMMMMMMPMMMMMMMMMMMMMMMMMMMMEEEEE",
	"MMMMMMBBBBBBBMMPMMSSSSMMMMMMMMMMMMMMEEEEE",
	"MMMMMMBBBBBBBMMPMMSSSSMMMMMMMMMMMMMEEEEEE",
	"MMMMMMBBBBBBBMPPMMSSSSMMMMMMMMMMMMMEEEEEE",
	"MMMMMMBBBBBBBMPPMMSSSSMMEEEEEEEEEEMEEEEEE",
	"MMMMMMBBBBBBBMPPMMSSSSMMEEEEEEEEEEMEEEEEE",
	"MMMMMMBBBBBBBMPPMMSSSSMMEEEEEEEEEEMEEEEEE",
	"MMMMMMMMMMMMMMMPMMMMMMMMEEEEPPEEEEMMEEEEE",
	"MMMMMMMMMMMMMMMPMMMMMMMMMEEEPPEEEMMMEEEEE",
	"MMMMMPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPPP",
	"MMMMMMMMMMMMMMMPMMMMMMPPPPPPPPPPPPPPPPPPP",
	"MMMMMMMMMMMMMMMPMMMMMMMMMMMMMMMMMMMMMEEEE",
	"MMMMMMMMMMMMMMMPMMMMMMMMMMMMMMMMMMMMMEEEE",
	"MMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMMEEEE",
	"MMMMMMMMMMMMMMMPMMMMMMMMMMMMMMMMMMMMMEEEE",
	"MMMMMMMMMMMMMMMPMMMMMMMMMMMMMMMMMMMMMEEEE",
	"MMMMMMMMMMMMMMMPMMMMMMMMTTTTTTTMMMMMMMEEE",
	"MMMMMMMMMMbbbbmpmbbbbMMMTTTTTTTMMMMFFFFFF",
	"MMMMMMMMMMbbbbmpmbbbbMMMTTTTTTTMMMFFFFFFF",
	"MMMMMMMMMMbbbbmpmbbbbMMMTTTTTTTMMFFFFFFFF",
	"MMMMMMMMMMbbbbmpmbbbbMMMTTTTTTTMMFFFFFFFF",
	"MMMMMMMMMMbbbbmppbbbbMMMMMMMMMMMMFFFFFFFF",
	"MMMMMMMMMMbbbbmppbbbbMMMSSSSSSMMMFFFFFFFF",
	"MMMMMMMMMMMMMMMPMMMMMMMMSSSSSSMFFFFFFFFFF",
	"MMMMMMMMMMMMMMMPPMMMMMMMSSSSSSMFFFFFFFFFF",
	"MMMMMMMMMMMMMMMPPMMMMMMMMMMMMMMFFFFFFFFFF",
]
const DITCHES: Array[Vector2i] = [
	Vector2i(17, 14), Vector2i(18, 14), Vector2i(19, 14), Vector2i(20, 14), Vector2i(21, 14), Vector2i(22, 14),
	Vector2i(22, 15), Vector2i(22, 16), Vector2i(22, 17), Vector2i(22, 18), Vector2i(22, 19), Vector2i(22, 20),
	Vector2i(22, 21), Vector2i(22, 22), Vector2i(22, 23), Vector2i(22, 24), Vector2i(22, 25),
]
const ALWAYS: Array[Array] = [
	# The line: embankment, its end, and the rails down to the town.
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
	# The farmstead.
	["house", 830, 206], ["barn", 990, 222], ["cart", 905, 262], ["crate", 1062, 216], ["barrel", 752, 206],
	["barrel", 742, 212], ["haystack", 1100, 190], ["bench", 800, 226], ["basket", 880, 214],
	# A windmill on the way west.
	["windmill", 110, 268], ["hedge", 16, 262], ["hedge_bush", 42, 263],
	# Brassleaf begins in the east.
	["house_ochre_lit", 1222, 150], ["house_red_lit", 1236, 268], ["barrel", 1168, 152], ["crate", 1172, 270],
	["lamp_post", 1160, 300], ["signpost", 1130, 280], ["shrub_fern", 1262, 370],
	# Hedges, and walls around the orchard.
	["hedge_down", 560, 56], ["hedge_down", 560, 88], ["hedge_down", 560, 120], ["hedge_down", 560, 152],
	["hedge_down", 560, 184], ["hedge_down", 560, 216], ["hedge_bush", 560, 26], ["hedge_bush", 560, 226],
	["hedge", 592, 26], ["hedge", 624, 26], ["hedge", 656, 26], ["hedge", 688, 26], ["hedge_bush", 712, 26],
	["hedge_down", 712, 56], ["hedge_down", 712, 88], ["hedge_down", 712, 120], ["hedge_down", 712, 152],
	["hedge_down", 712, 184], ["hedge_down", 712, 216], ["hedge_bush", 712, 226], ["hedge", 336, 518],
	["hedge", 368, 518], ["hedge", 400, 518], ["hedge", 432, 518], ["hedge_bush", 454, 520], ["hedge_bush", 318, 520],
	["hedge", 544, 518], ["hedge", 576, 518], ["hedge", 608, 518], ["hedge", 640, 518], ["hedge_bush", 524, 520],
	["hedge_bush", 658, 520], ["wall", 32, 512], ["wall", 64, 512], ["wall", 96, 512], ["wall_fallen", 128, 512],
	["wall", 160, 512], ["wall", 192, 512], ["wall", 224, 512], ["wall", 256, 512], ["wall_down", 280, 518],
	["wall_down", 280, 550], ["wall_down", 280, 582], ["wall_down", 280, 614], ["wall_end", 280, 638],
	["wall_down", 280, 716], ["wall_down", 280, 748], ["wall_down", 280, 780], ["wall", 16, 792], ["wall", 48, 792],
	["wall", 80, 792], ["wall", 112, 792], ["wall", 144, 792], ["wall", 176, 792], ["wall", 208, 792],
	["wall", 240, 792], ["wall", 272, 792],
	# The orchard.
	["tree_apple", 44, 594], ["tree_apple", 114, 594], ["tree_plum", 184, 594], ["tree_apple", 56, 666],
	["tree_plum", 126, 666], ["tree_apple", 196, 666], ["tree_plum", 44, 738], ["tree_apple", 114, 738],
	["tree_apple", 184, 738], ["ladder", 70, 602], ["basket", 150, 610], ["basket", 222, 690],
	# Harvest on the stubble, and the ploughed fields.
	["sheaves", 800, 540], ["sheaves", 836, 552], ["sheaves", 790, 590], ["sheaves", 842, 602], ["haystack", 926, 560],
	["cart", 910, 630], ["scarecrow", 870, 734], ["scarecrow", 620, 130],
	# The first trees of Fernwood.
	["tree_fir", 1250, 610], ["tree_oak", 1190, 648], ["tree_birch", 1120, 600], ["tree_fir", 1080, 700],
	["tree_oak", 1240, 740], ["tree_birch", 1160, 740], ["tree_oak", 1050, 790], ["tree_fir", 1200, 796],
	["shrub_fern", 1070, 620], ["shrub_berry", 1130, 660], ["shrub_berry", 1010, 744], ["birch", 690, 790],
	["birch", 420, 60],
	# Along the old path.
	["ditch_boards", 624, 480], ["waystone_spiral", 516, 60], ["waystone_tracks", 446, 226],
	["waystone_antlers", 524, 482], ["waystone_spiral", 444, 738], ["waystone_tracks", 560, 778], ["prints", 480, 100],
	["prints_b", 488, 170], ["prints", 478, 250], ["prints", 482, 768],
]
const WHEN_SOWN: Array[Array] = [
	["gate", 488, 520],
]
const WHEN_LEFT: Array[Array] = [
	["prints", 480, 560], ["prints_b", 486, 620], ["prints", 480, 680], ["prints_b", 488, 725],
	["waystone_antlers", 520, 640], ["waystone_fallen", 428, 606],
]
const WHEN_CLOSED: Array[Array] = [
	["embankment", 448, 448], ["embankment_worn", 480, 448], ["embankment", 512, 448], ["trampled", 482, 482],
	["trampled", 480, 362],
]
const WHEN_OPEN: Array[Array] = [
	["underpass_floor", 480, 448], ["embankment_underpass", 480, 448], ["prints", 480, 482], ["prints", 480, 350],
]

var sown := true
var underpass := false
var player: PlayerController
var camera: WorldCamera
var creatures: Array[VisibleCreature] = []
var scenery: FarmScenery


static func place() -> FarmPlace:
	var result := FarmPlace.new()
	result.ground = GROUND
	result.ditches = DITCHES
	result.always = ALWAYS
	result.when_sown = WHEN_SOWN
	result.when_left = WHEN_LEFT
	result.when_closed = WHEN_CLOSED
	result.when_open = WHEN_OPEN
	return result


func _ready() -> void:
	y_sort_enabled = true
	show_state(sown, underpass)
	player = PlayerController.new()
	player.name = "Player"
	player.position = PLAYER_START
	player.indoor_limits = limit_step
	add_child(player)
	camera = WorldCamera.new()
	camera.limit_right = TILES.x * FarmGround.TILE
	camera.limit_bottom = TILES.y * FarmGround.TILE
	player.add_child(camera)
	for creature_name: String in CREATURES:
		var creature := VisibleCreature.new()
		creature.creature_name = creature_name
		creature.creature_texture = ContentCatalog.creature(StringName(creature_name.to_lower())).battle_idle.get_frame_texture(&"idle", 0)
		creature.position = CREATURES[creature_name] - Vector2(0, VisibleCreature.GROUND)
		creatures.append(creature)
		add_child(creature)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact"):
		show_state(sown != underpass, not underpass)


func show_state(is_sown: bool, has_underpass: bool) -> void:
	sown = is_sown
	underpass = has_underpass
	if scenery != null:
		scenery.free()
	scenery = FarmScenery.new(place(), sown, underpass)
	add_child(scenery)


## As in ExplorationWorld: the player slides along what is solid.
func limit_step(from: Vector2, to: Vector2) -> Vector2:
	var margin := Vector2.ONE * ExplorationWorld.EDGE_MARGIN
	to = to.clamp(margin, Vector2(TILES * FarmGround.TILE) - margin)
	if not scenery.blocks(to) or scenery.blocks(from):
		return to
	for slide: Vector2 in [Vector2(to.x, from.y), Vector2(from.x, to.y)]:
		if not scenery.blocks(slide):
			return slide
	return from
