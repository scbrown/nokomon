class_name EncounterCreature
extends Resource
## One creature of an EncounterDefinition.

## A CreatureDefinition ID.
@export var species: StringName
@export var level := 1
## Empty when nobody has named it.
@export var given_name: String
## What it carries, techniques and one Instinct, if that is not what it learned last. It has to
## know them all at its level.
@export var moves: Array[StringName] = []
