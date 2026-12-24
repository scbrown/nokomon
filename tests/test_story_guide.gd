extends SceneTree
## Every step of the guide, from a party and facts alone: no scene, no nodes.

var failures := 0


func _init() -> void:
	var guide := StoryGuide
	var alone := _party(1)
	var two := _party(2)
	var tired := _party(2)
	tired[0].current_hp = 0
	var named := {&"familiar_name": "Soot"}
	var pool_done := _with(named, {&"brackenewt_joined": true})
	var glowing := _with(pool_done, {&"adaptation_glow": true})
	var past_rival := _with(glowing, {&"rival_beaten": true})
	var calm := _with(past_rival, {&"guardian_calmed": true})

	# The route in its order.
	_expect_step("a new game", alone, {}, guide.MEET_FAMILIAR)
	_expect_step("the familiar has a name", alone, named, guide.FIRST_FRIEND)
	_expect_step("a friend, but one is tired", tired, named, guide.TWO_FIT)
	_expect_step("two are fit", two, named, guide.POOL)
	_expect_step("the pool runs free", two, pool_done, guide.LESSON)
	_expect_step("the familiar glows", two, glowing, guide.RIVAL)
	_expect_step("the rival is beaten", two, past_rival, guide.HOLLOW)
	_expect_step("the guardian is calm", two, calm, guide.SLUICE)
	var digging := {&"adaptation_burrow": true}
	var both := digging.merged({&"den_found": true})
	var been_there := both.merged({&"farms_found": true})
	var all_found := been_there.duplicate()
	for fact in FarmsLayout.LANDMARKS:
		all_found[fact] = true
	for goes_to: String in ["town", "pool"]:
		var decided := _with(calm, {&"water_goes_to": goes_to})
		_expect_step("the water goes to the " + goes_to, two, decided, guide.BURROW)
		_expect_step("and the familiar digs", two, _with(decided, digging), guide.TUNNEL)
		_expect_step("and the den is found", two, _with(decided, both), guide.FARMS)
		_expect_step("and the farms are found", two, _with(decided, been_there), guide.LANDMARKS)
		_expect_step("and all that is there", two, _with(decided, all_found), guide.FREE_PLAY)

	# The burrow is no part of the story: it comes up early only for who began there.
	var begun := {&"burrow_stones_cleared": 1}
	_expect_step("one stone is gone", two, _with(glowing, begun), guide.BURROW)
	_expect_step("it learned to dig", two, _with(glowing, begun.merged({&"burrow_stones_cleared": 2, &"adaptation_burrow": true}, true)), guide.TUNNEL)
	_expect_step("the den is found, and the story goes on", two, _with(glowing, begun.merged(both)), guide.RIVAL)
	_expect_step("even before the pool", two, _with(named, begun), guide.BURROW)

	# Other ways through.
	_expect_step("the friends are at the sanctuary", alone, _with(named, {&"befriended_mossling": true}), guide.TWO_FIT)
	_expect_step("half a pool", two, _with(named, {&"pool_snags_cleared": 2}), guide.POOL)
	_expect_step("glowing before the pool", two, _with(named, {&"adaptation_glow": true}), guide.POOL)
	_expect_step("past the rival without the pool", two, _with(named, {&"rival_beaten": true}), guide.LESSON)
	_expect_step("tired in front of the Hollow", tired, past_rival, guide.TWO_FIT)
	_expect_step("tired, but nothing left to battle", tired, calm, guide.SLUICE)

	var lines := {}
	for step in guide.LINES:
		var text: String = guide.LINES[step].replace("{name}", "M".repeat(12))
		lines[text] = true
		_expect(text.length() <= 62, "%s fits into the satchel: %d letters" % [step, text.length()])
	_expect(lines.size() == 13, "thirteen different lines")
	_expect(guide.line(two, _state(pool_done)).begins_with("Soot watches"), "the familiar is called by its name")
	for word: String in ["water", "sluice", "mill", "town", "pool", "choose", "decide"]:
		for step: StringName in [guide.HOLLOW, guide.SLUICE]:
			_expect(not guide.LINES[step].to_lower().contains(word), "%s does not tell of the %s" % [step, word])

	print("story guide: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _party(size: int) -> Array[CreatureInstance]:
	var party: Array[CreatureInstance] = []
	for index in size:
		party.append(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 4))
	return party


func _with(facts: Dictionary, more: Dictionary) -> Dictionary:
	return facts.merged(more)


func _state(facts: Dictionary) -> WorldState:
	var state := WorldState.new()
	for key: StringName in facts:
		state.set_fact(key, facts[key])
	return state


func _expect_step(label: String, party: Array[CreatureInstance], facts: Dictionary, step: StringName) -> void:
	var found := StoryGuide.step(party, _state(facts))
	_expect(found == step, "%s: %s, not %s" % [label, step, found])


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
