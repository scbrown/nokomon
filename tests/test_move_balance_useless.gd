extends "res://tests/test_move_balance.gd"
## The other side of the search: a move that is made useless on purpose is found out, or its
## "every move is the best one somewhere" would say nothing. A technique and an Instinct
## lose their power and effects, one at a time, and then no duel may need them.


func _measured() -> Array[StringName]:
	return [&"frazel"]


func _measure(species: CreatureDefinition) -> void:
	for id: StringName in [&"ice_drift", &"black_ice"]:
		var move := ContentCatalog.move(id)
		var power := move.power
		var effects := move.effects
		move.power = 0
		move.effects = []
		_expect_useless(species, id, "without power and effects")
		move.power = power
		move.effects = effects
	# Without striking first it is only as strong as Wraith Pounce, which the same creature has
	# from the start, and its effect waits for a switch. It was like that until every line was
	# looked at.
	var swarm := ContentCatalog.move(&"swarm_descent")
	var priority := swarm.priority
	swarm.priority = 0
	_expect_useless(ContentCatalog.creature(&"ampust"), swarm.id, "without striking first")
	swarm.priority = priority


func _expect_useless(species: CreatureDefinition, move: StringName, how: String) -> void:
	_duels.clear()
	var proof := _proof(species, move, 1)
	print("| %s | %s | %s | %s |" % [species.species_name, move, how, proof if not proof.is_empty() else "nobody"])
	_expect(proof.is_empty(), "%s %s is no longer the best move of %s anywhere: %s" % [move, how, species.id, proof])
