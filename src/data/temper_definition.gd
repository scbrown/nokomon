class_name TemperDefinition
extends Resource
## How a species goes about a battle when nobody tells it what to do: what OpponentChoice
## counts for how much. The numbers here are those of a creature without any temper. HP is
## always a part of maximum HP, and worth is counted in points of power.

@export var id: StringName
## For the Field Journal, beside a heading, so in a few words. They have to be true for
## every species that has this temper.
@export var description: String

@export_group("Techniques")
## What a status or a lowered stage is worth, if it would work now.
@export var hinder_worth := 4.0
## The same from half HP down.
@export var weak_hinder_worth := 4.0
## Taken off for every stage that a technique costs its user.
@export var cost_worth := 0.0
## Added to the technique that it used last; negative for one that likes a change.
@export var repeat_worth := 0.0

@export_group("Instincts")
## It guards or prepares a counter from here down; 0 is never.
@export_range(0.0, 1.0) var guards_from := 0.5
## It heals from here down. Wild ones never do.
@export_range(0.0, 1.0) var heals_from := 0.5
## Any Instinct is used only while it has more than this.
@export_range(0.0, 1.0) var instincts_above := 0.0

@export_group("Look")
## How fast it breathes in a battle, if it has no stance of its own there.
@export_range(0.25, 4.0) var idle_pace := 1.0
