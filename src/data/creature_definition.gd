class_name CreatureDefinition
extends Resource

enum Rarity { COMMON, UNCOMMON, RARE }

@export var id: StringName
@export var species_name: String
@export_multiline var species_text: String
## What the storyteller says when the player first sees one close by: one short sentence or two
## about what it does, at most 90 letters.
@export_multiline var first_sight: String
## For the Field Journal: how it behaves, and what it eats and whether food wins it over.
@export_multiline var habits: String
@export_multiline var diet: String
## The same, for whoever has found it asleep in its hiding place.
@export_multiline var shelter: String
## The middle of its face in `battle_texture`, for the tab of its page. Without one
## the tab shows the top of the picture.
@export var face: Vector2i
@export var affinity: StringName
@export var secondary_affinity: StringName
@export var habitat: Array[StringName] = []
@export var rarity := Rarity.COMMON

@export_group("Statistics")
@export var base_max_hp := 40
@export var attack := 12
@export var defense := 10
@export var speed := 10
## A TraitDefinition ID.
@export var trait_id: StringName
## A TemperDefinition ID: how it chooses its moves as an opponent.
@export var temper := &"careful"

@export_group("Progress")
## EXP to leave level 1. Each further level takes 250 more.
@export_range(420, 800) var base_exp := 420
## MoveDefinition ID -> the level that teaches it, in learning order.
@export var learnset: Dictionary[StringName, int] = {}
## A CreatureDefinition ID, or empty.
@export var evolves_to: StringName
@export var evolution_level := 0

@export_group("In the world")
@export_enum("curious", "wary", "aggressive") var behavior := "curious"
## Null for a creature that is not befriended in the wild.
@export var recruitment: RecruitmentCondition
## Another way to befriend it, by watching it in the world, or null. A world feature
## runs it.
@export var observation: RecruitmentCondition
## The AdaptationDefinition the familiar can learn from it, or empty.
@export var adaptation_id: StringName
## What its feet leave behind: a key of TrackLog.KINDS, or empty.
@export var track: StringName

@export_group("Art")
@export var battle_texture: Texture2D
@export var battle_idle: SpriteFrames
## One key frame each for "windup", "strike", "hit", "instinct" and "spent". Where one is
## missing, the battle picture is moved instead, see MovedPicture.
@export var battle_poses: Dictionary[StringName, Texture2D] = {}
## How it moves in battle, made by scripts/export_battle.py: "stance" and "calm", which go
## on and on, the frames of each pose, and "back", the way home after a strike. Null for a
## creature that has only its key frames.
@export var battle_motion: SpriteFrames

@export_group("Sound")
## Its call. Every species has one.
@export var voice: AudioStream


func affinity_label() -> String:
	if secondary_affinity.is_empty():
		return affinity
	return "%s / %s" % [affinity, secondary_affinity]


func affinities() -> Array[StringName]:
	var result: Array[StringName] = [affinity]
	if not secondary_affinity.is_empty():
		result.append(secondary_affinity)
	return result


## Every move learned up to and including `level`, in learning order.
func moves_by(level: int) -> Array[StringName]:
	var result: Array[StringName] = []
	for move_id in learnset:
		if learnset[move_id] <= level:
			result.append(move_id)
	return result


## The moves learned on reaching exactly `level`.
func moves_at(level: int) -> Array[StringName]:
	var result: Array[StringName] = []
	for move_id in learnset:
		if learnset[move_id] == level:
			result.append(move_id)
	return result
