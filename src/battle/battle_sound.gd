class_name BattleSound
extends RefCounted
## Which sound goes with an event of a battle. The line and the picture tell the same,
## see BattleArt.effect_of().

## Kinds of BattleEvent that never have a sound, and what is heard instead.
const WITHOUT_SOUND: Dictionary[StringName, String] = {
	&"move": "the strike or whatever the move does follows",
	&"status_ended": "nothing; the tag goes from its card",
	&"offered": "a new friend follows, or the line says what it needs",
}


## Null if it has none. `creature` is the one that has entered.
static func of(event: BattleEvent, creature: CreatureInstance) -> AudioStream:
	var data := event.data
	match event.kind:
		&"entered":
			return creature.definition.voice
		&"left":
			return _named("switch")
		&"damage":
			var move := ContentCatalog.move(data.cause)
			# Without a move, a status takes the HP.
			return ContentCatalog.affinity(move.affinity).strike if move != null else _named("status")
		&"heal":
			return _named("heal") if data.amount > 0 else null
		&"recovering", &"welcome_ready":
			return _named("heal")
		&"stage":
			if data.change == 0:
				return null
			return _named("stat_up" if data.change > 0 else "stat_down")
		&"counter_charged", &"hurrying":
			return _named("stat_up")
		&"status", &"missed":
			return _named("status")
		&"status_blocked", &"guarded", &"counter_ready":
			return _named("guard")
		&"fainted":
			return _named("spent")
		&"ended":
			return _named("friend") if data.result == &"befriended" else null
	return null


static func _named(sound: String) -> AudioStream:
	return load("%sbattle/%s.wav" % [Sound.FOLDER, sound])
