class_name Millinery
extends RefCounted
## What the milliner can make, from what, and how far they are with it. Only rules: no
## nodes, no input, no timers. The facts of a save are enough for all of it, and a save
## without them is one where nobody has met the milliner yet.

const MET := &"milliner_met"
## The ID of the piece on the table, or nothing.
const MAKING := &"milliner_making"
## The day on which the milliner began with it.
const SINCE_DAY := &"milliner_since_day"
const GATHERED := "gathered_%s"

## Piece -> what it is made of. The first is found in the world, once. `also` is something
## that the satchel holds anyway.
const PIECES: Dictionary[StringName, Dictionary] = {
	&"railway_spectacles": {"material": &"bottle_glass"},
	&"marigold_wreath": {"material": &"marsh_marigold"},
	&"moth_silk_ribbon": {"material": &"empty_cocoon", "also": &"ghostcap_spores", "count": 2},
	&"antler_badge": {"material": &"shed_antler", "also": &"copper_scrap", "count": 3},
}


static func is_gathered(session: GameSession, material: StringName) -> bool:
	return session.world_state.get_fact(StringName(GATHERED % material))


static func gather(session: GameSession, material: StringName) -> void:
	session.inventory.add_item(ContentCatalog.item(material))
	session.world_state.set_fact(StringName(GATHERED % material), true)
	session.save()


## Pieces whose material the player carries.
static func on_offer(session: GameSession) -> Array[StringName]:
	var pieces: Array[StringName] = []
	for piece in PIECES:
		if _has(session, PIECES[piece].material, 1):
			pieces.append(piece)
	return pieces


## The first piece whose material still waits in the world, or nothing.
static func next_to_find(session: GameSession) -> StringName:
	for piece in PIECES:
		if not is_gathered(session, PIECES[piece].material):
			return piece
	return &""


## Does the satchel hold what the piece needs besides its material?
static func has_the_rest(session: GameSession, piece: StringName) -> bool:
	return not PIECES[piece].has("also") or _has(session, PIECES[piece].also, PIECES[piece].count)


static func begin(session: GameSession, piece: StringName) -> void:
	session.inventory.remove_item(PIECES[piece].material)
	if PIECES[piece].has("also"):
		session.inventory.remove_item(PIECES[piece].also, PIECES[piece].count)
	session.world_state.set_fact(MAKING, String(piece))
	session.world_state.set_fact(SINCE_DAY, session.clock.day)
	session.save()


## The piece on the table, or nothing.
static func making(session: GameSession) -> StringName:
	var piece := StringName(str(session.world_state.get_fact(MAKING, "")))
	return piece if PIECES.has(piece) else &""


## A night has gone by.
static func is_ready(session: GameSession) -> bool:
	return not making(session).is_empty() and session.clock.day > int(session.world_state.get_fact(SINCE_DAY, 0))


## The finished piece goes into the satchel.
static func hand_over(session: GameSession) -> StringName:
	var piece := making(session)
	session.inventory.add_item(ContentCatalog.item(piece))
	session.world_state.set_fact(MAKING, "")
	session.save()
	return piece


static func _has(session: GameSession, item_id: StringName, count: int) -> bool:
	var entry := session.inventory.find_entry(item_id)
	return entry != null and entry.quantity >= count
