class_name ProgressGain
extends RefCounted
## What one creature got out of a battle, for the summary to show.


## EXP gathered within one level.
class Step:
	extends RefCounted
	var level: int
	## EXP that ends this level.
	var needed: int
	var from: int
	var to: int

	func _init(step_level: int, step_needed: int, step_from: int, step_to: int) -> void:
		level = step_level
		needed = step_needed
		from = step_from
		to = step_to


var creature: CreatureInstance
var experience := 0
## One for each level it was at, the present one last. Never empty.
var steps: Array[Step] = []
## Added to its HP by the levels; 0 for a fainted creature.
var hp := 0
var new_moves: Array[StringName] = []


func levels() -> int:
	return steps.size() - 1
