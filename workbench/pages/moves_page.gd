extends "res://workbench/pages/page.gd"
## What hurts it and what it resists, its trait and growth, its call, and its moves by level.


func _fill() -> void:
	var columns := add_line()
	columns.add_theme_constant_override("separation", 24)
	var left := _add_column(columns, 0.8)
	add_words("It is", &"BrassLabel", left)
	for id in creature.affinities():
		add_affinity(id, id, left)
	add_words("What hurts it", &"BrassLabel", left)
	_add_factors(FieldJournal.hurt_by(creature), left)
	add_words("What it resists", &"BrassLabel", left)
	_add_factors(FieldJournal.resists(creature), left)

	var right := _add_column(columns, 1.4)
	var has_call := creature.voice != null
	add_button("HEAR ITS CALL" if has_call else "IT HAS NO CALL", func() -> void: Sound.play_stream(creature.voice), right).disabled = not has_call
	var kind := ContentCatalog.creature_trait(creature.trait_id)
	add_words("Trait: %s" % (kind.display_name if kind != null else "none"), &"BrassLabel", right)
	if kind != null:
		add_words(kind.description, &"Label", right)
	var form := ContentCatalog.creature(creature.evolves_to)
	if form != null:
		add_words("Evolves at level %d into %s" % [creature.evolution_level, form.species_name], &"BrassLabel", right)
	add_words("Moves by level", &"BrassLabel", right)
	var moves := creature.learnset.keys()
	moves.sort_custom(func(one: StringName, other: StringName) -> bool: return creature.learnset[one] < creature.learnset[other])
	for move_id: StringName in moves:
		var move := ContentCatalog.move(move_id)
		if move == null:
			add_words("Level %d   %s: there is no such move" % [creature.learnset[move_id], move_id], &"Label", right)
			continue
		var facts := "Instinct" if move.is_instinct else "power %d" % move.power
		add_affinity(move.affinity, "Level %d   %s   %s, %s" % [creature.learnset[move_id], move.display_name, move.affinity, facts], right)
		add_words(move.description, &"SmallLabel", right)


func _add_column(parent: Control, share: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = share
	parent.add_child(column)
	return column


func _add_factors(affinities: Array[AffinityDefinition], parent: Control) -> void:
	if affinities.is_empty():
		add_words("nothing", &"Label", parent)
	for affinity in affinities:
		var factor := BattleRules.effectiveness_against(affinity.id, creature)
		var share := "%d times the damage" % factor if factor > 1.0 else "1/%d of the damage" % roundi(1.0 / factor)
		add_affinity(affinity.id, "%s, %s" % [affinity.display_name, share], parent)
