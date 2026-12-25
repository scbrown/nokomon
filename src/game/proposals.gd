class_name Proposals
extends RefCounted
## Before each of the three decisions the groups of Remembrance speak for an answer of their
## own: one person of each group who stands there already, in two or three short lines, with
## what they want, what it costs and who pays. Only rules and words: no nodes, no input.
## features/remembrance.gd lets them say it, the journal keeps what was heard under its
## question until it is decided, and afterwards each of them says what they had asked for.
##
## Nobody has to be asked, and nobody is praised: no answer here is the right one. A stance
## that has no answer of its own says, when the player decides, which answer comes nearest.

## What a community may want, as the vision names it.
const STANCES: Array[String] = ["preservation", "adaptation", "relocation", "management", "exploitation", "control"]

const WATER := &"water"
const PATH := &"path"
const HOLLOW := &"hollow"
## The decisions in the order of the story.
const DECISIONS: Array[StringName] = [WATER, PATH, HOLLOW]
const QUESTIONS: Dictionary[StringName, String] = {
	WATER: "Where should the water go?",
	PATH: "What becomes of the old path?",
	HOLLOW: "What becomes of the caps in the Hollow?",
}
## The groups of Remembrance in fewer words, for a line of the journal.
const SHORT: Dictionary[StringName, String] = {
	&"farms": "The farms", &"path": "The orchard", &"town": "Brassleaf", &"fernwood": "Fernwood",
}
## Followed by the decision, an underscore and the group: it has been heard.
const HEARD := "proposal_heard_"
## The day on which this one last said what they had asked for, so that it is said once a day,
## also when the game was closed in between.
const AFTER_SAID := "proposal_after_said_"
## Followed by the decision: what that person said when the player decided.
const REMEMBERED := "You remember %s: \"%s\""

## By decision and group. `answer` is the answer of its own; without one, `nearest` names
## those that come nearest, the first one offered counts, and `nearest_words` says why.
## `page` is what the journal keeps, and `after` what they say once it is decided.
const ALL: Dictionary[StringName, Dictionary] = {
	WATER: {
		&"farms": {
			"who": &"farmhand", "stance": "relocation", "nearest": [WaterDecision.TOWN],
			"words": [
				"We at the farms would send the water to the town, and first carry what lives in the pool to the ice pond, in pails, before it dries.",
				"We would pay with our evenings. The newts would pay with the only home they ever knew, and some of them will not like the new one.",
			],
			"nearest_words": {WaterDecision.TOWN: "Of the two, the town comes nearest. The carrying would still be ours to do."},
			"page": "The newts to the ice pond first.",
			"after": {
				WaterDecision.TOWN: "We said carry them first. Whoever carries the last of them now does it after the water, not before.",
				WaterDecision.POOL: "We said carry them, and give the town the water. Nobody had to carry anything in the end but the town its buckets.",
			},
		},
		&"path": {
			"who": &"orchardist", "stance": "adaptation", "nearest": [WaterDecision.POOL],
			"words": [
				"We in the orchard would rather everybody learned to need less: mulch on the beds, washing water for the beans, a cistern under every roof.",
				"Everybody pays a little, every day, and nobody is thanked for it. That is the hard part.",
			],
			"nearest_words": {WaterDecision.POOL: "Of the two, the pool comes nearest. Then the town has to learn to need less, and that is what we meant."},
			"page": "Everybody learns to need less.",
			"after": {
				WaterDecision.TOWN: "We said everybody should learn to need less. Nobody has had to, so nobody has.",
				WaterDecision.POOL: "We said everybody should learn to need less. Brassleaf is learning it, and not gladly.",
			},
		},
		&"town": {
			"who": &"porter", "stance": "exploitation", "answer": WaterDecision.TOWN,
			"words": [
				"We of Brassleaf want all of the spring, and the most made of it: the wheel day and night, and flour down the line to wake the train.",
				"It costs the pool, and what lives there pays for it. We do not pretend otherwise.",
			],
			"page": "All of it, for wheel and train.",
			"after": {
				WaterDecision.TOWN: "We asked for the wheel and the train. The wheel we got. The train is still cold, but it is talked about.",
				WaterDecision.POOL: "We asked for the wheel and the train, and the pool has the water. We carry buckets, and say less about trains.",
			},
		},
		&"fernwood": {
			"who": &"milliner", "stance": "preservation", "answer": WaterDecision.POOL,
			"words": [
				"We in Fernwood want the water back where it ran before anybody built a mill: the pool, the reeds, the newts, all of it as it was.",
				"The town pays: the wheel stands, and somebody carries buckets up from the river. We know whose arms those are.",
			],
			"page": "Back to the pool, as it was.",
			"after": {
				WaterDecision.TOWN: "We asked for the pool as it was. It is a bed of cracked mud now, and we have stopped walking that way.",
				WaterDecision.POOL: "We asked for the pool as it was, and it is. The town pays for it every morning, two buckets at a time.",
			},
		},
	},
	PATH: {
		&"farms": {
			"who": &"farmer", "stance": "control", "nearest": [PathDecision.AROUND],
			"words": [
				"We want the barley safe: a fence along the bank, a bell at the gate, and somebody on watch at dusk to turn them before they reach the field.",
				"We would take turns, every night, all of us. The herd pays with the long way round, and not all of the young arrive.",
			],
			"nearest_words": {PathDecision.AROUND: "Of these, leading them around comes nearest. The bell and the watch would have been ours to keep."},
			"page": "A fence, a bell, a watch at dusk.",
			"after": {
				PathDecision.THROUGH: "We asked for a fence and a watch, to keep the field. There is no field to keep now.",
				PathDecision.AROUND: "We asked for a fence and a watch. Cloth on stakes does the same, and nobody has to stay up for it.",
				PathDecision.LANE: "We asked for a fence and a watch. Now there is a rope on both sides of a lane, and that is a fence, of a sort.",
			},
		},
		&"path": {
			"who": &"orchardist", "stance": "preservation", "answer": PathDecision.THROUGH,
			"words": [
				"We who care for the old path want it open, all the way, as it was before anybody sowed on it.",
				"The farm pays with its field, and the town with dearer bread. We know that. The path was here first.",
			],
			"page": "Open it, all of it, as it was.",
			"after": {
				PathDecision.THROUGH: "We asked for the path as it was. It is, and the bread in Brassleaf is dearer for it.",
				PathDecision.AROUND: "We asked for the path as it was. It is behind a hedge now, and the hedge is growing.",
				PathDecision.LANE: "We asked for all of the path, and got a lane of it, and gave three trees for it. We are still thinking about that.",
			},
		},
		&"town": {
			"who": &"elder", "stance": "management", "nearest": [PathDecision.LANE, PathDecision.AROUND],
			"words": [
				"We in Brassleaf would keep a book: so many nights in the year the path is open, the rest it is barley, and somebody notes who comes and when.",
				"Everybody pays a little. The farm loses a strip, the herd its free way, and the town keeps an eye on the bread.",
			],
			"nearest_words": {
				PathDecision.LANE: "Of these, the lane comes nearest: a strip for each, and somebody to watch it.",
				PathDecision.AROUND: "Of these, leading them around comes nearest: the field kept, and the herd on a way that somebody can follow.",
			},
			"page": "A book of nights, some for each.",
			"after": {
				PathDecision.THROUGH: "We asked for some nights each. The herd has all of them now, and the bread is dearer.",
				PathDecision.AROUND: "We asked for some nights each. The herd has none of them, and the bread is cheap.",
				PathDecision.LANE: "We asked for a book of nights, and got a lane. Nobody keeps the book. Somebody should.",
			},
		},
	},
	HOLLOW: {
		&"farms": {
			"who": &"farmer", "stance": "exploitation", "answer": HollowDecision.LIGHT,
			"words": [
				"We at the farms would hang the lanterns and pick every ring, and dry caps for every lamp in the valley, ours too, and for the winter.",
				"The moth pays, and the small ones asleep under the caps. A winter with light in it is worth a good deal out here.",
			],
			"page": "Lanterns, and every ring picked.",
			"after": {
				HollowDecision.LIGHT: "We asked for caps for every lamp. We have them, and the Hollow has lanterns instead of a moth.",
				HollowDecision.LEFT: "We asked for caps for the winter. The gatherer came to us instead, and is good with a scythe.",
				HollowDecision.SLEEP: "We asked for every ring. Half a basket goes to the clinic first, and we burn tallow.",
			},
		},
		&"path": {
			"who": &"orchardist", "stance": "relocation", "answer": HollowDecision.LEFT,
			"words": [
				"We out here would make room for the gatherer: work in the orchard and at the harvest, and a bed. The Hollow would stay to the moth.",
				"The gatherer pays, with the work of a whole life, and the town with tallow in its lamps.",
			],
			"page": "Room here for the gatherer.",
			"after": {
				HollowDecision.LIGHT: "We had made room for the gatherer. It was not needed, and the bed is still made.",
				HollowDecision.LEFT: "We asked for room for the gatherer, and made it. Good hands, and they still look east every evening.",
				HollowDecision.SLEEP: "We had made room for the gatherer. Half a basket keeps them in Brassleaf, and we are glad of it.",
			},
		},
		&"town": {
			"who": &"porter", "stance": "control", "nearest": [HollowDecision.LIGHT],
			"words": [
				"We at the station would keep a register of who goes into the Hollow, and when, and never alone, with a bell on the first root.",
				"We would pay with our time on watch, the gatherer with being watched, and the moth with never being left alone either.",
			],
			"nearest_words": {HollowDecision.LIGHT: "Of these, the lanterns come nearest. A light that keeps it back is a fence, of a sort."},
			"page": "A register of who goes in.",
			"after": {
				HollowDecision.LIGHT: "We asked for a bell and a register. The lanterns do it without us, and nobody signs anything.",
				HollowDecision.LEFT: "We asked for a register of who goes in. Nobody goes in now, so the page is empty.",
				HollowDecision.SLEEP: "We asked for a register of who goes in. The sign on the root is the register now, and it is kept or it is not.",
			},
		},
		&"fernwood": {
			"who": &"doctor", "stance": "management", "answer": HollowDecision.SLEEP,
			"words": [
				"We at the clinic would pick by the moth's sleep: only while its crown is down, only half of each ring, and the clinic first.",
				"Somebody has to keep the sign, again and again. Everybody gets less than they want, and the gatherer pays most, going in at odd hours.",
			],
			"page": "Pick by its sleep, clinic first.",
			"after": {
				HollowDecision.LIGHT: "We asked to pick by its sleep. There is no sleep to pick by now, only lanterns.",
				HollowDecision.LEFT: "We asked for half a basket. There is none, and the nests smell of tallow.",
				HollowDecision.SLEEP: "We asked to pick by its sleep. It works, as long as somebody keeps the sign.",
			},
		},
	},
}


## The answer that was given, or "".
static func made(decision: StringName, facts: WorldState) -> String:
	match decision:
		WATER:
			return WaterDecision.made(facts)
		PATH:
			return PathDecision.made(facts)
		HOLLOW:
			return HollowDecision.made(facts)
	assert(false, "Nobody knows the decision '%s'" % decision)
	return ""


## People speak of it once it is something to speak of, and until it is decided. Nobody at the
## farms talks of the path while nobody knows where the water goes.
static func is_spoken_of(decision: StringName, facts: WorldState) -> bool:
	if not made(decision, facts).is_empty():
		return false
	match decision:
		PATH:
			return WaterDecision.made(facts) != WaterDecision.UNDECIDED
		HOLLOW:
			return HollowDecision.has_begun(facts)
	return true


static func is_heard(decision: StringName, group: StringName, facts: WorldState) -> bool:
	var heard: Variant = facts.get_fact(_heard(decision, group))
	return heard is bool and heard


## The groups that speak of this decision, and whose proposal this one is.
static func groups_of(who: StringName, decision: StringName) -> Array[StringName]:
	var groups: Array[StringName] = []
	for group: StringName in ALL[decision]:
		if ALL[decision][group].who == who:
			groups.append(group)
	return groups


## What this one says now: a proposal not heard yet for each decision that is spoken of, and
## unless `with_after` is false, for each decided one what they had asked for. Ask only when it
## is said, then it is heard.
static func words_of(who: StringName, facts: WorldState, with_after := true) -> PackedStringArray:
	var words: PackedStringArray = []
	for decision in DECISIONS:
		var answer := made(decision, facts)
		for group in groups_of(who, decision):
			var proposal: Dictionary = ALL[decision][group]
			if not answer.is_empty():
				if with_after:
					words.append(proposal.after[answer])
			elif is_spoken_of(decision, facts) and not is_heard(decision, group, facts):
				words.append_array(proposal.words)
	return words


## Call this once words_of() has been said.
static func note_said(who: StringName, facts: WorldState) -> void:
	for decision in DECISIONS:
		if is_spoken_of(decision, facts):
			for group in groups_of(who, decision):
				facts.set_fact(_heard(decision, group), true)


## Whether this one has a proposal to make now that was not heard yet.
static func has_new(who: StringName, facts: WorldState) -> bool:
	for decision in DECISIONS:
		if is_spoken_of(decision, facts):
			for group in groups_of(who, decision):
				if not is_heard(decision, group, facts):
					return true
	return false


## For the journal: what was heard of an open question, by group, in the order of the groups of
## Remembrance. Once it is decided there is nothing left under it.
static func pages(decision: StringName, facts: WorldState) -> PackedStringArray:
	var lines: PackedStringArray = []
	if not is_spoken_of(decision, facts):
		return lines
	for group: StringName in Remembrance.GROUPS:
		if ALL[decision].has(group) and is_heard(decision, group, facts):
			var proposal: Dictionary = ALL[decision][group]
			lines.append("%s: \"%s\"" % [SHORT[group], proposal.page])
	return lines


## The open questions that something was heard about.
static func open_questions(facts: WorldState) -> Array[StringName]:
	return DECISIONS.filter(func(decision: StringName) -> bool: return not pages(decision, facts).is_empty())


static func has_heard_any(facts: WorldState) -> bool:
	return not open_questions(facts).is_empty()


## When the player decides: for each heard proposal without an answer of its own, which of
## `offered` comes nearest, in the words of whoever proposed it.
static func at_deciding(decision: StringName, offered: Array[String], facts: WorldState) -> PackedStringArray:
	var lines: PackedStringArray = []
	for group: StringName in ALL[decision]:
		var proposal: Dictionary = ALL[decision][group]
		if proposal.has("answer") or not is_heard(decision, group, facts):
			continue
		for answer: String in proposal.nearest:
			if answer in offered:
				lines.append(REMEMBERED % [Remembrance.NAMES[proposal.who].to_lower(), proposal.nearest_words[answer]])
				break
	return lines


static func _heard(decision: StringName, group: StringName) -> StringName:
	return StringName("%s%s_%s" % [HEARD, decision, group])


static func after_said(who: StringName) -> StringName:
	return StringName(AFTER_SAID + who)
