class_name SaveMigrations
extends RefCounted
## Upgrades old save dictionaries one schema version at a time.
##
## When SaveData.VERSION goes from N to N + 1, add `N: _from_N` here. The step
## takes the version N dictionary and returns the version N + 1 dictionary; it
## does not need to set "version". The file may be damaged, so a step must cope
## with missing or wrong values. Never edit a step once it has shipped.

## Schema version -> Callable(Dictionary) -> Dictionary. Empty until the first
## schema change: version 1 is the first save format.
static var steps: Dictionary[int, Callable] = {}


## The dictionary at `target` version, or an empty one if a step is missing.
static func upgrade(data: Dictionary, from_version: int, target: int) -> Dictionary:
	var result := data.duplicate(true)
	for version in range(from_version, target):
		if not steps.has(version):
			return {}
		result = steps[version].call(result)
		result["version"] = version + 1
	return result
