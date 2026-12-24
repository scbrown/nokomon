class_name StatusDefinition
extends Resource
## A lasting condition. A creature has at most one, and a new one does not
## replace it unless the new one's `ends` names it.

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var color := Color.WHITE

@export_group("HP lost each turn")
## Parts of maximum HP out of `hp_loss_of`: `hp_loss` on the first turn, then
## `hp_loss_growth` more each turn, up to `hp_loss_most`. Whole numbers keep it
## exact; BattleRules.status_hp_loss() does the sum.
@export var hp_loss := 0
@export var hp_loss_growth := 0
@export var hp_loss_most := 0
@export var hp_loss_of := 16

@export_group("Factors")
@export var attack_factor := 1.0
@export var speed_factor := 1.0
## Techniques of this affinity deal `weak_factor` times the damage; may be empty.
@export var weak_to: StringName
@export var weak_factor := 1.0

@export_group("Rules")
## Neither switching nor withdrawing is possible.
@export var blocks_switch := false
@export var blocks_instinct := false
@export var misses_turn := false
## 0 lasts until it is cleansed or, unless `lasts_after_battle`, the battle ends.
@export var turns := 0
@export var lasts_after_battle := false
## Statuses that this one replaces.
@export var ends: Array[StringName] = []
