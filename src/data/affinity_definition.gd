class_name AffinityDefinition
extends Resource
## One affinity: both columns of the affinity table in VISION.md. Creatures and
## moves name affinities by ID.

@export var id: StringName
@export var display_name: String
@export var color := Color.WHITE
## Its moves deal double damage to these.
@export var strong_against: Array[StringName] = []
## It takes half damage from these.
@export var resists: Array[StringName] = []
## What a hit with one of its moves sounds like. Affinities of one family share it.
@export var strike: AudioStream
