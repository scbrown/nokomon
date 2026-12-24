extends WorldFeature
## The doctor in Brassleaf heals the whole party for free.

const REACH := 62.0


func setup() -> void:
	position = ExplorationWorld.CLINIC_DOOR


func interact(player_position: Vector2) -> bool:
	if player_position.distance_to(position) > REACH:
		return false
	_visit()
	return true


func _visit() -> void:
	if not session.needs_care():
		dialogue.say("Doctor", ["Bright eyes, all of them. Nothing for me to do here."])
		return
	session.heal_party()
	session.save()
	dialogue.say("Doctor", ["There now. Everyone is rested and well again."])
