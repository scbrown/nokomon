class_name PlaceNotes
extends RefCounted
## What the player has seen of each habitat, in words for its place in the Field Journal,
## and nothing else: how it looked when they were last there, and what they noticed. Only
## rules: no nodes, no input, no timers. Two facts for each habitat keep it.

## Each of these is followed by the ID of a habitat.
const LOOK := "journal_place_"
## The IDs of the notes in the order in which they were made, with commas between them.
const NOTES := "journal_place_notes_"
## A page has room for so many of them. Older ones are kept, but not shown.
const SHOWN := 2

const TITLES: Dictionary[StringName, String] = {
	Habitats.POOL: "The pool", Habitats.FERNWOOD: "Fernwood", Habitats.FARMS: "The farms",
	Habitats.POND: "The ice pond", Habitats.ICEHOUSE: "The icehouse",
}
const LOOKS: Dictionary[StringName, Dictionary] = {
	Habitats.POOL: {
		"choked": "Snags lie in it, and the water is brown and still.",
		"opened": "Something came loose, and clear water stands there.",
		"free": "The water runs free, and is clear down to the ground.",
		"full": "The spring runs into it, as high as the reeds.",
		"dry": "Its bed is dry and has cracked into plates.",
	},
	Habitats.FERNWOOD: {
		"forest": "Ferns as high as a hat, and old paths between them.",
	},
	Habitats.FARMS: {
		"sown": "Barley to the bank, and the old path ends at a gate.",
		"through": "A wide path crosses the field, left alone.",
		"around": "Barley to the last corner, and cloth along the road.",
		"lane": "Two strips of barley, and a lane that nobody ploughs.",
	},
	Habitats.POND: {
		"pond": "Dark water from side to side, and very still reeds.",
	},
	Habitats.ICEHOUSE: {
		"cold": "So cold by the door that nothing grows there.",
		"fetched": "Water runs out under the door, and grass grows.",
	},
}
const WORDS: Dictionary[String, String] = {
	"finches": "Goldfinches peck on the path.",
	"frogs": "Frogs dive before a boot comes down.",
	"larks": "Larks run ahead of you, and go straight up.",
	"moorhen": "A moorhen hides something in the reeds.",
	"wagtails": "Wagtails drink what the ice has lost.",
	"thistles": "Goldfinches hang on the thistles in the bed.",
	"kingcups": "Kingcups stand at the edge, with wet feet.",
	"lilies": "The water lilies open by day.",
	"poppies": "Poppies grow where nobody ploughs.",
	"trampled": "The ground was trampled where you battled.",
	"sprouts": "Something green came up where you battled.",
	"flowers": "Foxgloves stand where it was once trampled.",
	"field_flowers": "Poppies stand where it was once trampled.",
	"wary": "After many battles they fled at one step.",
	"quiet": "After a day of battles nobody was about.",
	"back": "It was quiet once, and then all came back.",
	"visitor": "A friend came to see it in the evening.",
	"visited": "A friend left prints here in the evening.",
	"frost": "One morning frost lay on the doorstep.",
	"picked": "It missed what is in your satchel.",
}
## What nobody can find there any more once the place looks like this. It is kept, but the
## page does not speak of kingcups beside a bed that has cracked.
const OVER: Dictionary[String, Array] = {"dry": ["frogs", "kingcups"]}
## How everybody there is changes from day to day, so the latest of these counts.
const MOODS: Array[String] = ["wary", "quiet", "back"]


# --- Writing ------------------------------------------------------------------


## The player is there and sees how it is now.
static func note_look(session: GameSession, habitat: StringName) -> void:
	session.world_state.set_fact(StringName(LOOK + habitat), look_now(session, habitat))


## `note` is a key of WORDS. Whatever is new goes to the end, and so does a new mood.
static func note(session: GameSession, habitat: StringName, what: String) -> void:
	assert(WORDS.has(what))
	var known := notes(session, habitat)
	if what in MOODS:
		if _mood(known) == what or what == "back" and _mood(known).is_empty():
			return
		for mood in MOODS:
			known.erase(mood)
	elif known.has(what):
		return
	known.append(what)
	session.world_state.set_fact(StringName(NOTES + habitat), ",".join(known))


## A key of LOOKS for how it is now, whoever sees it.
static func look_now(session: GameSession, habitat: StringName) -> String:
	match habitat:
		Habitats.POOL:
			return ["choked", "opened", "free", "full", "dry"][Habitats.water(session)]
		Habitats.FARMS:
			var goes := PathDecision.made(session.world_state)
			return "sown" if goes == PathDecision.UNDECIDED else goes
		Habitats.ICEHOUSE:
			return "fetched" if Habitats.is_ice_fetched(session) and Habitats.has_settled(session, habitat) else "cold"
	return LOOKS[habitat].keys()[0]


# --- Reading ------------------------------------------------------------------


static func has_been(session: GameSession, habitat: StringName) -> bool:
	return LOOKS[habitat].has(str(session.world_state.get_fact(StringName(LOOK + habitat), "")))


static func has_been_anywhere(session: GameSession) -> bool:
	return Habitats.ALL.any(func(habitat: StringName) -> bool: return has_been(session, habitat))


## In the order in which they were made. What an older or a damaged save has there and
## nobody knows any more is left out.
static func notes(session: GameSession, habitat: StringName) -> PackedStringArray:
	var saved := str(session.world_state.get_fact(StringName(NOTES + habitat), ""))
	var result: PackedStringArray = []
	for what in saved.split(",", false):
		if WORDS.has(what):
			result.append(what)
	return result


## The words for the page: how it looked, and the latest that was noticed.
static func lines(session: GameSession, habitat: StringName) -> PackedStringArray:
	if not has_been(session, habitat):
		return []
	var look := str(session.world_state.get_fact(StringName(LOOK + habitat)))
	var result: PackedStringArray = [LOOKS[habitat][look]]
	var still_there := Array(notes(session, habitat)).filter(func(what: String) -> bool: return not what in OVER.get(look, []))
	for what: String in still_there.slice(-SHOWN):
		result.append(WORDS[what])
	return result


static func _mood(known: PackedStringArray) -> String:
	for what in known:
		if what in MOODS:
			return what
	return ""
