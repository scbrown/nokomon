extends GapFeature
## The pit in the north-east of the farms, where the railway took the earth for its bank. In
## its corner a piece of turf is left standing. Nobody can climb the sand below it, so only
## the birds of the plough go there, and whoever has somebody who glides. Down it is one
## slide, and a cart track leads out of the pit.

const OVER := &"glided_sand"
## World fact: the surveyors' tin has been opened.
const TIN_FOUND := &"surveyors_tin_found"
const HOMES: Array[Vector2] = [Vector2(1261, 55), Vector2(1245, 40), Vector2(1270, 34)]
const SCRAPES: Array[Vector2] = [Vector2(1254, 51), Vector2(1238, 36), Vector2(1263, 29), Vector2(1224, 24)]
const TIN := Vector2(1240, 24)
const TIN_REACH := 48.0
const TIN_GIVES := &"copper_scrap"
const TIN_COUNT := 4
## One gust in so many is enough for those who can do it.
const SOARS_EVERY := 14.0

const TIN_LINES: PackedStringArray = [
	"A tin, half sunk in the turf. In it are ends of copper wire, and a notebook that has been wet and dry again.",
	"\"May 3rd. The line is to go through here. May 4th. Five nests. Told them the ground is too soft, and set the rods farther south.\"",
	"\"It is not too soft.\" That is the last page. You take the wire and leave the notebook to the birds.",
]
const TIN_AGAIN: PackedStringArray = ["\"It is not too soft.\" You close the tin again, so that the rain stays out."]

var _birds: SoaringBirds
var _seconds := 0.0


func _init() -> void:
	fact = OVER
	for side: Array in [
		[Vector2(1121, 58), Vector2(1112, 61), Vector2(1128, 57), Vector2(1100, 54)],
		[Vector2(1214, 47), Vector2(1223, 50), Vector2(1208, 48), Vector2(1232, 57)],
	]:
		rods.append(FarmsLayout.at(side[0]))
		stands.append(FarmsLayout.at(side[1]))
		edges.append(FarmsLayout.at(side[2]))
		waits.append(FarmsLayout.at(side[3]))
	height = 18.0
	ledge = FarmsLayout.area(FarmsLayout.SHELF)
	drop_to = FarmsLayout.at(Vector2(0, 99)).y
	rod_lines = [
		"A rod with two iron eyes, and another across the pit, on a corner of turf that the diggers left standing.",
		"The sand under it runs away as soon as you set a foot on it. In the grass up there are hollows, as big as a bird.",
	]
	arrival_lines = [
		"So this is where they sleep: four hollows in the turf, and no fox has ever been up here.",
		"The old one looks at {name}, and then at the sky, and stays where it is. Back down it is one slide through the sand.",
	]


func setup() -> void:
	for scrape in SCRAPES:
		var picture := WorldArt.generated("bird_scrape")
		WorldArt.lay(self, picture, FarmsLayout.at(scrape - (picture.get_size() / 2).floor())).z_index = WorldScenery.FLAT_Z
	WorldArt.stand(self, WorldArt.generated("survey_tin"), FarmsLayout.at(TIN))
	var homes: Array[Vector2] = []
	for home in HOMES:
		homes.append(FarmsLayout.at(home))
	_birds = SoaringBirds.new(homes)
	add_child(_birds)
	begin()
	_show_birds()


## There was grass and an apple tree in a game from before the pit. Whoever closed it where its walls are now
## goes on below the shelf, because the nearest open place could be up there.
func wakes_at(place: Vector2) -> Vector2:
	var is_in_a_wall := FarmsLayout.is_in(place, FarmsLayout.SAND_PIT) and world._is_blocked(place)
	return _below_the_ledge(place) if is_in_a_wall else super(place)


func mark_over(player_position: Vector2) -> Vector2:
	if _is_at_tin(player_position):
		return WorldArt.over_height(FarmsLayout.at(TIN), 10)
	return super(player_position)


func interact(player_position: Vector2) -> bool:
	if not _is_at_tin(player_position):
		return super(player_position)
	if session.world_state.get_fact(TIN_FOUND):
		tell(TIN_AGAIN)
		return true
	session.world_state.set_fact(TIN_FOUND, true)
	session.inventory.add_item(ContentCatalog.item(TIN_GIVES), TIN_COUNT)
	session.save()
	tell(TIN_LINES)
	return true


func _is_at_tin(place: Vector2) -> bool:
	return is_ready() and place.distance_to(FarmsLayout.at(TIN)) <= TIN_REACH


## By day they are at their lesson until the familiar has had it, too.
func _show_birds() -> void:
	_birds.visible = session.familiar.glides() or not RisingAir.is_bird_time(session.clock)


func _physics_process(delta: float) -> void:
	super(delta)
	if not ExplorationWorld.is_at_farms(world.player.position):
		return
	_show_birds()
	if not _birds.visible:
		return
	_seconds += delta
	var now := fposmod(_seconds, SOARS_EVERY)
	var from := SOARS_EVERY - 3.0
	if now > from and RisingAir.is_bird_time(session.clock):
		_birds.soar(inverse_lerp(from, SOARS_EVERY, now), delta)
	else:
		_birds.sit(delta if RisingAir.is_bird_time(session.clock) else 0.0)
