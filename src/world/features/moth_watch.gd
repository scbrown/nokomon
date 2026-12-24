extends WorldFeature
## Friends by watching. Once the familiar glows, Gloamoth knows that light, and comes to
## a player who stays still among the ferns. A quick step or a battle sends it home, and
## it can be tried again. The lesson of the same ferns, in familiar.gd, comes first: this
## begins only when the familiar has learned to glow and the player has walked since.

const FamiliarFeature := preload("res://src/world/features/familiar.gd")
## Only the first one. Another takes its place even when it was befriended, and nobody
## should gather EXP by standing still.
const SPAWN := &"gloamoth"
## Stillness before the moth takes notice.
const NOTICE_SECONDS := 1.5
## Where it settles, on the side away from the familiar.
const BESIDE := Vector2(66, -9)
const WORDS_SECONDS := 2.5

var _moth: VisibleCreature
## Its own behavior while it is drawn to the player, otherwise null.
var _own_rules: CreatureBehavior
var _still := 0.0
## The player has walked since the familiar glows, so standing here is meant for the moth.
var _has_walked := false
var _busy := false
var _words: Label
var _words_left := 0.0


func setup() -> void:
	for creature in world._creatures:
		if creature.spawn.id == SPAWN:
			_moth = creature
	_words = _make_words()


func _physics_process(delta: float) -> void:
	if _busy:
		return
	if _own_rules != null and (_moth.is_away or world._wild._in_encounter):
		_stop()
	if not world.player.input_enabled:
		return
	_words_left -= delta
	_words.visible = _words_left > 0.0
	if _own_rules != null:
		_go_on()
		return
	var is_still := world.player.velocity.is_zero_approx()
	_still = _still + delta if is_still else 0.0
	if not session.familiar.glows():
		_has_walked = false
	elif not is_still:
		_has_walked = true
	if _has_walked and _still >= NOTICE_SECONDS and _can_begin():
		_begin()


func can_be_watched() -> bool:
	return session.familiar.glows() and not session.world_state.get_fact(_moth.spawn.fact())


func _is_among_ferns() -> bool:
	return FamiliarFeature.FERNS.has_point(world.player.position)


func _can_begin() -> bool:
	return (
		_is_among_ferns() and can_be_watched() and not _moth.is_away
		and _moth.behavior_rules.state == CreatureBehavior.State.WANDER
	)


func _begin() -> void:
	_own_rules = _moth.behavior_rules
	var companion: Node2D = world.get_node("Familiar").companion
	var side := -1.0 if companion.position.x > world.player.position.x else 1.0
	_moth.behavior_rules = DrawnBehavior.new(
		_own_rules.home.merge(FamiliarFeature.FERNS), _moth.feet(),
		_moth_definition().observation.seconds, BESIDE * Vector2(side, 1)
	)
	_say("The moth has seen the light on %s's ears." % session.familiar.called())


func _go_on() -> void:
	var rules := _moth.behavior_rules as DrawnBehavior
	if not _is_among_ferns():
		rules.frighten()
	match rules.state:
		CreatureBehavior.State.FLEE:
			_say("Too quick. It hurries back to its trees, but it still looks this way.")
		CreatureBehavior.State.REST:
			_stop()
		CreatureBehavior.State.WAIT:
			_welcome()
		_:
			if _words_left <= 0.0:
				_say("It is coming by itself. Stay as you are.")


## The moth is its own again, and at home, or it would jump there with its next step.
func _stop() -> void:
	_moth.behavior_rules = _own_rules
	if not _own_rules.home.has_point(_moth.feet()):
		_moth.position = _moth.spawn.position
	_moth.behavior_rules.reset()
	_own_rules = null
	_still = 0.0
	_words_left = minf(_words_left, 1.0)


func _welcome() -> void:
	_busy = true
	_words.hide()
	var light := session.familiar.called()
	await dialogue.say("The moth", [
		"It settles on the fern beside you and folds its wings.",
		"It looks at the light on %s's ears, and then at you. It does not go back." % light,
	])
	var definition := _moth_definition()
	var given: String = await dialogue.ask("Gloamoth wants to come along. What will you call it?", definition.species_name)
	var friend := CreatureInstance.new(definition, _moth.level, given)
	var in_party := session.add_friend(friend)
	session.world_state.set_fact(_moth.spawn.fact(), true)
	_moth.leave(0.0)
	_stop()
	# This saves the EXP and the new friend together.
	await world.reward_friendship(friend)
	await dialogue.say(given, [
		"%s joins your party." % given if in_party
		else "Your party is full, so %s goes ahead to the sanctuary behind the clinic." % given
	])
	_busy = false


func _moth_definition() -> CreatureDefinition:
	return ContentCatalog.creature(_moth.spawn.creature)


## Below the player, clear of the moth.
func _say(text: String) -> void:
	_words.text = text
	_words.position = world.player.position + Vector2(-_words.size.x / 2, 66)
	_words_left = WORDS_SECONDS
	_words.show()


func _make_words() -> Label:
	var label := Label.new()
	label.size = Vector2(760, 36)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.z_index = 4
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", FamiliarFeature.LIGHT_PALE)
	label.add_theme_color_override("font_outline_color", Color("#172422"))
	label.add_theme_constant_override("outline_size", 8)
	label.hide()
	add_child(label)
	return label
