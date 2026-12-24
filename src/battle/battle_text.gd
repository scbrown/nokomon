class_name BattleText
extends RefCounted
## What the battle screen says. Every number and name comes from an event.

const INTENTS: Dictionary[StringName, String] = {
	&"strike": "%s is about to strike.",
	&"guard": "%s is about to guard itself.",
	&"hinder": "%s is about to hinder you.",
	&"recover": "%s is about to recover.",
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
			return "%s comes in." % who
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
		&"fainted":
			return "%s faints." % who
		&"offered":
			if data.accepted:
				return "%s takes the %s." % [who, treat]
			return data.hint if not data.hint.is_empty() else "%s does not want your food." % who
		&"ended":
			return _ending(data.result, opponent)
	return ""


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
