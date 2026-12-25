extends WorldFeature
## The tied gate on the old path, where the player decides what becomes of it, and the
## work for a lane between the two answers. PathDecision holds the rules, farms.gd draws
## what comes of it, and herd.gd shows who goes there.

## In source pixels from the corner of the farms.
const GATE := Vector2(488, 518)
const REACH := 72.0
## The mark over the gate and over a load hangs so many source pixels above its foot.
const MARK_HEIGHT := 30
const SPEAKER := "The gate"
const GATE_LINES: PackedStringArray = [
	"A gate, tied shut with a wet rope. The knot is a year old.",
	"The old path goes on behind it, straight into standing barley.",
]
## What is still missing before anybody can decide.
const NEEDS_FARMER := "Whoever sowed here knew what lies under it. They will have a reason."
const NEEDS_KEEPER := "Fresh apples lie on this side of the hedge. Somebody in the orchard still waits for somebody."
const NEEDS_HERD := "New prints come up to the bank and turn round. Whoever made them comes after dusk, from the north."
const NEEDS_WATER := "Nobody will talk of the path while nobody knows where the water goes."

const EXPLANATION: PackedStringArray = [
	"On this side the bank, on the other the barley. A knife would do for the rope.",
	"To open the path: an arch through the bank, and no barley here again. Bread gets dear, and whoever came for the harvest has to go.",
	"To lead them around: cloth on stakes, up to the hill road. The field stays. That way is two days longer, and the young ones do not all arrive.",
	"A herd does not learn a way twice, and nobody sows on a trodden field. This is for good.",
]
const LANE_READY := "Or a lane: props, stone and stakes are ready. Bread gets a little dearer, the herd finds no rest here, and the last row of the orchard is felled."
const QUESTION := "What becomes of the old path?"
const OPTIONS := {
	PathDecision.THROUGH: "Open it for the herd",
	PathDecision.AROUND: "Lead the herd around",
	PathDecision.LANE: "Cut a lane between",
}
const LEAVE := "Leave it for now"
const CONFIRM := {
	PathDecision.THROUGH: ["Open the old path? There will be no field here again.", "Yes, open it"],
	PathDecision.AROUND: ["Lead them around? They will not come back to this path.", "Yes, lead them around"],
	PathDecision.LANE: ["Cut the lane? The three old trees will be felled for it.", "Yes, cut the lane"],
}
## While it is dark.
const WORK := {
	PathDecision.THROUGH: "It takes nine days. The farmer cuts the last of the barley alone, and nobody helps, because nobody dares to ask.",
	PathDecision.AROUND: "It takes four evenings. You set the stakes, and the farmhand ties the cloth. On the fifth evening the wind moves all of it.",
	PathDecision.LANE: "It takes twelve days. The farm digs, the orchard holds the rope, and each of them looks past the other.",
}
## How many evenings that takes, as it says.
const DAYS := {PathDecision.THROUGH: 9, PathDecision.AROUND: 5, PathDecision.LANE: 12}
const DECIDED := {
	PathDecision.THROUGH: "The arch smells of new stone. At the height of your shoulder there are hairs on it, brown and grey.",
	PathDecision.AROUND: "The hedge has been planted shut. In a few years nobody will see where the gate was.",
	PathDecision.LANE: "Two rows of stakes with a rope between them, and barley on both sides. It is just as wide as the path.",
}
## Where the player stands afterwards: near enough to see them, and out of their way.
const LOOKOUT := {
	PathDecision.THROUGH: Vector2(590, 566), PathDecision.AROUND: Vector2(396, 306), PathDecision.LANE: Vector2(566, 492),
}
## The herd comes into sight so many seconds after the player may walk again.
const BEFORE_SIGHT := 9.0
const FADE_SECONDS := 0.6
const RIVAL_DISTANCE := 72.0

## Two of the parts of a lane are carried here from where they lie: name, place, words,
## question, answer and what is said when it is done.
const LOADS: Dictionary[StringName, Dictionary] = {
	PathDecision.STONE: {
		"name": "The fallen wall", "place": Vector2(128, 524),
		"lines": ["A stretch of the orchard wall has come down. Good square stone, and enough of it for the feet of an arch."],
		"question": "Carry the stone to the bank? It will take a good while.", "yes": "Carry the stone",
		"done": "Eleven times with the barrow. The orchard keeper has watched, and has put a cup of water on the wall.",
	},
	PathDecision.STAKES: {
		"name": "The old cart", "place": Vector2(800, 784),
		"lines": ["Under the straw of this cart lie last year's stakes, a rope and a mallet with a split head."],
		"question": "Bring the stakes to the gate? It will take a good while.", "yes": "Bring the stakes",
		"done": "Forty stakes, four at a time. Your shoulders will remember each of them.",
	},
}
const CARRIED: Dictionary[StringName, String] = {
	PathDecision.STONE: "The stone for the arch is gone from here. Grass has begun on the bare place.",
	PathDecision.STAKES: "The cart is empty, but for straw.",
}
const WORK_SECONDS := 40.0

## Mushrooms come up in the field where the herd has slept. A rest brings new ones.
const SPORES := &"ghostcap_spores"
const SPORES_READY := &"herd_spores_ready"
const SPORES_PLACE := Vector2(560, 640)
const SPORES_LINES: PackedStringArray = ["Where they have slept, ghostcaps have come up in a ring as long as a body. You take a pinch of the spores along."]
const SPORES_FULL: PackedStringArray = ["Ghostcaps, in a ring as long as a body. Your satchel has no room for more spores."]

var _is_busy := false
var _shade: ColorRect
var _spores: Sprite2D


func setup() -> void:
	y_sort_enabled = true
	marks_in = FarmsLayout.AREA
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	_shade = ColorRect.new()
	_shade.color = Color(ExplorationWorld.HOLLOW_GROUND, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_shade)
	_spores = WorldArt.stand(self, FarmScenery.picture("spores"), FarmsLayout.at(SPORES_PLACE))
	session.rested.connect(func() -> void:
		if PathDecision.made(session.world_state) == PathDecision.THROUGH:
			session.world_state.set_fact(SPORES_READY, true)
	)
	session.world_state.changed.connect(func(_key: StringName) -> void: _show_spores())
	_show_spores()


## In the order of interact().
func mark_over(player_position: Vector2) -> Vector2:
	if _is_busy or not ExplorationWorld.is_at_farms(player_position):
		return NOBODY
	if _spores.visible and _is_near(player_position, SPORES_PLACE):
		return WorldArt.over(_spores)
	if _is_near(player_position, GATE):
		return WorldArt.over_height(FarmsLayout.at(GATE), MARK_HEIGHT)
	for part in LOADS:
		if _is_near(player_position, LOADS[part].place) and _is_load_known(part):
			return WorldArt.over_height(FarmsLayout.at(LOADS[part].place), MARK_HEIGHT)
	return NOBODY


## A load means something only to whoever has heard of the lane, and later only if it was carried.
func _is_load_known(part: StringName) -> bool:
	var facts := session.world_state
	return facts.get_fact(PathDecision.LANE_IDEA) and (facts.get_fact(part) or PathDecision.made(facts) == PathDecision.UNDECIDED)


func is_busy() -> bool:
	return _is_busy


func interact(player_position: Vector2) -> bool:
	if _is_busy:
		return true
	if not ExplorationWorld.is_at_farms(player_position):
		return false
	var goes := PathDecision.made(session.world_state)
	if _spores.visible and _is_near(player_position, SPORES_PLACE):
		_take_spores()
		return true
	if _is_near(player_position, GATE):
		if goes != PathDecision.UNDECIDED:
			dialogue.say("The old path", [DECIDED[goes]])
		elif PathDecision.is_open(session.world_state):
			_decide()
		else:
			dialogue.say(SPEAKER, GATE_LINES + PackedStringArray([what_is_missing(session.world_state)]))
		return true
	for part in LOADS:
		if _is_near(player_position, LOADS[part].place) and _is_load_known(part):
			if session.world_state.get_fact(part):
				dialogue.say(LOADS[part].name, [CARRIED[part]])
			else:
				_carry(part)
			return true
	return false


## One line about whoever has not been heard or seen yet.
static func what_is_missing(facts: WorldState) -> String:
	if not facts.get_fact(PathDecision.FARMER_HEARD):
		return NEEDS_FARMER
	if not facts.get_fact(PathDecision.KEEPER_HEARD):
		return NEEDS_KEEPER
	return NEEDS_WATER if facts.get_fact(PathDecision.HERD_SEEN) else NEEDS_HERD


func _decide() -> void:
	_is_busy = true
	var answers: Array[String] = [PathDecision.THROUGH, PathDecision.AROUND]
	var lines := EXPLANATION
	if PathDecision.has_lane_parts(session.world_state):
		answers.append(PathDecision.LANE)
		lines = EXPLANATION.slice(0, 3) + PackedStringArray([LANE_READY, EXPLANATION[3]])
	await dialogue.say(SPEAKER, lines)
	# What was proposed for an answer that is not among these, and which comes nearest.
	var remembered := Proposals.at_deciding(Proposals.PATH, answers, session.world_state)
	if not remembered.is_empty():
		await dialogue.say("", remembered)
	var options := PackedStringArray(answers.map(func(answer: String) -> String: return OPTIONS[answer]))
	options.append(LEAVE)
	var picked := await dialogue.choose(QUESTION, options)
	# The careful answer comes first, so that pressing on by habit decides nothing.
	if picked < answers.size():
		var goes := answers[picked]
		if await dialogue.choose(CONFIRM[goes][0], ["Not yet", CONFIRM[goes][1]]) == 1:
			await _carry_out(goes)
	_is_busy = false


## Days go by in the dark. Then it is evening, and the herd is on its way.
func _carry_out(goes: String) -> void:
	world.set_player_input_enabled(false)
	await _fade_to(1.0).finished
	PathDecision.make(session.world_state, goes)
	_go_on_to_a_dry_evening(DAYS[goes])
	session.clock.advance(maxf(0.0, HerdWalk.seconds_to_sight(goes) - BEFORE_SIGHT))
	world.place_player(FarmsLayout.at(LOOKOUT[goes]))
	world.player.face("left" if goes != PathDecision.AROUND else "up")
	session.save()
	await dialogue.say("", [WORK[goes]])
	world.set_player_input_enabled(false)
	await _fade_to(0.0).finished
	var familiar := WaterDecision.familiar_name(session.world_state)
	await dialogue.say(familiar, [PathDecision.familiar_line(goes, familiar)])
	# Corin has measured all of it, says his piece and goes.
	var beside := (world.player.position + Vector2(RIVAL_DISTANCE, 0)).snappedf(ExplorationWorld.PIXEL)
	var rival := WorldArt.person(self, "corin", beside, &"idle_left")
	await dialogue.say("Corin Vale", PathDecision.rival_lines(goes))
	rival.queue_free()


## So many evenings on, and further until it is one without rain.
func _go_on_to_a_dry_evening(evenings: int) -> void:
	var clock := session.clock
	clock.sleep_until(WorldClock.Part.EVENING)
	clock.day += evenings - 1
	var night := WorldClock.start_of(WorldClock.Part.NIGHT)
	for more in WorldClock.SHOWERS.size():
		if clock.shower().x >= night or clock.shower().y <= clock.seconds:
			return
		clock.day += 1


func _carry(part: StringName) -> void:
	_is_busy = true
	var load_here := LOADS[part]
	await dialogue.say(load_here.name, load_here.lines)
	if await dialogue.choose(load_here.question, ["Not now", load_here.yes]) == 1:
		world.set_player_input_enabled(false)
		await _fade_to(1.0).finished
		session.world_state.set_fact(part, true)
		session.clock.advance(WORK_SECONDS)
		session.save()
		await _fade_to(0.0).finished
		await dialogue.say("", [load_here.done])
	_is_busy = false


func _take_spores() -> void:
	if session.inventory.add_item(ContentCatalog.item(SPORES)) == 0:
		dialogue.say("Ghostcaps", SPORES_FULL)
		return
	session.world_state.set_fact(SPORES_READY, false)
	session.save()
	dialogue.say("Ghostcaps", SPORES_LINES)


func _show_spores() -> void:
	_spores.visible = (
		PathDecision.made(session.world_state) == PathDecision.THROUGH and bool(session.world_state.get_fact(SPORES_READY))
	)


func _is_near(player_position: Vector2, inside: Vector2) -> bool:
	return player_position.distance_to(FarmsLayout.at(inside)) <= REACH


func _fade_to(alpha: float) -> Tween:
	var fade := create_tween()
	fade.tween_property(_shade, "color:a", alpha, FADE_SECONDS)
	return fade
