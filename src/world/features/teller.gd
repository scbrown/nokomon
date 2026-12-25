extends WorldFeature
## The storyteller beside the main story: says a line when the player comes to a place for the
## first time, first sees a creature close by, or lives through the evening and the morning
## after a decision. The line stands in the notice, and is spoken if a sound pack has it.
## Telling has the rules and the words.

## The day and the part of it that were told of last.
var _now := Vector2i.ZERO


func setup() -> void:
	Telling.catch_up(session)
	_now = _part_of_day()
	session.journal.sighted.connect(func(species: StringName) -> void:
		session.told.emit(ContentCatalog.creature(species).first_sight)
	)
	session.world_state.changed.connect(func(key: StringName) -> void: Telling.note_decision(session.world_state, key))
	session.clock.turned.connect(_on_turned)


func _physics_process(_delta: float) -> void:
	# In the opening scene nobody has gone anywhere yet.
	if not world.player.input_enabled or session.familiar.called().is_empty():
		return
	var line := Telling.arrives(session, world.player.position)
	if not line.is_empty():
		session.told.emit(line)


## The clock also turns when it begins to rain.
func _on_turned() -> void:
	var now := _part_of_day()
	if now == _now:
		return
	_now = now
	for line in Telling.turns(session.world_state, session.clock.part()):
		session.told.emit(line)


func _part_of_day() -> Vector2i:
	return Vector2i(session.clock.day, session.clock.part())
