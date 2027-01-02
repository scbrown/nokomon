extends WorldFeature
## The familiar: how it is found and named, how it follows, what it says, and how
## watching Gloamoth from the ferns teaches it to glow. Where it digs is decided by
## the features burrow, buried and tunnel, which send it there. What it helps to move is up to
## HeavyFeature, and boulder teaches it.

const PORTRAIT: Texture2D = preload("res://assets/gen/familiar_portrait.png")
const LOCOMOTIVE: Texture2D = preload("res://assets/gen/cold_locomotive.png")
const TALL_FERN: Texture2D = preload("res://assets/gen/scenery_shrub_fern.png")
const LOW_FERN: Texture2D = preload("res://assets/gen/scenery_ferns.png")
const Footprints := preload("res://src/world/features/footprints.gd")
const DEFAULT_NAME := "Wick"
## What the first friend is introduced with, see first_friend.gd.
const FIRST_FRIEND: PackedStringArray = [
	"%s waits on your other side: a locust with a jackal's patience, and your first friend.",
	"It sat by the old graves when you came past, and began to count your steps. It has not finished, so it comes along.",
	"When a wild creature wants a battle, %s is the one who steps in front of you.",
]
## HollowDark finds the familiar by this group.
const GROUP := &"familiar"

## Where the locomotive's wheels touch the rail, in the middle.
const LOCOMOTIVE_PLACE := Vector2(261, 549)
const CAB := Vector2(342, 550)
## Lifts the sprite so that its position is at the feet, in source pixels.
const FEET := Vector2(0, -10)
## The lower edge of its feet, counted from that position.
const GROUND := 0
const IN_THE_AIR := 2
const ON_FOOTPLATE := Vector2(0, -24)

## It sets off when the player is this far away, and stops this close.
const START_GAP := 88.0
const REST_GAP := 54.0
const BESIDE := Vector2(-51, 3)
## Farther than the player can walk in one step: they were put somewhere else.
const JUMP := 60.0
const REST_AFTER := 1.2
## Once it can dig, its paws cannot keep still: it scratches the ground so long, every
## so many seconds of rest.
const SCRATCH_EVERY := 8.0
const SCRATCH_SECONDS := 0.75
## How fast it runs ahead to something of its own.
const ERRAND_SPEED := 300.0
## In the water it keeps its nose up and takes its time.
const SWIM_SPEED := 126.0
## With its nose on the ground it is slower than the player.
const SNIFF_SPEED := 150.0
## Where nobody waits for it, it takes its time as well.
const STROLL_SPEED := 120.0
const REACH := 100.0

## The ferns to watch from, within sight of the grove and out of Gloamoth's reach: where the
## feet of somebody among them are, down to the pool, and a little wider than they are drawn.
const FERNS := Rect2(1452, 384, 408, 168)
## About one step of the player. Whoever stands so near the ferns is among them as they are
## drawn, up to the tips of the tallest, and the lesson begins.
const STEP := 24.0
const GROVE := Vector2(1670, 330)
const WATCH_TIME := 4.0
const LIGHT_FROM_MOTH := "The moth folds its wings, and the light stays behind on %s's ears."
const LIGHT_TO_WALK_BY := "It is not much light. It is about as much as two of you need."
const LIGHT_LEFT_BEHIND := "Pale dust from a moth's wings still drifts over the ferns. It settles on %s's ears, and the light stays."
## Where the words of the lesson begin, from the player.
const BELOW := Vector2(0, 72)
const LIGHT := Color("#ffd16a")
const LIGHT_PALE := Color("#f3e6bd")

## How a new game begins, beside the locomotive.
const FOUND: PackedStringArray = [
	"The old locomotive at the end of the line has been cold for years.",
	"Something stirs in its firebox. Two long ears, grey with soot, and two bright eyes.",
]
## Here it still thinks of the firebox. The player begins at its edge.
const BY_THE_ENGINE := Rect2(120, 400, 320, 200)
const COMES_DOWN := "It hops down, sniffs your hand and decides to stay."
## Said in the same scene of the friend who battles for the player, so that nobody hears its
## name first when it is given EXP.
const WITH_YOU := "Your friend %s has walked with you from the start."

## Sprite in the world, with its feet at its position.
var companion: AnimatedSprite2D
var _shadow: Node2D
## Draws what the familiar wears over its sprite.
var _outfit: Node2D
## False until the opening scene is over.
var _following := false
## Where the player walked, so that the familiar takes the same way round things.
var _trail: Array[Vector2] = []
var _last_player := Vector2.ZERO
var _walking := false
var _facing := "down"
var _still_for := 0.0
## Seconds the player has watched without moving.
var _watched := 0.0
## Seconds left to say that the player moved too soon.
var _broken_off := 0.0
var _signs: Node2D
## What the lesson says, below the ferns and clear of the moth.
var _words := WorldWords.new()
## The feature that has sent it somewhere, or null, and where and what for.
var _sender: WorldFeature
var _errand := Vector2.ZERO
var _errand_pose := ""
## How it goes there: "walk", or "sniff" with its nose on the ground.
var _errand_gait := "walk"
## It went there out of habit, and what it does there when it is greeted. Nobody needs it there.
var _is_habit := false
var _habit_line := ""
## Says of a place in the world whether it has to swim there. The pond sets it.
var is_deep: Callable


func setup() -> void:
	# The parts take their own place in the world's depth order.
	y_sort_enabled = true
	WorldArt.stand(self, LOCOMOTIVE, LOCOMOTIVE_PLACE)
	# Low ones in front, so that they hide nobody.
	for place: Vector2 in [
		Vector2(1557, 453), Vector2(1647, 438), Vector2(1746, 447), Vector2(1518, 519), Vector2(1794, 522),
	]:
		WorldArt.stand(self, TALL_FERN, place)
	for place: Vector2 in [Vector2(1575, 543), Vector2(1626, 549), Vector2(1686, 546), Vector2(1737, 540)]:
		WorldArt.stand(self, LOW_FERN, place)
	companion = AnimatedSprite2D.new()
	companion.name = "Companion"
	companion.scale = Vector2.ONE * ExplorationWorld.PIXEL
	companion.offset = FEET
	companion.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	companion.add_to_group(GROUP)
	companion.add_to_group(SeeThrough.SEEN)
	add_child(companion)
	_shadow = WorldArt.cast_shadow(companion, GROUND)
	_outfit = Node2D.new()
	_outfit.name = "Outfit"
	_outfit.draw.connect(_draw_outfit)
	companion.add_child(_outfit)
	companion.frame_changed.connect(_outfit.queue_redraw)
	companion.animation_changed.connect(_outfit.queue_redraw)
	_signs = Node2D.new()
	_signs.name = "Signs"
	_signs.z_index = 4
	_signs.draw.connect(_draw_signs)
	add_child(_signs)
	add_child(_words)
	session.world_state.changed.connect(func(_key: StringName) -> void: _show_look())
	_show_look()

	_last_player = world.player.position
	if not given_name().is_empty():
		_join_player()
	elif session.player_position != Vector2.ZERO:
		# A save from before the familiar. Only a new game has no position yet.
		session.world_state.set_fact(&"familiar_name", DEFAULT_NAME)
		_join_player()
	else:
		_meet()


func given_name() -> String:
	return str(session.world_state.get_fact(&"familiar_name", ""))


func glows() -> bool:
	return session.familiar.glows()


## It runs ahead to this place, by itself, and stays there in this pose until it is
## called back. False while another feature has sent it somewhere.
func send_to(sender: WorldFeature, place: Vector2, pose: String, gait := "walk") -> bool:
	if not _following or (_sender != null and _sender != sender and not _is_habit):
		return false
	_come_down()
	_is_habit = false
	_sender = sender
	_errand = place
	_errand_pose = pose
	_errand_gait = gait
	return true


## The same for a habit. Whoever else sends it somewhere has it at once.
func stroll_to(sender: WorldFeature, place: Vector2, pose: String, line: String) -> bool:
	if not is_free_for(sender) or not send_to(sender, place, pose):
		return false
	_is_habit = true
	_habit_line = line
	return true


## Nobody but this one has sent it anywhere.
func is_free_for(sender: WorldFeature) -> bool:
	return _following and (_sender == null or _sender == sender)


func is_there(sender: WorldFeature) -> bool:
	return _sender == sender and companion.position == _errand


## It is on something that moves, and goes along with it. Only for who has sent it.
func carry(sender: WorldFeature, place: Vector2, pose: String) -> void:
	if _sender == sender:
		companion.position = place
		_errand = place
		_errand_pose = pose


## Frees it from whoever has it now, for somebody whom the player wants it to help at once.
## The others ask for it again by themselves.
func hurry_to(sender: WorldFeature) -> void:
	if _sender != null and _sender != sender:
		call_back(_sender)


## It is in the air, so many source pixels over this place, and in front of whatever stands
## there. Only for who has sent it, and until it is sent on or called back.
func fly(sender: WorldFeature, place: Vector2, height: float, pose: String) -> void:
	if _sender != sender:
		return
	carry(sender, place, pose)
	_rise(height)
	companion.z_index = IN_THE_AIR


## Where it holds a line, in the world.
func teeth() -> Vector2:
	var ahead := {"left": -7, "right": 7}.get(_facing, 0) as int
	return companion.position + (companion.offset + Vector2(ahead, 4)) * ExplorationWorld.PIXEL


func call_back(sender: WorldFeature) -> void:
	if _sender != sender:
		return
	_come_down()
	_sender = null
	_is_habit = false
	_still_for = 0.0
	_trail.assign([world.player.position])


func answers_last() -> bool:
	return true


func mark_over(player_position: Vector2) -> Vector2:
	return WorldArt.over_person(companion.position) if _following and _player_faces_it(player_position) else NOBODY


## The familiar is always near, so it answers only when the player has turned to
## it, and everything else that wants the key goes first.
func interact(player_position: Vector2) -> bool:
	if mark_over(player_position) == NOBODY:
		return false
	var line := _habit_line if _is_habit else line_at(player_position)
	dialogue.say(given_name(), [line.replace("{name}", given_name())])
	return true


## What the familiar does when greeted here.
func line_at(place: Vector2) -> String:
	if DenInside.has_place(place):
		return "{name} turns round three times on the warm earth, and once more to be sure."
	if GladeInside.has_place(place):
		return "{name} breathes without a sound. Only its nose moves."
	if PondInside.has_place(place):
		if session.familiar.swims():
			return "{name} shakes itself, and now you are wet as well. It looks very pleased."
		return "{name} dips one paw into the pond and holds it up to you. It would like to be shown how."
	if FenInside.has_place(place):
		if session.familiar.shows_spirits():
			return "{name} looks along the row and wags the tip of its tail, seven times."
		return "{name} watches the one who counts. Then it looks at the grass at the end of the row, and does not look away."
	if IcehouseInside.has_place(place):
		return "{name} lifts one paw after the other off the cold floor, and blows a small cloud at you."
	if session.familiar.listens() and place.distance_to(DroveWalk.HOME) < 130.0 and not session.world_state.get_fact(&"drove_seen"):
		return "{name} lays one ear on the smallest of the four stones, and takes it away again. Then it lays the other one there."
	match ClinicInside.area_at(place):
		ClinicInside.Area.ROOM:
			return "{name} hides behind your boots. The clinic smells of soap."
		ClinicInside.Area.SANCTUARY:
			return "{name} sits down in the grass and watches the others over the tips of its ears."
	if session.familiar.shows_spirits():
		var hint := SpiritSights.hint(place, session.world_state)
		if not hint.is_empty():
			return hint
	if ExplorationWorld.is_at_farms(place):
		return _line_at_farms(place)
	if Rect2(2040, 0, 504, 270).has_point(place):
		if RisingAir.rises_from_the_cleft(session.clock):
			return "{name} holds its ears over the cleft. They fill like two small sails."
		return "{name} looks after a leaf that the cleft has drawn in. It does not come out again."
	if place.x >= ExplorationWorld.HOLLOW_X:
		return "{name} keeps close and holds its ears high, so that you can see where to put your feet."
	if Footprints.MOSS.grow(45).has_point(place):
		if session.familiar.follows_tracks():
			return "{name} reads your steps in the moss, one after the other, up to your boots."
		return "{name} looks back at your prints in the moss, as if somebody else were about to read them. Stand still there with it."
	if Rect2(1780, 380, 140, 260).has_point(place):
		if glows() and session.familiar.follows_tracks() and not session.world_state.get_fact(&"shelter_open"):
			return "{name} runs its nose along the path. Somebody heavy goes home from here before the morning."
		if glows():
			return "{name}'s ears brighten. The dark between the trees draws back a little."
		return "{name} peers into the dark, then back towards the ferns north of the pool. There is light to spare there, for two who stand still."
	if Rect2(1660, 12, 170, 170).has_point(place) and not session.familiar.shows_spirits():
		return "{name} stands between the trees in the north with both ears up. Somebody is counting in there, very quietly."
	if Rect2(1545, 230, 240, 300).has_point(place):
		if glows():
			if world.get_node("MothWatch").can_be_watched():
				return ContentCatalog.creature(&"gloamoth").observation.hint
			return "{name}'s light swells and fades in time with the moth's wings."
		return "{name} cannot look away from the pale light over the ferns. It wants to stand still with you among them, just north of the pool."
	if Rect2(1518, 537, 288, 288).has_point(place):
		if session.familiar.swims():
			return "{name} looks down at the pool as if it had known all along how that is done."
		return "{name} sniffs at the reeds, sneezes and stays on the bank. Nobody here has time to teach it to swim."
	if Rect2(864, 590, 180, 220).has_point(place):
		if session.familiar.digs():
			return "{name} looks down the burrow, and then at its own paws."
		return "{name} will not leave those stones alone. Something scratches underneath, and it scratches back."
	if Rect2(930, 54, 270, 276).has_point(place):
		if session.familiar.moves_things():
			return "{name} looks up at the nests and keeps its ears flat, so that nobody takes them for branches."
		if glows():
			return "{name} looks from the boulder to the Mossbarrow and back. It would like to know when exactly one has to push."
		return "{name} leans on the boulder, slides down, and pretends that it only wanted to sit there."
	if place.distance_to(ExplorationWorld.CLINIC_DOOR) < 130.0:
		return "{name} hides behind your boots. The clinic smells of soap."
	if BY_THE_ENGINE.has_point(place):
		return "{name} looks at the cold firebox, then leans on your leg. This is the better place."
	if place.x < 864:
		return "{name} keeps close to your heels. There are too many people here."
	if place.x < 1152:
		return "{name} noses along the gravel and puffs out a little cloud of soot."
	return "{name}'s ears turn at every rustle. More lives here than you can see."


func _line_at_farms(place: Vector2) -> String:
	if FarmsLayout.is_in(place, FarmsLayout.SHELF):
		return "{name} lies down in one of the hollows, turns round, and does not quite fit."
	if FarmsLayout.is_in(place, FarmsLayout.SAND_PIT):
		return "{name} looks up at the turf, digs once, and has sand in both ears."
	if FarmsLayout.is_in(place, FarmsLayout.BIRD_SLOPE):
		if session.familiar.glides():
			return "The wind comes up the bank, and {name}'s ears lift by themselves."
		return "{name} spreads its ears into the wind and stands on its toes. So do the young birds on the bank, by day."
	if FarmsLayout.is_in(place, FarmsLayout.YARD):
		return "{name} has hay in one ear and does not want to be told."
	if FarmsLayout.is_in(place, FarmsLayout.OLD_PATH):
		return "{name} puts its paws into the old prints, one after the other. They are much too far apart."
	if FarmsLayout.is_in(place, Rect2(0, 512, 288, 288)):
		return "{name} rolls an apple in front of its nose and pretends that it runs away."
	if FarmsLayout.is_in(place, Rect2(0, 180, 220, 160)):
		return "{name} ducks each time a sail comes down, and then holds its ears into the wind."
	return "{name} rolls in the grass until its ears are green. Somewhere in the hedge something crackles."


static func fern_area() -> Rect2:
	# Below them is the pool.
	return FERNS.grow_individual(STEP, STEP, STEP, 0.0)


static func is_among_ferns(place: Vector2) -> bool:
	return fern_area().has_point(place)


static func with_you(friend_name: String) -> String:
	return WITH_YOU % friend_name


static func about_first_friend(friend_name: String) -> PackedStringArray:
	return [FIRST_FRIEND[0] % friend_name, FIRST_FRIEND[1], FIRST_FRIEND[2] % friend_name]


func _meet() -> void:
	companion.position = CAB
	companion.offset = ON_FOOTPLATE
	WorldArt.play(companion, "rest_right")
	# Up there it stands on iron, not on the ground.
	_shadow.hide()
	await dialogue.say("", FOUND)
	WorldArt.play(companion, "walk_right")
	_shadow.show()
	var hop := create_tween()
	hop.tween_property(companion, "position", world.player.position + BESIDE, 0.7)
	hop.parallel().tween_property(companion, "offset", FEET, 0.35).set_ease(Tween.EASE_IN)
	hop.tween_callback(WorldArt.play.bind(companion, &"idle_right"))
	# So the key that it is about to teach means the familiar, whoever tries it at once.
	hop.tween_callback(world.player.face.bind("left"))
	await dialogue.say("", [COMES_DOWN, with_you(session.party[0].nickname)])
	world.set_player_input_enabled(false)
	var naming := NamingBox.new()
	dialogue.get_parent().add_child(naming)
	var given: String = await naming.ask("What will you call it?", DEFAULT_NAME, PORTRAIT)
	naming.queue_free()
	session.world_state.set_fact(&"familiar_name", given)
	session.save()
	_last_player = world.player.position
	_facing = "right"
	_following = true
	# This also lets the player walk again.
	var line := "%s shakes off the soot. Turn to it and press %s when you want its company."
	dialogue.say(given, [line % [given, Prompts.text(&"interact")]])


func _join_player() -> void:
	companion.position = beside_player()
	_trail.clear()
	_walking = false
	_sender = null
	_is_habit = false
	_come_down()
	_following = true


## Where it stands when it has come to the player: not in water or in a wall.
func beside_player() -> Vector2:
	var at := world.player.position
	for beside: Vector2 in [BESIDE, BESIDE * Vector2(-1, 1)]:
		if world.player.limit_step(at, at + beside) == at + beside:
			return at + beside
	return at


func _come_down() -> void:
	_rise(0.0)
	companion.z_index = 0


## What it wears is drawn from the same offset, so that goes up with it.
func _rise(height: float) -> void:
	var offset := FEET - Vector2(0, roundf(height))
	if companion.offset != offset:
		companion.offset = offset
		_outfit.queue_redraw()


func _show_look() -> void:
	companion.sprite_frames = session.familiar.frames()
	_outfit.queue_redraw()


## On the frame that is shown now. All looks share their attachment points.
func _draw_outfit() -> void:
	var picture := companion.sprite_frames.get_frame_texture(companion.animation, companion.frame)
	if picture == null:
		return
	var size := picture.get_size()
	AttachmentPoints.draw_cosmetics(
		_outfit, Rect2(companion.offset - size / 2, size), size,
		AttachmentPoints.FAMILIAR, companion.animation, companion.frame, session.familiar.cosmetics
	)


func _player_faces_it(player_position: Vector2) -> bool:
	var towards := companion.position - player_position
	if towards.length() > REACH:
		return false
	return towards.normalized().dot(world.player.ahead()) > 0.6


func _physics_process(delta: float) -> void:
	if not _following:
		return
	if _sender != null and world.player.position.distance_to(_last_player) <= JUMP:
		_run_errand(delta)
	else:
		_follow(delta)
	if not glows():
		_watch(delta)


func _run_errand(delta: float) -> void:
	_last_player = world.player.position
	var way := _errand - companion.position
	var speed := SNIFF_SPEED if _errand_gait == "sniff" else ERRAND_SPEED
	if _is_habit:
		speed = STROLL_SPEED
	if _is_afloat():
		speed = SWIM_SPEED
	companion.position = companion.position.move_toward(_errand, speed * delta)
	if way == Vector2.ZERO:
		_facing = _errand_pose.get_slice("_", 1)
		_show_as(_errand_pose.get_slice("_", 0))
		return
	if absf(way.x) > absf(way.y):
		_facing = "right" if way.x > 0.0 else "left"
	else:
		_facing = "down" if way.y > 0.0 else "up"
	_show_as(_errand_gait)


func _follow(delta: float) -> void:
	var at := world.player.position
	if at.distance_to(_last_player) > JUMP:
		_join_player()
	elif at != _last_player:
		_trail.append(at)
	_last_player = at

	var gap := companion.position.distance_to(at)
	if gap <= REST_GAP:
		_trail.clear()
		_walking = false
	elif gap > START_GAP:
		_walking = true
	if not _walking:
		_still_for += delta
		_show_as(_resting_pose())
		return

	_still_for = 0.0
	var before := companion.position
	# Faster the farther behind it is, so it neither stutters nor gets lost.
	var step := clampf((gap - REST_GAP) * 4.0, 60.0, 420.0) * delta
	while step > 0.0 and not _trail.is_empty():
		var to_next := companion.position.distance_to(_trail[0])
		companion.position = companion.position.move_toward(_trail[0], step)
		if to_next <= step:
			_trail.remove_at(0)
		step -= to_next
	var moved := companion.position - before
	if absf(moved.x) > absf(moved.y):
		_facing = "right" if moved.x > 0.0 else "left"
	elif moved.y != 0.0:
		_facing = "down" if moved.y > 0.0 else "up"
	_show_as("walk")


## In deep water it swims, whatever it would do on land, and casts no shadow on the ground.
func _show_as(pose: String) -> void:
	var is_afloat := _is_afloat()
	_shadow.visible = not is_afloat
	WorldArt.play(companion, ("swim" if is_afloat else pose) + "_" + _facing)


func _is_afloat() -> bool:
	return is_deep.is_valid() and is_deep.call(companion.position)


func _resting_pose() -> String:
	if session.familiar.digs() and fmod(_still_for, SCRATCH_EVERY) > SCRATCH_EVERY - SCRATCH_SECONDS:
		return "dig"
	return "rest" if _still_for > REST_AFTER else "idle"


## The lesson. It waits while a box, the satchel or a battle is open, and starts
## again when the player walks.
func _watch(delta: float) -> void:
	var had_signs := _watched > 0.0 or _broken_off > 0.0
	_broken_off = maxf(_broken_off - delta, 0.0)
	var player := world.player
	if not is_among_ferns(player.position) or player.velocity != Vector2.ZERO:
		if _watched > 0.6:
			_broken_off = 2.0
		_watched = 0.0
	elif player.input_enabled:
		_watched += delta
		if _watched >= WATCH_TIME:
			_learn()
	if had_signs or _watched > 0.0:
		_signs.queue_redraw()
	_words.keep(_said(), player.position + BELOW)


func _said() -> String:
	if glows():
		return ""
	if _broken_off > 0.0:
		return "The light scatters. Stand still and it will come back."
	return "Keep still" + ".".repeat(1 + int(_watched * 2.0) % 3) if _watched > 0.0 else ""


func _learn() -> void:
	_watched = 0.0
	session.world_state.set_fact(&"adaptation_glow", true)
	session.save()
	dialogue.say(given_name(), [
		(LIGHT_FROM_MOTH if _is_moth_there() else LIGHT_LEFT_BEHIND) % given_name(),
		"%s has learned to glow, for good. Dark places are open to you now." % given_name(),
		LIGHT_TO_WALK_BY,
	])


## The moths may all be away or befriended. The lesson does not need them.
func _is_moth_there() -> bool:
	return world._creatures.any(
		func(creature: VisibleCreature) -> bool: return creature.creature_id() == &"gloamoth" and not creature.is_away
	)


## Light drifts from the moth to the familiar, more of it the longer they watch.
func _draw_signs() -> void:
	if glows() or _watched <= 0.0:
		return
	var moth := world.creature_named("Gloamoth")
	var from := moth.feet() - Vector2(0, VisibleCreature.GROUND) if moth != null else GROVE
	var to := companion.position + Vector2(0, -30)
	var progress := _watched / WATCH_TIME
	var motes := 5 + int(progress * 16.0)
	for index in motes:
		var way := fposmod(_watched * 0.45 + index * 0.618, 1.0)
		var sway := Vector2(sin(way * 7.0 + index), cos(way * 5.0 + index * 2.0)) * 36.0 * (1.0 - way)
		_draw_mote(from.lerp(to, way) + sway, 2 if index % 3 == 0 else 1)
	# A ring of light closes around the familiar as the lesson nears its end.
	for index in int(progress * 24.0):
		_draw_mote(to + Vector2.UP.rotated(TAU * index / 24.0) * 42.0, 1)


## `size` is in source pixels, on the world's pixel grid.
func _draw_mote(at: Vector2, size: int) -> void:
	var pixel := float(ExplorationWorld.PIXEL)
	_signs.draw_rect(Rect2(at.snappedf(pixel), Vector2.ONE * pixel * size), LIGHT if size == 1 else LIGHT_PALE)
