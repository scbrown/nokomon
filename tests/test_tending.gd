extends SceneTree
## The rules of healing between battles, without the party screen.

var failures := 0


func _init() -> void:
	_test_shares()
	_test_who_can_tend()
	_test_who_can_be_tended()
	_test_once_until_rest()
	print("tending: %d failure(s)" % failures)
	quit(1 if failures else 0)


## As much as the move heals in a battle, all its turns together. Warm Place counts with the
## quarter that it restores to its user. What it leaves for whoever comes in next belongs to a
## change of places, and there is none between battles.
func _test_shares() -> void:
	var shares := {}
	for move in ContentCatalog.moves():
		if move.has_effect(MoveEffect.Kind.HEAL):
			shares[move.id] = "%.3f" % Tending.share_of(move)
	_expect(shares == {
		&"cast_skin": "0.300", &"clear_water": "0.375", &"deep_rest": "0.500", &"dew_rest": "0.300", &"glass_lid": "0.250",
		&"moss_poultice": "0.250", &"night_growth": "0.300", &"old_growth": "0.375",
		&"quiet_grazing": "0.200", &"spring_sip": "0.350", &"warm_place": "0.250",
	}, "each healing move and its share: %s" % shares)
	for id: StringName in shares:
		var healer := _friend(&"mossling", id)
		var patient := CreatureInstance.new(ContentCatalog.creature(&"mossbarrow"), 12)
		patient.current_hp = 1
		var restored := Tending.tend(healer, patient)
		_expect(restored == roundi(patient.max_hp() * float(shares[id])), "%s restores %d of %d" % [id, restored, patient.max_hp()])
		_expect(patient.current_hp == 1 + restored, "%s: and so much more HP" % id)


func _test_who_can_tend() -> void:
	var ampust := CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5)
	var healer := _friend(&"mossling", &"dew_rest")
	_expect(Tending.can_tend(healer), "a fit friend with a healing move")
	_expect(not Tending.can_tend(ampust), "nobody without one")
	var knows_one := _friend(&"mossling", &"dew_rest")
	knows_one.known_moves.append(&"shed_husk")
	knows_one.equip([&"leaf_flick", &"shed_husk"])
	_expect(knows_one.known_moves.has(&"dew_rest") and not Tending.can_tend(knows_one), "it must be equipped")
	healer.current_hp = 0
	var hurt := _hurt()
	_expect(not Tending.can_tend(healer) and Tending.tend(healer, hurt) == -1, "nobody who has fainted")
	_expect(hurt.current_hp == 1 and not healer.has_tended, "and nothing has changed")


func _test_who_can_be_tended() -> void:
	var healer := _friend(&"mossling", &"dew_rest")
	var patient := _hurt()
	patient.current_hp = 0
	_expect(Tending.tend(healer, patient) == -1 and patient.is_fainted(), "a fainted one still needs rest")
	patient.current_hp = patient.max_hp()
	_expect(Tending.tend(healer, patient) == -1, "nobody who is well")
	patient.status = &"poisoned"
	_expect(Tending.tend(healer, patient) == -1 and not healer.has_tended, "Dew Rest does nothing against poison alone")
	var cleanser := _friend(&"mossling", &"moss_poultice")
	_expect(Tending.tend(cleanser, patient) == 0 and patient.status.is_empty(), "a cleansing move does")
	patient.status = &"poisoned"
	patient.current_hp = patient.max_hp() - 2
	_expect(Tending.tend(healer, patient) == 2 and patient.status == &"poisoned", "never above the maximum, and the poison stays")
	var itself := _friend(&"mossling", &"dew_rest")
	itself.current_hp = 1
	_expect(Tending.tend(itself, itself) > 0 and itself.current_hp > 1, "itself included")


func _test_once_until_rest() -> void:
	var session := GameSession.new()
	session.party = [_friend(&"mossling", &"dew_rest"), _hurt()]
	_expect(session.tend(0, 1) > 0, "once")
	var after := session.party[1].current_hp
	_expect(session.tend(0, 1) == -1 and session.party[1].current_hp == after, "and not again")
	session.party[1].heal()
	_expect(session.patients() == [session.party[0]], "whoever has tended somebody can do with a rest")
	session.heal_party()
	_expect(session.patients().is_empty() and Tending.can_tend(session.party[0]), "after which it can tend again")


func _friend(species: StringName, healing: StringName) -> CreatureInstance:
	var friend := CreatureInstance.new(ContentCatalog.creature(species), 5)
	friend.learn(healing)
	var techniques := friend.equipped_moves.filter(func(id: StringName) -> bool: return not ContentCatalog.move(id).is_instinct)
	var moves: Array[StringName] = []
	moves.assign(techniques + [healing])
	friend.equip(moves)
	return friend


func _hurt() -> CreatureInstance:
	var friend := CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5)
	friend.current_hp = 1
	return friend


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
