extends WorldFeature
## Brassleaf before and after the water decision: the mill and its keeper, the
## garden, the lamps, one house and three townspeople. All of it is drawn from
## the saved fact.

const MILL_FEET := Vector2(777, 297)
const MILL_DOOR := Vector2(735, 330)
const GARDEN := Vector2(672, 345)
const BED := Vector2(96, 0)
const LAMPS: Array[Vector2] = [
	Vector2(234, 423), Vector2(474, 423), Vector2(642, 423), Vector2(468, 942), Vector2(777, 936),
]
const LAMP := "scenery/lamp_%s"
## These burn from the evening on while the town has to save its oil. With the water
## comes oil enough for all of them, by day as well.
const LAMPS_OF_THE_POOR: Array[Vector2] = [Vector2(474, 423), Vector2(777, 936)]
## The mill keeper's house, and its windows in source pixels of its picture.
const HOUSE_FEET := Vector2(540, 351)
const WINDOWS: Array[Vector2] = [Vector2(13, 41), Vector2(63, 41)]
## The solid base of the mill, in source pixels from its feet.
const MILL_BASE := Rect2(-28, -58, 57, 59)
const REACH := 62.0
const WHEEL_FRAMES := 3
const WHEEL_SPEED := 6.0

const TREAT := &"moss_biscuit"
## True while a treat waits at the mill. A rest sets it; taking the treat ends it.
const TREAT_READY := &"mill_treat_ready"

const PEOPLE := {"elder": Vector2(309, 408), "child": Vector2(576, 408), "porter": Vector2(840, 543)}
const LINES := {
	"elder": {
		WaterDecision.UNDECIDED: ["I have seen dry summers. I have never seen the bottom of our well."],
		WaterDecision.TOWN: ["The well is full again. I went to look at the pool, too. I did not stay long."],
		WaterDecision.POOL: ["Two buckets a day for each house, and the clinic first. That house there was never quiet before."],
	},
	"child": {
		WaterDecision.UNDECIDED: ["I give the beans my washing water. They are still brown."],
		WaterDecision.TOWN: ["The beans came up! I wanted to show a newt, but I can't find any."],
		WaterDecision.POOL: ["Something sang at the pool last night. I heard it from my bed. Our beans died, though."],
	},
	"porter": {
		WaterDecision.UNDECIDED: ["In a dry summer the train used to bring us water in barrels. It has been cold for years now, and the barrels are empty."],
		WaterDecision.TOWN: ["We have flour to send again, so they want to wake the old train. They even talk of a second track, out toward the trees."],
		WaterDecision.POOL: ["The mill keeper asked me for a ticket, one way. But the train is cold, so it was a long walk down the line."],
	},
}
## What they add once the old path at the farms is decided.
const PATH_LINES := {
	"elder": {
		PathDecision.THROUGH: "A loaf is fourpence now, and I cut mine thinner. My grandfather told me of antlers on the road at dusk. I thought that he made it up.",
		PathDecision.AROUND: "Bread is twopence still, as in the good years. Nobody talks about the old stones out there any more.",
		PathDecision.LANE: "Threepence for a loaf. It is enough, as long as nobody asks for seconds.",
	},
	"child": {
		PathDecision.THROUGH: "We went out to the farms to see them! There are small ones, too. On Thursdays there is soup without bread now.",
		PathDecision.AROUND: "I waited by the signpost until it was dark. Nobody with antlers came. They go another way now, Mother says.",
		PathDecision.LANE: "They only come through when I am in bed. That is not fair.",
	},
	"porter": {
		PathDecision.THROUGH: "Three from the farms came past with their bundles and walked down the line. Good harvest hands. There is no harvest for them here.",
		PathDecision.AROUND: "Two baskets of apples from the orchard, for Brassleaf. That row never came to us before.",
		PathDecision.LANE: "They carried apple trees to the bank, for props. The leaves were still on.",
	},
}
const MILL_KEEPER := "Mill keeper"
const MILL_NEED: PackedStringArray = [
	"No water, no wheel. No wheel, no flour. It has been like this since spring.",
	"There is an old sluice at the spring, behind the Hollow. It could send the water down here again.",
	"If nothing changes before autumn, I will have to close the mill and go.",
]
const MILL_TREAT: PackedStringArray = ["You look rested. Here, a biscuit from this morning's flour, for one of your friends."]
const MILL_FULL: PackedStringArray = ["Your satchel is full of biscuits. I will keep this one for you."]
const MILL_WAIT: PackedStringArray = ["The wheel has not stopped since the water came. Come by after your next rest, and I will have a biscuit for you."]
const MILL_NOTE: PackedStringArray = ["\"Closed. Gone down the line to look for work. The key is at the station.\""]

const MILL_LITTLE: PackedStringArray = ["The wheel turns, but there is little barley to put under the stone. No biscuits these days, I am sorry. Every crumb goes into the loaves."]

## Everything that changes with the decision, built anew each time.
var _ground: Node2D
var _standing: Node2D
var _turning_mill: AnimatedSprite2D
var _solid: Array[Rect2] = []


func setup() -> void:
	y_sort_enabled = true
	_solid = [
		WorldScenery.base_of("house_red_lit", HOUSE_FEET),
		Rect2(MILL_FEET + MILL_BASE.position * ExplorationWorld.PIXEL, MILL_BASE.size * ExplorationWorld.PIXEL),
	]
	for feet in LAMPS:
		_solid.append(WorldScenery.base_of("lamp_post", feet))
	session.rested.connect(_on_rested)
	session.world_state.changed.connect(_on_fact_changed)
	session.clock.turned.connect(_show_state)
	for id: String in PEOPLE:
		WorldArt.person(self, id, PEOPLE[id])
	_show_state()


## The wheel turns only for those who see it.
func _process(_delta: float) -> void:
	if not is_instance_valid(_turning_mill):
		return
	var is_seen := WorldArt.is_near_view(self, MILL_FEET, 400.0)
	if is_seen and not _turning_mill.is_playing():
		_turning_mill.play()
	elif not is_seen and _turning_mill.is_playing():
		_turning_mill.pause()


func mark_over(player_position: Vector2) -> Vector2:
	for place: Vector2 in [MILL_DOOR] + PEOPLE.values():
		if player_position.distance_to(place) <= REACH:
			return WorldArt.over_person(place)
	return NOBODY


func interact(player_position: Vector2) -> bool:
	if player_position.distance_to(MILL_DOOR) <= REACH:
		_visit_mill()
		return true
	for id: String in PEOPLE:
		if player_position.distance_to(PEOPLE[id]) <= REACH:
			dialogue.say(id.capitalize(), lines_of(id))
			return true
	return false


func lines_of(id: String) -> PackedStringArray:
	var lines := PackedStringArray(LINES[id][WaterDecision.made(session.world_state)])
	var goes := PathDecision.made(session.world_state)
	if goes != PathDecision.UNDECIDED:
		lines.append(PATH_LINES[id][goes])
	return lines


func blocks(position_value: Vector2) -> bool:
	return _solid.any(func(base: Rect2) -> bool: return base.has_point(position_value))


## The feet of the lamps that give light now.
static func burning_lamps(goes_to: String, is_lamp_time: bool) -> Array[Vector2]:
	if goes_to == WaterDecision.TOWN:
		return LAMPS
	if is_lamp_time:
		return LAMPS_OF_THE_POOR
	return []


func _visit_mill() -> void:
	match WaterDecision.made(session.world_state):
		WaterDecision.TOWN:
			dialogue.say(MILL_KEEPER, _give_treat())
		WaterDecision.POOL:
			dialogue.say("Note on the door", MILL_NOTE)
		_:
			dialogue.say(MILL_KEEPER, MILL_NEED)


## Hands over a waiting treat, if there is room for it, and returns the words.
func _give_treat() -> PackedStringArray:
	if not session.world_state.get_fact(TREAT_READY):
		return MILL_LITTLE if PathDecision.made(session.world_state) == PathDecision.THROUGH else MILL_WAIT
	if session.inventory.add_item(ContentCatalog.item(TREAT)) == 0:
		return MILL_FULL
	session.world_state.set_fact(TREAT_READY, false)
	session.save()
	return MILL_TREAT


func _on_rested() -> void:
	# Without the field across the old path there is no barley left for biscuits.
	var has_barley := PathDecision.made(session.world_state) != PathDecision.THROUGH
	if WaterDecision.made(session.world_state) == WaterDecision.TOWN and has_barley:
		session.world_state.set_fact(TREAT_READY, true)


func _on_fact_changed(key: StringName) -> void:
	if key == WaterDecision.FACT:
		_show_state()


func _show_state() -> void:
	if _ground != null:
		_ground.queue_free()
		_standing.queue_free()
	_ground = Node2D.new()
	_standing = Node2D.new()
	_standing.y_sort_enabled = true
	add_child(_ground)
	add_child(_standing)

	var goes_to := WaterDecision.made(session.world_state)
	var watered := goes_to == WaterDecision.TOWN
	var crops := "green" if watered else "brown"
	var burning := burning_lamps(goes_to, session.clock.is_lamp_time())
	for feet in LAMPS:
		if feet in burning:
			var light := WorldArt.generated("lamp_light")
			WorldArt.lay(_ground, light, feet - light.get_size() * ExplorationWorld.PIXEL / 2)
		WorldArt.stand(_standing, WorldArt.generated(LAMP % ("lit" if feet in burning else "dark")), feet)
	WorldArt.lay(_ground, WorldArt.generated("garden_cabbage_" + crops), GARDEN)
	WorldArt.lay(_ground, WorldArt.generated("garden_beans_" + crops), GARDEN + BED)
	if watered:
		_build_turning_mill()
	else:
		WorldArt.stand(_standing, WorldArt.generated("mill_standing"), MILL_FEET)
	_build_house(goes_to == WaterDecision.POOL)
	if goes_to != WaterDecision.POOL:
		WorldArt.person(_standing, "mill_keeper", MILL_DOOR)


## Dark and shuttered once the mill keeper has left.
func _build_house(is_empty: bool) -> void:
	var house := WorldArt.stand(_standing, WorldScenery.picture("house_red_dark" if is_empty else "house_red_lit"), HOUSE_FEET)
	if not is_empty:
		return
	for window in WINDOWS:
		var shutters := WorldArt.lay(house, WorldArt.generated("window_shuttered"), house.offset + window)
		# The house already has the world's pixel size.
		shutters.scale = Vector2.ONE


func _build_turning_mill() -> void:
	var frames := SpriteFrames.new()
	frames.set_animation_speed(&"default", WHEEL_SPEED)
	for index in WHEEL_FRAMES:
		frames.add_frame(&"default", WorldArt.generated("mill_turning_%d" % index))
	var size := frames.get_frame_texture(&"default", 0).get_size()
	var mill := AnimatedSprite2D.new()
	mill.sprite_frames = frames
	mill.centered = false
	mill.offset = Vector2(-size.x / 2, -size.y)
	mill.position = MILL_FEET
	mill.scale = Vector2.ONE * ExplorationWorld.PIXEL
	mill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mill.add_to_group(SeeThrough.TALL)
	_standing.add_child(mill)
	mill.play()
	_turning_mill = mill
