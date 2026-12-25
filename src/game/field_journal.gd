class_name FieldJournal
extends RefCounted
## What the player knows about each species, as rules without nodes. Seeing one
## gives its picture, watching it how it lives, battling it or a long way together what
## hurts it, and befriending it the rest. All of it is kept as facts of the world state, so a
## save from before the journal could be read loads as it is.

## Something new was written down, in words for the player.
signal noted(line: String)
## One of this species is seen close by for the first time in this game.
signal sighted(species: StringName)

const ITEM := &"field_journal"
## For growth_words(), in the order of CreatureDefinition.GROWTHS.
const GROWTH_WORDS: Array[String] = ["hardy", "strong", "sturdy", "quick"]

## Every fact is one of these and the ID of the species.
const SEEN := "journal_seen_"
const MET := "journal_met_"
const WATCHED := "journal_watched_"
const BATTLED := "journal_battled_"
const FRIEND := "journal_friend_"
## In how many battles one was on the field, on either side, at most BATTLES_TO_KNOW.
const FOUGHT := "journal_fought_"
## Seconds of walking together, at most TRAVEL_SECONDS.
const TRAVELLED := "journal_travelled_"
const SHELTERED := "journal_sheltered_"
## One was seen close by, and the storyteller has said a line about it. A species can be in the
## journal without that, from a battle or because a friend has grown into it.
const SIGHTED := "journal_sighted_"
## And one of HOURS between the two, such as journal_hours_asleep_mossling.
const HOURS_SEEN := "journal_hours_%s_"

## Where a species was first seen: the ID of a spawn that says where it lives, or
## one of these.
const PLACES: Dictionary[String, String] = {
	"town": "In Brassleaf",
	"forest": "In Fernwood",
	"pool": "At the pool in Fernwood",
	"hollow": "In the Hollow",
	"farms": "At the farms",
	# In saves from before the farms could be walked to.
	"lane": "At the farms",
	"friends": "Among your friends",
	"pond": "At the ice pond, south of Brassleaf",
	"shelter": "In its hiding place in south Fernwood",
}
## How it was met.
const WAYS: Dictionary[String, String] = {
	"company": "It has come with you from the beginning.",
	"came": "It came up to you by itself.",
	"trusted": "You stood still until it let you come near.",
	"reached": "You walked up to it.",
	"charged": "It hunted you and charged.",
	"helped": "You helped it, and it stayed with you.",
	"asleep": "You found it asleep, and let it sleep.",
	"watched": "It came to you while you kept quite still.",
	"ferried": "It rose beside you and took your familiar out onto the water.",
	"leaned": "You leaned on the same boulder, until it rolled away.",
	"taught": "It let your familiar jump along with its young.",
	"followed": "You walked ahead, and it came along behind you.",
	"came_back": "You came back, evening after evening.",
	"herd": "You went with the herd, both of you, to the end of the old path.",
	"grew": "One of your friends grew into it.",
	"rival": "Corin Vale sent it out against you.",
	"guardian": "It stood between you and the spring.",
	"earlier": "You met it before you wrote things down.",
}
## What the time and the weather change for a creature, once the player has seen it do so.
## {time} is a part of the day, or several. It stands in SpawnDefinition.
const HOURS: Dictionary[String, String] = {
	"asleep": "It sleeps {time}.",
	"shelters": "It sits out the rain and does not run then.",
	"climbs": "In the rain it stands on the railway bank, alone.",
	"gentle": "It hunts nobody {time}, and only comes to look.",
	"night": "A wild one is about at night only.",
	"rain": "A wild one is about in the rain only.",
	"ferries": "In the evening it takes small ones across the pond.",
	"glides": "It is faster on wet ground.",
	"waits": "In the evening it sits by the rails, in the rain as well.",
	"soars": "By day it rides the wind where a slope sends it up.",
	"roused": "Rain wakes it, even by day.",
}
const PARTS: Dictionary[WorldClock.Part, String] = {
	WorldClock.Part.MORNING: "by day", WorldClock.Part.EVENING: "in the evening", WorldClock.Part.NIGHT: "at night",
}
const NOT_MET := "Only from a distance so far."
## After so much walking with a friend in the party the player knows what hurts it, too.
## So a page can be filled without a battle by whoever wins friends without one.
const TRAVEL_SECONDS := 180
## After so many battles against or beside one the player can tell its temper.
const BATTLES_TO_KNOW := 3

const RARITIES: Dictionary[CreatureDefinition.Rarity, String] = {
	CreatureDefinition.Rarity.COMMON: "Common",
	CreatureDefinition.Rarity.UNCOMMON: "Not common",
	CreatureDefinition.Rarity.RARE: "Rare",
}
## Every habitat that a CreatureDefinition may name.
const HABITATS: Dictionary[StringName, String] = {
	&"clearing": "in clearings",
	&"dark_grove": "in dark groves",
	&"dry_grass": "in dry grass",
	&"farmland": "on farmland",
	&"field": "on ploughed fields",
	&"forest": "in the forest",
	&"hedge": "in hedges",
	&"hollow": "in the Hollow",
	&"pasture": "on pastures",
	&"path": "on old paths",
	&"pool": "by still pools",
	&"railway": "by the railway",
	&"ruins": "in ruins",
	&"spring": "at the spring",
	&"town": "in the town",
	&"water": "by cold water",
}

## Friendships that a feature made without a battle, in saves from before the journal.
const OLD_FRIENDS: Dictionary[StringName, StringName] = {&"brackenewt_joined": &"brackenewt"}
const OLD_BATTLES: Dictionary[StringName, StringName] = {
	&"rival_beaten": &"corin_vale", &"guardian_calmed": &"hollow_guardian",
}

var _facts: WorldState


func _init(world_state: WorldState) -> void:
	_facts = world_state


# --- Reading ------------------------------------------------------------------


func has_seen(species: StringName) -> bool:
	return not str(_fact(SEEN, species, "")).is_empty()


func has_sighted(species: StringName) -> bool:
	return _fact(SIGHTED, species, false) == true


func has_met(species: StringName) -> bool:
	return not str(_fact(MET, species, "")).is_empty()


func has_watched(species: StringName) -> bool:
	return _fact(WATCHED, species, false) == true


func has_battled(species: StringName) -> bool:
	return _fact(BATTLED, species, false) == true


func travelled(species: StringName) -> int:
	return int(_fact(TRAVELLED, species, 0))


## What hurts it, from a battle or from a long way together.
func knows_what_hurts(species: StringName) -> bool:
	return has_battled(species) or travelled(species) >= TRAVEL_SECONDS


## How it goes about a battle. The guardian is battled once and never again, so that is
## enough for it.
func knows_temper(species: StringName) -> bool:
	return battles(species) >= BATTLES_TO_KNOW or (has_battled(species) and not can_befriend(species))


## In a save from before they were counted there was at least one.
func battles(species: StringName) -> int:
	return maxi(int(_fact(FOUGHT, species, 0)), int(has_battled(species)))


func has_befriended(species: StringName) -> bool:
	return _fact(FRIEND, species, false) == true


## Whether it was seen asleep in its hiding place.
func has_sheltered(species: StringName) -> bool:
	return _fact(SHELTERED, species, false) == true


## Nothing is left to learn. Nobody befriends a species that never joins anyone, so
## its page is full without that.
func is_full(species: StringName) -> bool:
	return has_watched(species) and knows_what_hurts(species) and (
		has_befriended(species) or not can_befriend(species)
	)


func where(species: StringName) -> String:
	var place := str(_fact(SEEN, species, ""))
	var spawn := ContentCatalog.spawn(StringName(place))
	if spawn != null and not spawn.whereabouts.is_empty():
		return spawn.whereabouts[0].to_upper() + spawn.whereabouts.substr(1)
	return PLACES.get(place, PLACES["forest"])


func how(species: StringName) -> String:
	return WAYS.get(str(_fact(MET, species, "")), NOT_MET)


func has_seen_hour(species: StringName, habit: String) -> bool:
	return _fact(HOURS_SEEN % habit, species, false) == true


## What the player has seen the hours and the rain do to it, or "".
func hours(species: StringName) -> String:
	var lines: PackedStringArray = []
	for habit in HOURS:
		if has_seen_hour(species, habit):
			lines.append(_hour_line(species, habit))
	return " ".join(lines)


## The words for one of HOURS, with the times of the first spawn that says them.
static func _hour_line(species: StringName, habit: String) -> String:
	var times: PackedStringArray = []
	for spawn in ContentCatalog.spawns():
		if spawn.creature != species or not times.is_empty():
			continue
		var flags := spawn.sleeps if habit == "asleep" else spawn.gentle
		for part in PARTS:
			if flags & (1 << part) != 0:
				times.append(PARTS[part])
	return HOURS[habit].replace("{time}", " and ".join(times))


func seen_count() -> int:
	return pages().filter(func(species: CreatureDefinition) -> bool: return has_seen(species.id)).size()


## All species in the order in which a player can meet them, each followed by what
## it grows into.
static func pages() -> Array[CreatureDefinition]:
	var first := ContentCatalog.creatures().filter(
		func(species: CreatureDefinition) -> bool: return form_before(species.id) == null
	)
	first.sort_custom(func(one: CreatureDefinition, other: CreatureDefinition) -> bool:
		var levels := [_first_level(one.id), _first_level(other.id)]
		return one.id < other.id if levels[0] == levels[1] else levels[0] < levels[1]
	)
	var result: Array[CreatureDefinition] = []
	for species: CreatureDefinition in first:
		while species != null and not result.has(species):
			result.append(species)
			species = ContentCatalog.creature(species.evolves_to)
	return result


## What grows into this species, or null.
static func form_before(species: StringName) -> CreatureDefinition:
	for other in ContentCatalog.creatures():
		if other.evolves_to == species:
			return other
	return null


## Whether one can become a friend: by food or help, by growing up, or because it
## comes along from the beginning.
static func can_befriend(species: StringName) -> bool:
	if ContentCatalog.creature(species).recruitment != null or form_before(species) != null:
		return true
	return _first_level(species) == 0


## How rare a species is and where it lives, in words.
static func home_of(species: CreatureDefinition) -> String:
	var places: PackedStringArray = species.habitat.map(func(id: StringName) -> String: return HABITATS[id])
	return "%s, %s." % [RARITIES[species.rarity], " and ".join(places)]


## How it grows, in words and without numbers: where it grows most beyond the even growth, and
## where least, each against its own even growth.
static func growth_words(species: CreatureDefinition) -> String:
	var leaning := _leaning(species)
	if leaning.is_empty():
		return "It grows evenly."
	return "It grows %s rather than %s." % [" and ".join(leaning[0]), " and ".join(leaning[1])]


## The same, short enough to stand beside a heading of the journal.
static func growth_line(species: CreatureDefinition) -> String:
	var leaning := _leaning(species)
	if leaning.is_empty():
		return "Grows evenly"
	return "Grows %s, not %s" % [" and ".join(leaning[0]), " and ".join(leaning[1])]


## The words for where it grows most and where least, or empty if it grows about evenly.
static func _leaning(species: CreatureDefinition) -> Array[PackedStringArray]:
	var growth := species.growth()
	var leaning: Array[float] = []
	for index in growth.size():
		var even := CreatureDefinition.EVEN_GROWTH[index]
		leaning.append(float(growth[index] - even) * 10.0 / even)
	var most: float = leaning.max()
	var least: float = leaning.min()
	if most - least < 1.0:
		return []
	var more: PackedStringArray = []
	var less: PackedStringArray = []
	for index in leaning.size():
		if leaning[index] == most:
			more.append(GROWTH_WORDS[index])
		elif leaning[index] == least:
			less.append(GROWTH_WORDS[index])
	return [more, less]


## The affinities whose techniques hurt it more than others.
static func hurt_by(species: CreatureDefinition) -> Array[AffinityDefinition]:
	return ContentCatalog.affinities().filter(func(affinity: AffinityDefinition) -> bool:
		return BattleRules.effectiveness_against(affinity.id, species) > 1.0
	)


## The affinities whose techniques hurt it less than others.
static func resists(species: CreatureDefinition) -> Array[AffinityDefinition]:
	return ContentCatalog.affinities().filter(func(affinity: AffinityDefinition) -> bool:
		return BattleRules.effectiveness_against(affinity.id, species) < 1.0
	)


## The decisions that were made, in the order of the story.
func decisions() -> Array[DecisionDefinition]:
	return ContentCatalog.decisions().filter(
		func(decision: DecisionDefinition) -> bool: return decision.is_made(_facts)
	)


## Whether this one who once was has been seen, see SpiritSights.
func has_seen_spirit(id: StringName) -> bool:
	return _facts.get_fact(ContentCatalog.spirit(id).fact()) == true


## Those who were seen, and nobody else: the journal does not say that there are more.
func spirits() -> Array[SpiritDefinition]:
	return ContentCatalog.spirits().filter(func(spirit: SpiritDefinition) -> bool: return has_seen_spirit(spirit.id))


# --- Writing ------------------------------------------------------------------


## `place` is a spawn ID or a key of PLACES. Only the first sight counts.
func note_seen(species: StringName, place: String) -> void:
	if not has_seen(species):
		_facts.set_fact(SEEN + species, place)
		noted.emit("New in your Field Journal: %s." % _name(species))
	note_sighted(species)


## One is close by, whether the journal knows it already or not.
func note_sighted(species: StringName) -> void:
	if not has_sighted(species):
		_facts.set_fact(SIGHTED + species, true)
		sighted.emit(species)


## For a save from before anything was said about them: whoever is in the journal is known,
## except `unknown`, whom the player can have as a friend without ever having seen one.
func forget_first_sights(unknown: Array[StringName] = []) -> void:
	for species in pages():
		if has_seen(species.id) and species.id not in unknown:
			_facts.set_fact(SIGHTED + species.id, true)


## `way` is a key of WAYS. Only the first meeting counts.
func note_met(species: StringName, way: String) -> void:
	assert(WAYS.has(way))
	if not has_met(species):
		_facts.set_fact(MET + species, way)


func note_watched(species: StringName) -> void:
	if not has_watched(species):
		_facts.set_fact(WATCHED + species, true)
		noted.emit("Field Journal: you have noted how %s lives." % _name(species))
		_tell_if_full(species)


func note_sheltered(species: StringName) -> void:
	if not has_sheltered(species):
		_facts.set_fact(SHELTERED + species, true)
		noted.emit("Field Journal: you know now where %s sleeps." % _name(species))


## `habit` is a key of HOURS. The page is as full without it, so nobody has to wait for
## the night or the rain.
func note_hour(species: StringName, habit: String) -> void:
	assert(HOURS.has(habit))
	if not has_seen_hour(species, habit):
		_facts.set_fact(HOURS_SEEN % habit + species, true)
		noted.emit("Field Journal, %s: %s" % [_name(species), _hour_line(species, habit)])


## Everybody who stood on the field, on either side. `place` is where, as in
## ExplorationWorld.battle_place().
func note_battle(fighters: Array[CreatureInstance], opponents: Array[CreatureInstance], kind: BattleState.Kind, place: String) -> void:
	var ways := {BattleState.Kind.RIVAL: "rival", BattleState.Kind.GUARDIAN: "guardian"}
	var learned: Array[StringName] = []
	# Before this battle. Two of a kind tell no more than one.
	var before: Dictionary[StringName, int] = {}
	for creature: CreatureInstance in opponents + fighters:
		var species := creature.definition.id
		if not before.has(species):
			before[species] = BATTLES_TO_KNOW if knows_temper(species) else battles(species)
		if opponents.has(creature):
			if not has_seen(species):
				_facts.set_fact(SEEN + species, place)
			note_met(species, ways.get(kind, "reached"))
		if not has_battled(species):
			var is_new := not knows_what_hurts(species)
			_facts.set_fact(BATTLED + species, true)
			if is_new:
				learned.append(species)
	_tell_what_hurts(learned)
	var tempers: Array[StringName] = []
	for species in before:
		if before[species] >= BATTLES_TO_KNOW:
			continue
		_facts.set_fact(FOUGHT + species, before[species] + 1)
		if knows_temper(species):
			tempers.append(species)
	if not tempers.is_empty():
		noted.emit("Field Journal: you can tell the temper of %s." % " and ".join(tempers.map(_name)))


## `party` has walked together for so many seconds more. Returns whether that has taught
## the player something.
func note_travel(party: Array[CreatureInstance], seconds: int) -> bool:
	# Two of a kind tell no more than one.
	var together: Dictionary[StringName, bool] = {}
	for friend in party:
		together[friend.definition.id] = true
	var learned: Array[StringName] = []
	for species in together:
		if knows_what_hurts(species):
			continue
		_facts.set_fact(TRAVELLED + species, mini(travelled(species) + seconds, TRAVEL_SECONDS))
		if knows_what_hurts(species):
			learned.append(species)
	_tell_what_hurts(learned)
	return not learned.is_empty()


func _tell_what_hurts(learned: Array[StringName]) -> void:
	var names: PackedStringArray = learned.map(_name)
	if not names.is_empty():
		var whom := " and ".join(names) if names.size() < 3 else "%d kinds of creatures" % names.size()
		noted.emit("Field Journal: you have noted what hurts %s." % whom)
	for species in learned:
		_tell_if_full(species)


## Call this with everybody who belongs to the player, as often as you like. Who
## lives with a creature also knows how it lives.
func note_friends(friends: Array[CreatureInstance]) -> void:
	if seen_count() == 0:
		_catch_up()
	for friend in friends:
		_note_friend(friend.definition.id, _way_of_friend(friend.definition))


func _note_friend(species: StringName, way: String, place := "") -> void:
	if has_befriended(species):
		return
	if not has_seen(species):
		if place.is_empty():
			place = {"company": "town", "helped": "pool", "grew": "friends"}.get(way, "forest")
		_facts.set_fact(SEEN + species, place)
	note_met(species, way)
	_facts.set_fact(WATCHED + species, true)
	_facts.set_fact(FRIEND + species, true)
	_tell_if_full(species)


## For a friend who does not come along, but stays where it lives.
func note_friend_who_stays(species: StringName, way: String) -> void:
	_note_friend(species, way)


## For a friend whom nobody has written about before.
static func _way_of_friend(definition: CreatureDefinition) -> String:
	if form_before(definition.id) != null:
		return "grew"
	if definition.recruitment == null:
		return "company"
	if definition.observation != null or definition.recruitment.kind == RecruitmentCondition.Kind.OBSERVE:
		return "watched"
	return "helped" if definition.recruitment.kind == RecruitmentCondition.Kind.HELP else "earlier"


## What an older save tells about friendships and battles. Only for a journal that
## is still empty: in any other, a friendship may have come without a battle.
func _catch_up() -> void:
	for spawn in ContentCatalog.spawns():
		if _facts.get_fact(spawn.fact()):
			_note_friend(spawn.creature, "earlier", spawn.id)
			_facts.set_fact(BATTLED + spawn.creature, true)
	for fact in OLD_FRIENDS:
		if _facts.get_fact(fact):
			_note_friend(OLD_FRIENDS[fact], "helped")
	for fact in OLD_BATTLES:
		if not _facts.get_fact(fact):
			continue
		var encounter := ContentCatalog.encounter(OLD_BATTLES[fact])
		var is_guardian := encounter.kind == BattleState.Kind.GUARDIAN
		for opponent in encounter.creatures:
			if not has_seen(opponent.species):
				_facts.set_fact(SEEN + opponent.species, "hollow" if is_guardian else "town")
			note_met(opponent.species, "guardian" if is_guardian else "rival")
			_facts.set_fact(BATTLED + opponent.species, true)
			if is_guardian:
				_facts.set_fact(WATCHED + opponent.species, true)


func _tell_if_full(species: StringName) -> void:
	if is_full(species):
		noted.emit("The page of %s is full. You press a leaf into it." % _name(species))


func _fact(kind: String, species: StringName, default_value: Variant) -> Variant:
	return _facts.get_fact(StringName(kind + species), default_value)


static func _name(species: StringName) -> String:
	return ContentCatalog.creature(species).species_name


## The lowest level at which one is met in the world; 0 for whoever comes along from
## the beginning.
static func _first_level(species: StringName) -> int:
	var levels: Array[int] = []
	for spawn in ContentCatalog.spawns():
		if spawn.creature == species:
			levels.append(spawn.lowest_level)
	for encounter in ContentCatalog.encounters():
		if encounter.kind == BattleState.Kind.GUARDIAN:
			for opponent in encounter.creatures:
				if opponent.species == species:
					levels.append(opponent.level)
	return levels.min() if not levels.is_empty() else 0


func note_spirit(id: StringName) -> void:
	if not has_seen_spirit(id):
		_facts.set_fact(ContentCatalog.spirit(id).fact(), true)
		noted.emit("New in your Field Journal: %s." % ContentCatalog.spirit(id).title)
