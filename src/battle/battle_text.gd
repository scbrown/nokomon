class_name BattleText
extends RefCounted
## What the battle screen says. Every number and name comes from an event.

const INTENTS: Dictionary[StringName, String] = {
	&"strike": "%s is about to strike.",
	&"guard": "%s is about to guard itself.",
	&"hinder": "%s is about to hinder you.",
	&"recover": "%s is about to recover.",
	&"switch": "%s is about to be called back.",
	&"": "%s will miss its turn.",
}


## How the creature on this side is called.
static func name_of(creature: CreatureInstance, side: int, kind: BattleState.Kind) -> String:
	if side == BattleState.PLAYER or kind == BattleState.Kind.GUARDIAN:
		return creature.nickname
	return ("The wild %s" if kind == BattleState.Kind.WILD else "The opponent's %s") % creature.nickname


static func intent(kind: StringName, who: String) -> String:
	return INTENTS[kind] % who


## `who` is the creature the event happened to, `opponent` the one on the other
## side of the player. `treat` is the food that was offered.
static func sentence(event: BattleEvent, who: String, opponent: String, treat: String) -> String:
	var data := event.data
	match event.kind:
		&"entered":
			return "%s comes in fresh." % who if data.get("fresh", false) else "%s comes in." % who
		&"left":
			return "%s goes back." % who
		&"move":
			return "%s uses %s." % [who, _move(data.move)]
		&"missed":
			return "%s is %s and cannot use %s." % [who, _status(data.status), _move(data.move)]
		&"damage":
			if ContentCatalog.status(data.cause) != null:
				return "%s loses %d HP from being %s." % [who, data.amount, _status(data.cause)]
			return "%s loses %d HP.%s" % [who, data.amount, _remark(data.effectiveness) + _worse(data.get("weakness", &""))]
		&"heal":
			if data.amount == 0:
				return "%s is in full health already." % who
			return "%s recovers %d HP%s." % [who, data.amount, _thanks_to(data.cause)]
		&"stage":
			if data.change == 0:
				return "%s's %s cannot change any further." % [who, data.stat]
			return "%s's %s %s%s." % [who, data.stat, "rises" if data.change > 0 else "falls", _thanks_to(data.cause)]
		&"status":
			return "%s is now %s." % [who, _status(data.status)]
		&"status_blocked":
			var source := ContentCatalog.creature_trait(data.trait)
			if source != null:
				return "%s cannot be %s: %s." % [who, _status(data.status), source.display_name]
			return "%s has a status already, so it is not %s." % [who, _status(data.status)]
		&"status_ended":
			return "%s is no longer %s." % [who, _status(data.status)]
		&"recovering":
			return "%s will recover for %d turns." % [who, data.turns]
		&"guarded":
			return "%s takes less damage this turn." % who
		&"counter_ready":
			return "%s waits for a blow." % who
		&"counter_charged":
			return "%s will hit harder next." % who
		&"hurrying":
			return "%s will strike before anything else next." % who
		&"welcome_ready":
			return "%s leaves something for whoever comes in next." % who
		&"fainted":
			return "%s faints." % who
		&"offered":
			if data.accepted:
				return "%s takes the %s." % [who, treat]
			# Those that nobody can win over have no hint.
			return data.hint if not data.hint.is_empty() else "%s does not want your food. It means to stay here." % who
		&"ended":
			return _ending(data.result, opponent)
	return ""


## Whether this event is something that the move just told of has done. Its words then go
## on in the same line, and name nobody a second time.
static func is_result(event: BattleEvent, move: BattleEvent) -> bool:
	if move == null:
		return false
	match event.kind:
		&"damage", &"heal", &"stage":
			return event.data.cause == move.data.move
		&"status", &"status_blocked", &"recovering", &"guarded", &"counter_ready", &"counter_charged", &"hurrying", &"welcome_ready":
			return true
		&"status_ended":
			# At the end of the turn a status goes by itself.
			return event.side == move.side and ContentCatalog.move(move.data.move).has_effect(MoveEffect.Kind.CLEANSE)
	return false


## What is_result() found, in as few words as possible. `who` is the one it happened to.
static func result_of(event: BattleEvent, move: BattleEvent, who: String) -> String:
	var data := event.data
	if event.kind == &"damage":
		var words := "It takes %d HP." % data.amount
		if data.effectiveness > 1.0:
			words = "It works very well and takes %d HP!" % data.amount
		elif data.effectiveness < 1.0:
			words = "It does not do much and takes %d HP." % data.amount
		return words + _worse(data.get("weakness", &""))
	if event.side != move.side:
		return sentence(event, who, "", "")
	match event.kind:
		&"stage":
			if data.change != 0:
				return "Its %s %s." % [data.stat, "rises" if data.change > 0 else "falls"]
			return "Its %s cannot change any further." % data.stat
		&"guarded":
			return "It takes less damage."
		&"hurrying":
			return "It strikes first next."
		&"welcome_ready":
			return "It leaves something for the next one."
	return sentence(event, "It", "", "")


static func _ending(result: StringName, opponent: String) -> String:
	match result:
		&"won":
			return "You have won the battle."
		&"lost":
			return "Nobody in your party can go on."
		&"befriended":
			return "%s wants to travel with you!" % opponent
	return "You give %s space and withdraw." % (opponent[0].to_lower() + opponent.substr(1))


static func _remark(effectiveness: float) -> String:
	if effectiveness > 1.0:
		return " It works very well!"
	return " It does not do much." if effectiveness < 1.0 else ""


## A status that made the blow heavier, such as Soaked against Electric.
static func _worse(weakness: StringName) -> String:
	return "" if weakness.is_empty() else " Being %s makes it worse." % _status(weakness)


## Names the trait behind an event. A move has just been named.
static func _thanks_to(cause: StringName) -> String:
	var source := ContentCatalog.creature_trait(cause)
	return "" if source == null else " because of %s" % source.display_name


static func _move(id: StringName) -> String:
	return ContentCatalog.move(id).display_name


static func _status(id: StringName) -> String:
	return ContentCatalog.status(id).display_name
