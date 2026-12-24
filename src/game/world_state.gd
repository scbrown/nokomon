class_name WorldState
extends RefCounted
## Lasting facts about this play-through, by stable ID. Values are bool, int or
## String, so a save can hold them without knowing what they mean.

signal changed(key: StringName)

var _facts: Dictionary[StringName, Variant] = {}


func get_fact(key: StringName, default_value: Variant = false) -> Variant:
	return _facts.get(key, default_value)


func set_fact(key: StringName, value: Variant) -> void:
	assert(value is bool or value is int or value is String)
	if _facts.get(key) == value:
		return
	_facts[key] = value
	changed.emit(key)


func encode() -> Dictionary:
	var result := {}
	for key in _facts:
		result[String(key)] = _facts[key]
	return result


static func decode(data: Dictionary) -> WorldState:
	var state := WorldState.new()
	for key in data:
		var value = data[key]
		if value is float and value == floorf(value):
			value = int(value)
		if key is String and (value is bool or value is int or value is String):
			state._facts[StringName(key)] = value
	return state
