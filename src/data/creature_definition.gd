class_name CreatureDefinition
extends Resource

enum Rarity { COMMON, UNCOMMON, RARE }

## The growth of the four statistics together, in points per ten levels, the same for all.
const GROWTH_SUM := 50
## The growth fields, in the order health, attack, defense, speed.
const GROWTHS: Array[StringName] = [&"hp_growth", &"attack_growth", &"defense_growth", &"speed_growth"]
## Where every statistic would grow if no species had a shape of its own.
const EVEN_GROWTH: Array[int] = [20, 10, 10, 10]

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

@export_group("Growth")
## What each statistic gains in ten levels, in whole points. The four make GROWTH_SUM for
## every species, so that none is simply better; only the shape differs. Read through
## max_hp_at(), attack_at(), defense_at() and speed_at().
@export var hp_growth := 20
@export var attack_growth := 10
@export var defense_growth := 10
@export var speed_growth := 10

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


## The one rule of growth: what the four statistics have gained by `level`, in the order of
## GROWTHS. Each has its growth for so many tenths of ten levels, in whole points: first the
## whole part of its share, then the points left over, one each to those with the largest part
## left, the first on a tie. So all four together gain five a level for every species, as
## always, and only the shape differs. Nothing in it is chance, and nothing of it is saved.
static func gained(growths: Array[int], level: int) -> Array[int]:
	var result: Array[int] = []
	var total := 0
	for value in growths:
		result.append(value * level / 10)
		total += value * level
	var order: Array = range(growths.size())
	order.sort_custom(func(one: int, other: int) -> bool:
		var part := growths[one] * level % 10
		var other_part := growths[other] * level % 10
		return part > other_part or (part == other_part and one < other)
	)
	var left := total / 10
	for value in result:
		left -= value
	for index in clampi(left, 0, order.size()):
		result[order[index]] += 1
	return result


func max_hp_at(level: int) -> int:
	return base_max_hp + gained(growth(), level)[0]


func attack_at(level: int) -> int:
	return attack + gained(growth(), level)[1]


func defense_at(level: int) -> int:
	return defense + gained(growth(), level)[2]


func speed_at(level: int) -> int:
	return speed + gained(growth(), level)[3]


func growth() -> Array[int]:
	return [hp_growth, attack_growth, defense_growth, speed_growth]


func growth_sum() -> int:
	return hp_growth + attack_growth + defense_growth + speed_growth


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
