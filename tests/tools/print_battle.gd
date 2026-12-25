extends SceneTree
## Write one whole battle as a player would read it. Names, numbers and order all
## come from the events; nothing is worked out here:
## godot --headless --path . --script tests/tools/print_battle.gd -- /tmp/sample.txt

const INTENTS := {
	&"strike": "is about to strike", &"guard": "is about to guard itself", &"switch": "is about to be called back",
	&"hinder": "is about to hinder you", &"recover": "is about to recover", &"": "will miss its turn",
}

var _lines: PackedStringArray = []
var _parties: Array[Array] = [
	[_creature(&"ampust", 7, "Pip"), _creature(&"mossling", 7, "Button"), _creature(&"brackenewt", 7, "Puddle")],
	[_creature(&"gloamoth", 7), _creature(&"cindervole", 7), _creature(&"srmimilghel", 7)],
]
## Who is on the field, by the events so far.
var _names: Array[String] = ["", ""]


func _init() -> void:
	var battle := BattleState.create(
		Array(_parties[0], TYPE_OBJECT, &"RefCounted", CreatureInstance),
		Array(_parties[1], TYPE_OBJECT, &"RefCounted", CreatureInstance),
		BattleState.Kind.RIVAL
	)
	_say("A battle against the rival. Your party: Pip the Ampust, Button the Mossling")
	_say("and Puddle the Brackenewt, all at level 7.")
	_say("")
	_tell(battle.opening_events())
	var turn := 0
	while battle.result().is_empty() and turn < 200:
		turn += 1
		_say("")
		_say("Turn %d   %s   |   %s" % [turn, _condition(battle.active(0)), _condition(battle.active(1))])
		_say("  The opponent's %s %s." % [_names[1], INTENTS[battle.enemy_intent()]])
		var action := _choose(battle)
		_say("> " + _describe(action))
		_tell(battle.submit(action))
		if battle.needs_replacement():
			var next := _best_partner(battle)
			_say("> Send in %s" % _parties[0][next].nickname)
			_tell(battle.replace_fainted(next))
	quit(0 if _write() else 1)


## A sensible player: guards against a strike when low, sends in a partner that
## the opponent's affinity suits better, otherwise plays as the opponent does.
func _choose(battle: BattleState) -> BattleAction:
	var me := battle.active(0)
	var foe := battle.active(1)
	var partner := _best_partner(battle)
	for action in battle.available_actions(0):
		if action.kind == BattleAction.Kind.SWITCH and action.party_index == partner:
			var is_better := _advantage(_parties[0][partner], foe) >= 2.0 * _advantage(me, foe)
			if is_better and me.current_hp * 3 > me.max_hp():
				return action
	var move_ids: Array[StringName] = []
	for action in battle.available_actions(0):
		if action.kind == BattleAction.Kind.MOVE:
			move_ids.append(action.move_id)
	return BattleAction.use_move(OpponentChoice.choose(battle._fighter(0), battle._fighter(1), move_ids))


func _best_partner(battle: BattleState) -> int:
	var best := -1
	for index in _parties[0].size():
		var creature: CreatureInstance = _parties[0][index]
		if creature.is_fainted() or creature == battle.active(0):
			continue
		if best < 0 or _advantage(creature, battle.active(1)) > _advantage(_parties[0][best], battle.active(1)):
			best = index
	return best


func _advantage(creature: CreatureInstance, foe: CreatureInstance) -> float:
	return (
		BattleRules.effectiveness_against(creature.definition.affinity, foe.definition)
		/ BattleRules.effectiveness_against(foe.definition.affinity, creature.definition)
	)


func _tell(events: Array[BattleEvent]) -> void:
	for event in events:
		if event.kind == &"entered":
			var creature: CreatureInstance = _parties[event.side][event.data.index]
			_names[event.side] = creature.nickname
		var text := _sentence(event)
		if not text.is_empty():
			_say("  " + text)


func _sentence(event: BattleEvent) -> String:
	var data := event.data
	var who := ("%s" if event.side == 0 else "The opponent's %s") % _names[event.side]
	match event.kind:
		&"entered":
			return "%s comes in with %d HP." % [who, data.hp]
		&"left":
			return "%s goes back." % who
		&"move":
			return "%s uses %s." % [who, ContentCatalog.move(data.move).display_name]
		&"missed":
			return "%s is %s and cannot use %s." % [who, _status(data.status), ContentCatalog.move(data.move).display_name]
		&"damage":
			var remark := ""
			if data.effectiveness > 1.0:
				remark = " It works very well!"
			elif data.effectiveness < 1.0:
				remark = " It does not do much."
			var reason := "" if ContentCatalog.status(data.cause) == null else " from being %s" % _status(data.cause)
			return "%s loses %d HP%s (%d left).%s" % [who, data.amount, reason, data.hp, remark]
		&"heal":
			var source := ContentCatalog.creature_trait(data.cause)
			var reason := "" if source == null else " thanks to %s" % source.display_name
			return "%s recovers %d HP%s (%d now)." % [who, data.amount, reason, data.hp]
		&"stage":
			var source := ContentCatalog.creature_trait(data.cause)
			var reason := "" if source == null else " because of %s" % source.display_name
			if data.change == 0:
				return "%s's %s cannot change any further." % [who, data.stat]
			return "%s's %s %s%s (stage %+d)." % [who, data.stat, "rises" if data.change > 0 else "falls", reason, data.stage]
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
			return "%s takes only %d%% of the damage this turn." % [who, roundi(data.factor * 100)]
		&"counter_ready":
			return "%s waits for a blow." % who
		&"counter_charged":
			return "%s will hit %s times as hard next." % [who, data.factor]
		&"fainted":
			return "%s faints." % who
		&"ended":
			return "The battle is %s." % data.result
	return "?? %s" % event


func _status(id: StringName) -> String:
	return ContentCatalog.status(id).display_name


func _condition(creature: CreatureInstance) -> String:
	var status := "" if creature.status.is_empty() else ", " + _status(creature.status)
	return "%s %d/%d%s" % [creature.nickname, creature.current_hp, creature.max_hp(), status]


func _describe(action: BattleAction) -> String:
	if action.kind == BattleAction.Kind.SWITCH:
		return "Switch to %s" % _parties[0][action.party_index].nickname
	return "Use %s" % ContentCatalog.move(action.move_id).display_name


func _creature(id: StringName, level: int, given_name := "") -> CreatureInstance:
	return CreatureInstance.new(ContentCatalog.creature(id), level, given_name)


func _say(line: String) -> void:
	_lines.append(line)


func _write() -> bool:
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	if file == null:
		return false
	return file.store_string("\n".join(_lines) + "\n")
