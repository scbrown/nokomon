extends WorldFeature
## Galewit's nest on the plough. The bird is not won with food: it leads the player
## away, comes back when they stand still, and joins whoever lets it settle. The rules
## are in DecoyBehavior.

const SPAWN := &"galewit"
## Between the furrows of the farms, see FarmsLayout.
const NEST := FarmsLayout.CORNER + FarmsLayout.NEST * ExplorationWorld.PIXEL
const NEST_PICTURE: Texture2D = preload("res://assets/gen/farm/nest.png")
const SIGN_LETTERS: LabelSettings = preload("res://src/ui/theme/sign_letters.tres")
const WORDS: Dictionary[CreatureBehavior.State, String] = {
	CreatureBehavior.State.FLEE: "It trails a wing and looks back. It wants you to follow.",
	CreatureBehavior.State.APPROACH: "It turns back to its nest. Stay as you are.",
	CreatureBehavior.State.SETTLED: "It has settled. Do not move.",
}
const WORDS_MARGIN := 24.0
const TOO_SOON := "Too soon. It is off again, one wing trailing."

var _bird: VisibleCreature
var _words: Label
var _shown := CreatureBehavior.State.WANDER
var _busy := false


func setup() -> void:
	var nest := WorldArt.lay(self, NEST_PICTURE, NEST - NEST_PICTURE.get_size() * ExplorationWorld.PIXEL / 2)
	nest.name = "Nest"
	nest.z_index = WorldScenery.FLAT_Z
	for creature in world._creatures:
		if creature.spawn.id == SPAWN:
			_bird = creature
	_bird.behavior_rules = DecoyBehavior.new(
		_bird.spawn.home, String(SPAWN).hash(), NEST, _definition().recruitment.seconds
	)
	_words = Label.new()
	_words.label_settings = SIGN_LETTERS
	_words.size = Vector2(900, 36)
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.z_index = 4
	_words.hide()
	add_child(_words)


func _physics_process(_delta: float) -> void:
	if _busy:
		return
	var state := _bird.behavior_rules.state
	if _bird.is_away or not world.player.input_enabled:
		_words.hide()
		return
	if state != _shown:
		if state == CreatureBehavior.State.FLEE and _shown in [CreatureBehavior.State.APPROACH, CreatureBehavior.State.SETTLED]:
			_words.text = TOO_SOON
		elif WORDS.has(state):
			_words.text = WORDS[state]
		elif state == CreatureBehavior.State.WANDER:
			_words.text = ""
		_shown = state
	_words.visible = not _words.text.is_empty()
	# Below the player, clear of the bird, and never over the edge of the view.
	var view := world._camera.get_screen_center_position().x
	var room := (get_viewport_rect().size.x / world._camera.zoom.x - _words.get_minimum_size().x) / 2 - WORDS_MARGIN
	var middle := clampf(world.player.position.x, view - room, view + room)
	_words.position = Vector2(middle - _words.size.x / 2, world.player.position.y + 66)
	if state == CreatureBehavior.State.WAIT:
		_welcome()


func _welcome() -> void:
	_busy = true
	_words.hide()
	_shown = CreatureBehavior.State.WANDER
	await dialogue.say("The bird", [
		"The shells under it are empty. Its young have flown, and still it has led everybody away from here.",
		"It folds the wing that was never hurt, walks over the furrow and stops beside your boots.",
	])
	var species := _definition()
	var given: String = await dialogue.ask("%s wants to come along. What will you call it?" % species.species_name, species.species_name)
	var friend := CreatureInstance.new(species, _bird.level, given)
	var in_party := session.add_friend(friend)
	session.world_state.set_fact(_bird.spawn.fact(), true)
	_bird.leave(0.0)
	# This saves the EXP and the new friend together.
	await world.reward_friendship(friend)
	await dialogue.say(given, [
		"%s joins your party." % given if in_party
		else "Your party is full, so %s goes ahead to the sanctuary behind the clinic." % given
	])
	_busy = false


func _definition() -> CreatureDefinition:
	return ContentCatalog.creature(SPAWN)
