extends WorldFeature
## A burrow in the meadow by the town, pressed shut by two stones, and the
## Cindervole who lives there. The familiar cannot leave it alone. Whoever stands
## still can watch the vole dig until a stone stops it, and lift the stone away. When
## both are gone the familiar digs along, and has learned it for good.
##
## Nobody battles here. This Cindervole is not one of those in src/data/spawns/, so
## the lesson waits whoever has been befriended before.

## World fact: 0 to 2.
const STONES := &"burrow_stones_cleared"
const SPECIES := &"cindervole"

## The middle of the burrow. Every place below is counted from here.
const PLACE := Vector2(954, 705)
const PICTURE := Vector2(48, 32)
## The feet of each stone on the burrow, and where it lies afterwards.
const STONE_PLACES: Array[Vector2] = [Vector2(-27, 24), Vector2(36, 18)]
const STONES_ASIDE: Array[Vector2] = [Vector2(-93, 60), Vector2(99, 57)]
## The feet of the vole while it digs, and once the way is free.
const VOLE_DIGS := Vector2(6, -9)
const VOLE_RESTS := Vector2(66, -24)
## Beside the burrow, where the familiar sits or digs.
const FAMILIAR_PLACE := Vector2(-84, 12)
## Nobody walks over the mound.
const BASE := Rect2(-57, -24, 114, 45)

## The familiar runs ahead from here, and comes back when the player is farther off. The
## road through the town is just outside, so it does not leave whoever walks along there.
const NEAR := 200.0
const FAR := 260.0
const REACH := 105.0
const MARK := Vector2(0, -60)
## Where the words begin.
const BELOW := Vector2(0, 96)
## Seconds of quiet before the vole comes out.
const CALM_SECONDS := 0.8
## Seconds it digs until a stone stops it.
const WATCH_SECONDS := 3.0
## Seconds of standing still that a stone takes, and how far it rises meanwhile.
const LIFT_SECONDS := 2.0
const LIFT := 4
## Seconds in which both dig out the last of it.
const DIG_SECONDS := 2.4
const FADE_SPEED := 4.0

const LOOKED_AT: Array[PackedStringArray] = [
	["Two stones have rolled off a ballast cart and pressed a burrow shut.",
		"{name} puts its nose to the crack. Somebody wants to get in there. If you both stood still, they might come back."],
	["One stone is gone, and the earth under it is loose. {name} has put a paw on it.",
		"Somebody in the grass is waiting until it is quiet."],
]
const LIFTED: Array[PackedStringArray] = [
	["The stone rolls off into the grass. The Cindervole blinks at you, and goes straight back to its digging.",
		"{name} watches its paws. Left, right, left. Then it tries the same, and gets earth in its nose."],
	["The second stone is away. Now there is only earth left, and four paws are quicker than two."],
]
const LEARNED: PackedStringArray = [
	"The last earth falls in, and warm air comes up. The Cindervole is home again.",
	"{name} has learned to dig, for good. Whatever lies buried near your path, it will turn up by itself.",
	"Then it lifts its nose. The wind comes from the north, where an old stump stands among the trees.",
]
const AT_HOME: PackedStringArray = ["The Cindervole sits beside its door and lets you look. It does not run from you any more."]
const EMPTY: PackedStringArray = ["The burrow is swept clean. It goes down and to the north, farther than you can see."]

var _hole: Sprite2D
var _stones: Array[Sprite2D] = []
var _vole: VisibleCreature
var _vole_sign: CreatureSign
var _signs: Node2D
var _told := WorldWords.new()
## What the signs were drawn from. They are drawn anew only when it changes.
var _shown_signs := []
var _familiar: WorldFeature
var _calm := 0.0
var _watched := 0.0
## A stone has stopped the vole. It now looks at the player and does not run.
var _stuck := false
var _lifting := false
var _lifted := 0.0
var _dug := 0.0
## Seconds left to say that the player moved too soon.
var _broken_off := 0.0
## While something is being told, the key does nothing else.
var _busy := false


func setup() -> void:
	position = PLACE
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_familiar = world.get_node("Familiar")
	_hole = WorldArt.lay(self, null, -PICTURE * ExplorationWorld.PIXEL / 2)
	_hole.z_index = -1
	for index in STONE_PLACES.size():
		_stones.append(WorldArt.stand(self, WorldArt.generated("burrow_stone_%d" % index), Vector2.ZERO))
	_vole = VisibleCreature.new()
	var definition := ContentCatalog.creature(SPECIES)
	_vole.creature_name = definition.species_name
	_vole.creature_texture = definition.battle_texture
	# It has nobody to notice, so it never starts a battle.
	_vole.monitoring = false
	_vole.self_modulate.a = 0.0
	add_child(_vole)
	_vole_sign = CreatureSign.new()
	_vole_sign.position = Vector2(0, -60)
	_vole.add_child(_vole_sign)
	_signs = Node2D.new()
	_signs.z_index = 4
	_signs.draw.connect(_draw_signs)
	add_child(_signs)
	add_child(_told)
	_show_stage()


## Corin stands near it once the water is decided. Whoever is nearer gets the key.
func mark_over(player_position: Vector2) -> Vector2:
	var away := player_position.distance_to(PLACE)
	if away > REACH or world.get_node("Rival").is_nearer(player_position, away):
		return NOBODY
	return PLACE + MARK


func interact(player_position: Vector2) -> bool:
	if mark_over(player_position) == NOBODY:
		return false
	if _busy or _is_digging_out():
		return true
	if session.familiar.digs():
		_tell("The burrow", EMPTY if _vole_has_left() else AT_HOME)
	elif _stuck:
		_lifting = true
		_lifted = 0.0
	else:
		_tell("The burrow", LOOKED_AT[_cleared()])
	return true


func blocks(position_value: Vector2) -> bool:
	return BASE.has_point(position_value - PLACE)


func _physics_process(delta: float) -> void:
	var player := world.player
	if player.input_enabled and not session.familiar.digs():
		var away := player.position.distance_to(PLACE)
		if away < NEAR:
			_learn_along(delta)
		elif away > FAR:
			_leave_alone()
	_fade_vole(delta)
	_show_signs()


func _learn_along(delta: float) -> void:
	_broken_off = maxf(_broken_off - delta, 0.0)
	if _is_digging_out():
		_dig_out(delta)
		return
	# The first time it only looks on. The second time it tries.
	var tries := _cleared() > 0 and _watched > 0.0 and not _stuck
	_familiar.send_to(self, PLACE + FAMILIAR_PLACE, "dig_right" if tries else "idle_right")
	if _lifting:
		_lift(delta)
	elif not _stuck:
		_watch(delta)


## The vole comes when it is quiet, and is gone at the first step.
func _watch(delta: float) -> void:
	if world.player.velocity != Vector2.ZERO:
		if _watched > 0.0:
			_broken_off = 2.0
		_calm = 0.0
		_watched = 0.0
		return
	_calm += delta
	if _calm < CALM_SECONDS:
		return
	_watched += delta
	if _watched >= WATCH_SECONDS:
		_stuck = true
		session.journal.note_seen(SPECIES, "town")
		session.journal.note_watched(SPECIES)


## A stone comes up only while the player stands still.
func _lift(delta: float) -> void:
	var stone := _stones[_cleared()]
	var height := stone.texture.get_height()
	if world.player.velocity != Vector2.ZERO:
		_lifting = false
		stone.offset.y = -height
		return
	_lifted += delta
	stone.offset.y = -height - roundi(LIFT * _lifted / LIFT_SECONDS)
	if _lifted < LIFT_SECONDS:
		return
	stone.offset.y = -height
	_lifting = false
	_stuck = false
	_watched = 0.0
	_calm = 0.0
	var index := _cleared()
	session.world_state.set_fact(STONES, index + 1)
	session.save()
	create_tween().tween_property(stone, "position", STONES_ASIDE[index], 0.5).set_ease(Tween.EASE_OUT)
	_tell("The burrow", LIFTED[index])


func _is_digging_out() -> bool:
	return _cleared() == STONE_PLACES.size() and not session.familiar.digs()


func _dig_out(delta: float) -> void:
	_familiar.send_to(self, PLACE + FAMILIAR_PLACE, "dig_right")
	if not _familiar.is_there(self):
		return
	_dug += delta
	if _dug < DIG_SECONDS:
		return
	session.world_state.set_fact(Familiar.BURROW_FACT, true)
	session.save()
	_familiar.call_back(self)
	_show_stage()
	_tell(session.familiar.called(), LEARNED)


func _leave_alone() -> void:
	_familiar.call_back(self)
	_calm = 0.0
	_watched = 0.0
	_dug = 0.0
	_stuck = false
	_lifting = false
	_broken_off = 0.0


func _tell(speaker: String, lines: PackedStringArray) -> void:
	_busy = true
	await dialogue.say(speaker, Array(lines).map(func(line: String) -> String:
		return line.replace("{name}", session.familiar.called())
	))
	_busy = false


func _cleared() -> int:
	return clampi(session.world_state.get_fact(STONES, 0), 0, STONE_PLACES.size())


## Once the den is open, that is where it sleeps.
func _vole_has_left() -> bool:
	return session.world_state.get_fact(&"den_found")


func _show_stage() -> void:
	var is_open := session.familiar.digs()
	_hole.texture = WorldArt.generated("burrow_open" if is_open else "burrow_shut")
	for index in _stones.size():
		_stones[index].position = STONES_ASIDE[index] if index < _cleared() else STONE_PLACES[index]
	_vole.position = (VOLE_RESTS if is_open else VOLE_DIGS) - Vector2(0, VisibleCreature.GROUND)


func _is_vole_here() -> bool:
	if session.familiar.digs():
		return not _vole_has_left()
	return _watched > 0.0 or _stuck or _is_digging_out()


func _vole_digs() -> bool:
	return _is_digging_out() or (_watched > 0.0 and not _stuck)


func _fade_vole(delta: float) -> void:
	_vole.self_modulate.a = move_toward(_vole.self_modulate.a, float(_is_vole_here()), FADE_SPEED * delta)
	_vole.visible = _vole.self_modulate.a > 0.0
	# It throws itself from side to side while it digs, and looks at the player when it
	# needs somebody.
	var seconds := _watched + _dug
	var beat := int(seconds / 0.15) % 2 if _vole_digs() else 0
	var looks_right := world.player.position.x > PLACE.x
	_vole._pose(beat == 1 if _vole_digs() else looks_right, Vector2i(0, beat), 0)
	_vole_sign.show_state(CreatureBehavior.State.WAIT if _stuck and not _lifting else CreatureBehavior.State.WANDER, 0.0)


func _show_signs() -> void:
	_told.keep(_words(), PLACE + BELOW)
	var signs := [_vole_digs() and _vole.visible, _familiar.is_there(self), _cleared(), _watched + _dug]
	if signs != _shown_signs:
		_shown_signs = signs
		_signs.queue_redraw()


func _draw_signs() -> void:
	if _vole_digs() and _vole.visible:
		WorldArt.draw_clods(_signs, VOLE_DIGS + Vector2(15, -6), 1.0, _watched + _dug)
		if _familiar.is_there(self) and _cleared() > 0:
			WorldArt.draw_clods(_signs, FAMILIAR_PLACE + Vector2(6, -3), -1.0, _watched + _dug)


func _words() -> String:
	if session.familiar.digs():
		return ""
	if _lifting:
		return "Stand still. The stone comes up slowly" + _dots(_lifted)
	if _broken_off > 0.0:
		return "It slips into the grass. Stand still and it will come back."
	if _watched > 0.0 and not _stuck:
		return "Keep still" + _dots(_watched)
	if _stuck and not _busy:
		return "It cannot move the stone. It looks at you."
	return ""


func _dots(seconds: float) -> String:
	return ".".repeat(1 + int(seconds * 2.0) % 3)
