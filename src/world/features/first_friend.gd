extends WorldFeature
## The creature that battles for the player from the start. In a new game it stands on the
## other side of them, across from the familiar, and says who it is to whoever greets it.
## Nobody has to: it comes along anyway when they walk on. After that it is out of sight,
## like everybody in the party.

const Familiar := preload("res://src/world/features/familiar.gd")
## Where it stands, counted from the player, clear of the familiar.
const BESIDE := Vector2(105, 3)
## With the step ahead that the player's reach has, it answers from where they begin.
const REACH := 62.0
## Whoever is this far away has walked on without a word.
const LEFT_BEHIND := 250.0
const STEP_SECONDS := 0.6
## How much of the way to the player it is seen to come.
const PART_OF_THE_WAY := 0.6

var _guest: ClinicGuest
var _is_leaving := false


func setup() -> void:
	y_sort_enabled = true
	# The familiar has its name in every game but a new one.
	if not world.get_node("Familiar").given_name().is_empty():
		return
	_guest = ClinicGuest.new(session.party[0])
	_guest.name = "Guest"
	_guest.stand_at(world.player.position + BESIDE)
	add_child(_guest)


func is_waiting() -> bool:
	return _guest != null and not _is_leaving


func mark_over(player_position: Vector2) -> Vector2:
	return _guest.mark_place() if is_waiting() and player_position.distance_to(_guest.feet()) <= REACH else NOBODY


func interact(player_position: Vector2) -> bool:
	if mark_over(player_position) == NOBODY:
		return false
	_introduce()
	return true


func _introduce() -> void:
	_is_leaving = true
	var called := _guest.friend.nickname
	await dialogue.say(called, Familiar.about_first_friend(called))
	_come_along()


func _physics_process(_delta: float) -> void:
	if is_waiting() and world.player.input_enabled and world.player.position.distance_to(_guest.feet()) > LEFT_BEHIND:
		_come_along()


## It goes to the player and is not seen any more.
func _come_along() -> void:
	_is_leaving = true
	var way := (world.player.position - _guest.feet()).limit_length(BESIDE.length()) * PART_OF_THE_WAY
	var step := create_tween().set_parallel()
	step.tween_property(_guest, "position", _guest.position + way, STEP_SECONDS)
	step.tween_property(_guest, "self_modulate:a", 0.0, STEP_SECONDS)
	await step.finished
	_guest.queue_free()
	_guest = null
