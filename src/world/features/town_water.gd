extends WorldFeature
## Brassleaf before and after the water decision: the mill and its keeper, the
## garden, the lamps, one house and three townspeople. All of it is drawn from
## the saved fact. Where the people are at this hour says PeopleDay.

const Familiar := preload("res://src/world/features/familiar.gd")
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

const PEOPLE: Array[StringName] = [&"elder", &"child", &"porter"]
const KEEPER := &"mill_keeper"
## What somebody says first who is inside: when it rains, and in the evening and at night.
const AT_THE_DOOR := {
	"elder": ["Stand under the eaves, you are dripping.", "Come into the light, so that I can see who knocks. Ah. It is you."],
	"child": ["Mother says no puddles today. Are there good ones?", "I was not asleep! I was only in bed."],
	"porter": ["Come to the step. A cab keeps dry, even a cold one.", "Good evening. Somebody has to sit up in case a train comes."],
	"mill_keeper": ["Stay in the doorway, please. Flour and rain do not go together.", "Who knocks so late? Wait. Now, what is it?"],
}
## The mill keeper in the rain, for as long as there is no flour that could get wet.
const RAIN_ON_A_DRY_MILL := "Come under the roof. Keeping dry is all that this mill has done since spring."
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
## What they add once the caps in the Hollow are decided.
const HOLLOW_LINES := {
	"elder": {
		HollowDecision.LIGHT: "The lamps burn caps again, and the Hollow shines like a station at night. I used to watch its crown from my window. Now I watch lanterns.",
		HollowDecision.LEFT: "Tallow in the lamps, as when I was young. The street is dark at night, and the Hollow glows.",
		HollowDecision.SLEEP: "Caps in the lamps on the long nights only. On the others we sit in the dark and look over at the Hollow.",
	},
	"child": {
		HollowDecision.LIGHT: "The big moth has gone away. I never saw it. Now I never will.",
		HollowDecision.LEFT: "The gatherer gave me the little knife before going to the farms. I am not allowed to use it.",
		HollowDecision.SLEEP: "The gatherer lets me carry the basket. We have to whisper the whole way.",
	},
	"porter": {
		HollowDecision.LIGHT: "A crate of lanterns came up the line for the Hollow, and lamp oil for a year. Somebody paid for it. I do not ask who.",
		HollowDecision.LEFT: "The gatherer went past with an empty basket, out toward the farms. They need hands there.",
		HollowDecision.SLEEP: "Twice a week the gatherer goes by at an odd hour, very early, and comes back with half a basket.",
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
const MILL_AT_NIGHT: PackedStringArray = ["\"Gone home. It is the next house, the one beside the beds. Knock, if it cannot wait.\""]
const MILL_NOTE: PackedStringArray = ["\"Closed. Gone down the line to look for work. The key is at the station.\""]

const MILL_LITTLE: PackedStringArray = ["The wheel turns, but there is little barley to put under the stone. No biscuits these days, I am sorry. Every crumb goes into the loaves."]

const CAB_LIT: Texture2D = preload("res://assets/gen/cold_locomotive_cab_lit.png")
## The dark opening of the cab, in source pixels from the wheels of the locomotive.
const CAB_CORNER := Vector2(14, -35)
## The houses of SceneryLayout by who is at home in them.
const HOUSES: Dictionary[StringName, String] = {PeopleDay.OCHRE: "house_ochre_lit", PeopleDay.RED: "house_red_lit"}

var _folk: Folk
var _cab: Sprite2D
## The house at HOUSE_FEET.
var _house: Sprite2D
var _lit_homes: Array[StringName] = []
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
	_folk = Folk.new(world, session.clock, PEOPLE + [KEEPER])
	marks_in = Folk.reached_in(PEOPLE + [KEEPER], REACH).merge(Rect2(MILL_DOOR, Vector2.ZERO).grow(REACH + 1.0))
	add_child(_folk)
	_cab = WorldArt.stand(self, CAB_LIT, Familiar.LOCOMOTIVE_PLACE + Vector2(0, 1))
	_cab.offset = CAB_CORNER
	_show_state()


## The wheel turns only for those who see it.
func _process(_delta: float) -> void:
	_show_windows()
	if not is_instance_valid(_turning_mill):
		return
	var is_seen := WorldArt.is_near_view(self, MILL_FEET, 400.0)
	if is_seen and not _turning_mill.is_playing():
		_turning_mill.play()
	elif not is_seen and _turning_mill.is_playing():
		_turning_mill.pause()


func mark_over(player_position: Vector2) -> Vector2:
	var mark := _folk.mark_over(player_position, REACH)
	if mark == NOBODY and player_position.distance_to(MILL_DOOR) <= REACH:
		return WorldArt.over_person(MILL_DOOR)
	return mark


## Each of the people answers for themselves; the note on the door is the feature itself.
func answerer(player_position: Vector2) -> StringName:
	return _folk.nearest(player_position, REACH)


## Whoever is inside comes to the door.
func interact(player_position: Vector2) -> bool:
	var id := _folk.nearest(player_position, REACH)
	if not id.is_empty():
		_folk.look_at_place(id, player_position)
		var remembrance := world.get_node("Remembrance")
		if remembrance.keeps_silent(id):
			return true
		if id == KEEPER:
			_visit_mill_keeper(remembrance.words_for(id))
		else:
			dialogue.say(id.capitalize(), greeting(id) + remembrance.words_for(id) + lines_of(id) + _wonders(id))
	elif player_position.distance_to(MILL_DOOR) <= REACH:
		var has_left := WaterDecision.made(session.world_state) == WaterDecision.POOL
		dialogue.say("Note on the door", MILL_NOTE if has_left else MILL_AT_NIGHT)
	else:
		return false
	return true


## Where one finds somebody now, be it in the open or behind a door.
func place_of(id: StringName) -> Vector2:
	return _folk.step_of(id).place


## Whether one of the people here is nearer than this. Then the key is for them, and not for
## what stands beside their door.
func has_somebody_nearer(place: Vector2, distance: float) -> bool:
	return not _folk.nearest(place, minf(distance, REACH)).is_empty()


## Only from behind a door. Outside, all of them come to the point at once.
func greeting(id: StringName) -> PackedStringArray:
	if not _folk.step_of(id).is_inside():
		return []
	if id == KEEPER and session.clock.is_raining() and WaterDecision.made(session.world_state) == WaterDecision.UNDECIDED:
		return [RAIN_ON_A_DRY_MILL]
	return [AT_THE_DOOR[String(id)][0 if session.clock.is_raining() else 1]]


func lines_of(id: String) -> PackedStringArray:
	var lines := PackedStringArray(LINES[id][WaterDecision.made(session.world_state)])
	var goes := PathDecision.made(session.world_state)
	if goes != PathDecision.UNDECIDED:
		lines.append(PATH_LINES[id][goes])
	var caps := HollowDecision.made(session.world_state)
	if caps != HollowDecision.UNDECIDED:
		lines.append(HOLLOW_LINES[id][caps])
	return lines


## What they think of the familiar by now, once.
func _wonders(id: StringName) -> PackedStringArray:
	var words := Wondering.words_of(id, session.world_state)
	if not words.is_empty():
		# Before the words, so that closing the game in the middle does not say them twice.
		Wondering.note(id, session.world_state)
		session.save()
	return words


func blocks(position_value: Vector2) -> bool:
	return _solid.any(func(base: Rect2) -> bool: return base.has_point(position_value))


## The feet of the lamps that give light now.
static func burning_lamps(goes_to: String, is_lamp_time: bool) -> Array[Vector2]:
	if goes_to == WaterDecision.TOWN:
		return LAMPS
	if is_lamp_time:
		return LAMPS_OF_THE_POOR
	return []


func _visit_mill_keeper(remembered: PackedStringArray) -> void:
	var has_water := WaterDecision.made(session.world_state) == WaterDecision.TOWN
	dialogue.say(MILL_KEEPER, greeting(KEEPER) + remembered + (_give_treat() if has_water else MILL_NEED))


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
	_folk.set_here(KEEPER, goes_to != WaterDecision.POOL)
	_lit_homes = PeopleDay.lit_homes(session.clock, session.world_state)
	_light_windows()


## A light in the window tells who is at home.
func _show_windows() -> void:
	var lit := PeopleDay.lit_homes(session.clock, session.world_state)
	if lit != _lit_homes:
		_lit_homes = lit
		_light_windows()


func _light_windows() -> void:
	for home in HOUSES:
		world._scenery.light_windows(HOUSES[home], home in _lit_homes)
	_house.texture = WorldScenery.picture("house_red_lit" if PeopleDay.MILL_HOUSE in _lit_homes else "house_red_dark")
	_cab.visible = PeopleDay.CAB in _lit_homes


## Shuttered once the mill keeper has left.
func _build_house(is_empty: bool) -> void:
	_house = WorldArt.stand(_standing, WorldScenery.picture("house_red_dark"), HOUSE_FEET)
	if not is_empty:
		return
	for window in WINDOWS:
		var shutters := WorldArt.lay(_house, WorldArt.generated("window_shuttered"), _house.offset + window)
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
