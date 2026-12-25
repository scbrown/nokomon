class_name OldTalk
extends RefCounted
## What the very old ones show the familiar, and what the player makes of it. They have no
## sentences: a talk is a few pictures and a plain word. Only rules: no nodes, no input.
##
## Everything they show is about this world as the player has made it, and nobody praises
## or blames. Antlermoth asks something and keeps the answer. Hodmadross has a line in its
## shell for every year, and one of them is like the player's own answer on the old path.
## Drovewyrm shows a row, and when and where somebody has to go ahead of it: see RowWalk.

const ANTLERMOTH := &"antlermoth"
const HODMADROSS := &"hodmadross"
const DROVEWYRM := &"drovewyrm"
const ALL: Array[StringName] = [ANTLERMOTH, HODMADROSS, DROVEWYRM]

## Followed by the ID of one of them: the pictures of the latest talk, with commas between.
const HEARD := "old_heard_"
## What the player has answered to Antlermoth: one of ANSWERS.
const ANSWER := &"old_answer"
const ANSWERS: Array[String] = ["people", "creatures", "both", "nobody"]
## The answer on the old path whose line in the shell was found.
const LINE_FOUND := &"old_line_found"

const PICTURES: Array[StringName] = [
	&"water_town", &"water_pool", &"water_both", &"crown", &"snow", &"empty", &"silence",
	&"person", &"paw", &"both", &"nobody", &"line_lake", &"line_hooves", &"line_walls",
	&"line_barley", &"line_open", &"leaf", &"sun_low", &"stones", &"ahead", &"row_many",
	&"row_few", &"row_none", &"wave",
]
## The first one says nothing yet and changes nothing.
const REPLIES: Array[StringName] = [&"silence", &"person", &"paw", &"both", &"nobody"]
## From the oldest year to the newest that is closed.
const YEARS: Array[StringName] = [&"line_lake", &"line_hooves", &"line_walls", &"line_barley"]
const LINE_OF: Dictionary[String, StringName] = {
	PathDecision.AROUND: &"line_lake", PathDecision.THROUGH: &"line_hooves", PathDecision.LANE: &"line_walls",
}
## For the journal, once the line was found.
const LATER: Dictionary[String, String] = {
	PathDecision.AROUND: "A lake lay there once, and they went around it. When it had gone they came back.",
	PathDecision.THROUGH: "It was theirs once before. Then walls came, then barley, and then they stood there again.",
	PathDecision.LANE: "Two walls stood there once, and both went between them. Then came barley, over walls and all.",
}

const _NOT_HEARD := "Nobody has listened to this one yet."
const _ASKED := "It has asked something, and it can wait."
## The lanterns drove it away while its question was open. The talk is closed for good.
const UNANSWERED := "It asked something. Nobody answered, and it is gone."
## The lanterns came before anybody had listened to it.
const _GONE_UNHEARD := "It went into the dark past the spring, and showed nobody anything."
## The lanterns came before it asked anything.
const _GONE := "It showed where the water could go. Then it went into the dark past the spring."
const _ANSWERED: Dictionary[String, String] = {
	"people": "Who shall be there after it? You showed it people.",
	"creatures": "Who shall be there after it? You showed it creatures.",
	"both": "Who shall be there after it? You showed it both of them, side by side.",
	"nobody": "Who shall be there after it? You showed it the spring, and nobody.",
}


# --- What they show -----------------------------------------------------------


static func pictures(who: StringName, session: GameSession) -> Array[StringName]:
	var facts := session.world_state
	match who:
		ANTLERMOTH:
			var water: StringName = {
				WaterDecision.TOWN: &"water_town", WaterDecision.POOL: &"water_pool",
			}.get(WaterDecision.made(facts), &"water_both")
			if water == &"water_both":
				return [water, &"crown"]
			var answered := answer(facts)
			if not answered.is_empty():
				return [water, &"snow", REPLIES[ANSWERS.find(answered) + 1]]
			return [water, &"crown", &"snow", &"empty"]
		HODMADROSS:
			return YEARS + ([&"line_open"] as Array[StringName])
		DROVEWYRM:
			if not is_friend(who, facts):
				return [&"ahead", &"wave", &"silence"]
			return [&"leaf", &"stones", &"sun_low", &"ahead", RowWalk.picture(session)]
	return []


static func word(who: StringName, session: GameSession) -> String:
	var facts := session.world_state
	match who:
		ANTLERMOTH:
			if WaterDecision.made(facts) == WaterDecision.UNDECIDED:
				return "Wait."
			return "After?" if answer(facts).is_empty() else "Kept."
		HODMADROSS:
			return "Often." if PathDecision.made(facts) == PathDecision.UNDECIDED else "Again."
	return "Ahead." if is_friend(who, facts) else "Last."


## What the player may show it in return, or nothing. The first of them changes nothing.
static func replies(who: StringName, facts: WorldState) -> Array[StringName]:
	if who == ANTLERMOTH and WaterDecision.made(facts) != WaterDecision.UNDECIDED and answer(facts).is_empty() and not is_gone(facts):
		return REPLIES
	if who == HODMADROSS and PathDecision.made(facts) != PathDecision.UNDECIDED and not is_line_found(facts):
		return ([&"silence"] as Array[StringName]) + YEARS
	return []


# --- What the player answers --------------------------------------------------


## For good. `reply` is one of REPLIES.
static func keep_answer(facts: WorldState, reply: StringName) -> void:
	assert(answer(facts).is_empty() and REPLIES.find(reply) > 0)
	facts.set_fact(ANSWER, ANSWERS[REPLIES.find(reply) - 1])


## It has asked who shall be there after it, and nobody has answered yet. Only after the water
## is given away does it ask, and then it shows the empty place.
static func is_asked(facts: WorldState) -> bool:
	return answer(facts).is_empty() and not is_gone(facts) and was_asked(facts)


static func was_asked(facts: WorldState) -> bool:
	return &"empty" in heard(ANTLERMOTH, facts)


## The lanterns at the caps drove Antlermoth away for good: nobody can answer it any more.
static func is_gone(facts: WorldState) -> bool:
	return not HollowDecision.is_guardian_there(facts)


## One of ANSWERS, or nothing. So is anything else in a damaged save.
static func answer(facts: WorldState) -> String:
	var kept := str(facts.get_fact(ANSWER, ""))
	return kept if kept in ANSWERS else ""


## True if this year was like the player's own answer.
static func find_line(facts: WorldState, year: StringName) -> bool:
	var goes := PathDecision.made(facts)
	if LINE_OF.get(goes, &"") != year:
		return false
	facts.set_fact(LINE_FOUND, goes)
	return true


static func is_line_found(facts: WorldState) -> bool:
	var goes := PathDecision.made(facts)
	return goes != PathDecision.UNDECIDED and str(facts.get_fact(LINE_FOUND, "")) == goes


## That year, the one that came after it, and the one that nobody has closed yet.
static func years_after(year: StringName) -> Array[StringName]:
	return [year, YEARS[YEARS.find(year) + 1], &"line_open"]


# --- What is remembered -------------------------------------------------------


static func note_heard(who: StringName, facts: WorldState, shown: Array[StringName]) -> void:
	facts.set_fact(StringName(HEARD + who), ",".join(shown))


## The pictures of the latest talk with it. What nobody knows any more is left out.
static func heard(who: StringName, facts: WorldState) -> Array[StringName]:
	var result: Array[StringName] = []
	for id in str(facts.get_fact(StringName(HEARD + who), "")).split(",", false):
		if StringName(id) in PICTURES:
			result.append(StringName(id))
	return result


## Whether its page in the journal has its name, or only a question mark.
static func is_known(who: StringName, facts: WorldState) -> bool:
	return not heard(who, facts).is_empty() or (who == ANTLERMOTH and is_gone(facts))


static func has_heard_any(facts: WorldState) -> bool:
	return ALL.any(func(who: StringName) -> bool: return not heard(who, facts).is_empty())


## Whether the player has put it together. Until then the page has only pencil.
static func is_understood(who: StringName, facts: WorldState) -> bool:
	match who:
		ANTLERMOTH:
			# An answer, or a talk that nobody can have any more: either is for good.
			return not answer(facts).is_empty() or is_gone(facts)
		HODMADROSS:
			return is_line_found(facts)
	return bool(facts.get_fact(RowWalk.WALKED))


## For the journal. It never tells what a talk means before the player has shown that they know.
static func line(who: StringName, facts: WorldState) -> String:
	# Gone before anybody answered it: closed for good, heard or not. Nothing sends anybody to it.
	if who == ANTLERMOTH and is_gone(facts) and answer(facts).is_empty():
		if was_asked(facts):
			return UNANSWERED
		return _GONE_UNHEARD if heard(who, facts).is_empty() else _GONE
	if heard(who, facts).is_empty():
		return _NOT_HEARD
	match who:
		ANTLERMOTH:
			if not answer(facts).is_empty():
				return _ANSWERED[answer(facts)]
			return "It has shown where the water could go." if WaterDecision.made(facts) == WaterDecision.UNDECIDED else _ASKED
		HODMADROSS:
			if is_understood(who, facts):
				return LATER[PathDecision.made(facts)]
			if PathDecision.made(facts) == PathDecision.UNDECIDED:
				return "One line for each time, and the newest is still open."
			return "One line for each time. One of them is like yours."
	if is_understood(who, facts):
		return "You went ahead with the sun behind you, and waited until the last one was there."
	return "It has shown a place, a time of day, and somebody who goes ahead." if is_friend(who, facts) else "It has shown somebody who goes ahead, and waits."


static func is_friend(who: StringName, facts: WorldState) -> bool:
	return bool(facts.get_fact(StringName("befriended_" + who)))
