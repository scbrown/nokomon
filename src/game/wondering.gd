class_name Wondering
extends RefCounted
## Three people of Brassleaf wonder what the familiar is becoming: one is afraid, one is
## curious, and one has seen something like it before and does not say where. Each says so
## once when it has learned a few things, and once more when it has learned everything. Only
## rules and words. Nobody knows an answer, and nobody names a creature to explain it.

const FACT := "wondered_%s"
const SOME := 3

const WORDS: Dictionary[StringName, Array] = {
	&"elder": [
		["Keep it on your side of the step, please. It came here with ears and a tail, like anything else. Now I look at it and ask myself whose they are."],
		["I know what walks past my door by its tracks. This morning I looked behind yours, and there was a little of everybody.", "I shut the door. Then I stood behind it and was ashamed. I did not open it again."],
	],
	&"child": [
		["Does it only learn things, or does it turn into them? I learned to whistle, and I am still me. I think."],
		["Is there anything left for it to learn? And when there is nothing left, is it all of them then, or somebody who was never there before?", "I asked at home. They said that supper was ready."],
	],
	&"porter": [
		["I saw one once that did not stop at one thing either. No, I will not say where. You would only go and look."],
		["The other one looked at me like that, too, in the end. As if I were the one who was not finished yet.", "You want to ask me where. I have promised not to say, and I would do it again."],
	],
}


## 0 before it has learned enough for anybody to notice, then 1, and 2 in the end.
static func stage_of(facts: WorldState) -> int:
	var learned := Familiar.new(facts).learned_count()
	if learned >= Familiar.MARKS.size():
		return 2
	return 1 if learned >= SOME else 0


## What this one has to say about it now, or nothing.
static func words_of(id: StringName, facts: WorldState) -> PackedStringArray:
	var stage := stage_of(facts)
	if not WORDS.has(id) or stage <= int(facts.get_fact(_fact(id), 0)):
		return []
	return PackedStringArray(WORDS[id][stage - 1])


## It has been said, and is not said again.
static func note(id: StringName, facts: WorldState) -> void:
	facts.set_fact(_fact(id), stage_of(facts))


static func _fact(id: StringName) -> StringName:
	return StringName(FACT % id)
