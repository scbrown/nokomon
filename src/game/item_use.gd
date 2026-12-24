class_name ItemUse
extends RefCounted
## What USE in the satchel answers, as rules without nodes. Cosmetics and the Field
## Journal are not here: each opens a screen of its own. Nor is the Doctor's Letter, which is
## read in the dialogue box. An answer fits into one row of the satchel, like a line of the
## StoryGuide.

const COMPASS := &"wayfinder_compass"
const WHISTLE := &"signal_whistle"
const LETTER := &"clinic_letter"

## All old paths come together at the spring behind the Hollow.
const SPRING := Vector2(2721, 513)
const AT_SPRING := 200.0
## By eighths of a turn, clockwise.
const DIRECTIONS: Array[String] = [
	"east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east",
]


## Empty for an item without a use.
static func answer(item: InventoryItemDefinition, world_state: WorldState, player_position: Vector2) -> String:
	if item.category == InventoryItemDefinition.Category.TREATS:
		return _whom_to_offer(world_state)
	match item.id:
		COMPASS:
			return _point_to_spring(player_position)
		WHISTLE:
			var does := "puts its nose to the ground" if world_state.get_fact(Familiar.TRACK_FACT) else "pricks up both ears"
			return "You blow the whistle. %s %s." % [WaterDecision.familiar_name(world_state), does]
	return ""


## Names somebody who takes food: first those who can join only once, then the ones
## who always come again, then the ones on the way before those at the farms beside it, and
## the weakest and nearest to the town before the others.
static func _whom_to_offer(world_state: WorldState) -> String:
	var here := ContentCatalog.spawns().filter(func(spawn: SpawnDefinition) -> bool:
		var is_free: bool = spawn.always_another or not world_state.get_fact(spawn.fact())
		var has_come: bool = spawn.after.is_empty() or world_state.get_fact(ContentCatalog.spawn(spawn.after).fact())
		return is_free and has_come and takes_food(ContentCatalog.creature(spawn.creature))
	)
	here.sort_custom(func(one: SpawnDefinition, other: SpawnDefinition) -> bool:
		var ranks := [one, other].map(func(spawn: SpawnDefinition) -> float:
			var aside := 500000.0 * int(ExplorationWorld.is_at_farms(spawn.position))
			return 1000000.0 * int(spawn.always_another) + aside + 10000.0 * spawn.lowest_level + spawn.position.x
		)
		return ranks[0] < ranks[1]
	)
	var spawn: SpawnDefinition = here[0]
	var creature := ContentCatalog.creature(spawn.creature)
	var who := "the %s %s" % [creature.species_name, spawn.whereabouts]
	if creature.recruitment.kind == RecruitmentCondition.Kind.CALM_THEN_TREAT:
		return "Tire %s first, then offer it." % who
	return "Hold it out to %s." % who


static func takes_food(creature: CreatureDefinition) -> bool:
	return creature.recruitment != null and creature.recruitment.kind in [
		RecruitmentCondition.Kind.TREAT, RecruitmentCondition.Kind.CALM_THEN_TREAT,
	]


static func _point_to_spring(place: Vector2) -> String:
	if ClinicInside.area_at(place) != ClinicInside.Area.OUTSIDE:
		place = ExplorationWorld.CLINIC_DOOR
	elif DenInside.has_place(place):
		place = DenInside.STUMP
	elif GladeInside.has_place(place):
		place = GladeInside.DOOR
	elif PondInside.has_place(place):
		place = PondInside.DOOR
	elif FenInside.has_place(place):
		place = FenInside.DOOR
	elif IcehouseInside.has_place(place):
		place = IcehouseInside.DOOR
	if ExplorationWorld.is_at_farms(place) and FarmsLayout.is_in(place, FarmsLayout.OLD_PATH):
		return "The needle swings north and south. An old path runs right here."
	if place.distance_to(SPRING) < AT_SPRING:
		return "The needle spins. The old paths meet here, at the spring."
	var eighth := posmod(roundi(place.angle_to_point(SPRING) / (TAU / 8)), 8)
	if place.x >= ExplorationWorld.HOLLOW_X:
		return "The needle stirs. An old path goes on to the %s." % DIRECTIONS[eighth]
	return "The needle points %s, toward the oldest paths." % DIRECTIONS[eighth]
