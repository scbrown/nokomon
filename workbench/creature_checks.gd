extends RefCounted
## What every creature must have and keep. The tests hold all creatures to these rules,
## and the workbench shows them for one: there is no second list of them.
##
##     const Checks := preload("res://workbench/creature_checks.gd")
##     for problem in Checks.problems(creature):
##
## Each problem is one line for the maker of the creature, and says what to do about it.
## Nothing here is part of the exported game.

const POSES: Array[StringName] = [&"windup", &"strike", &"hit", &"instinct", &"spent"]
const POINTS: Dictionary[StringName, String] = {&"head": "a hat", &"neck": "a scarf"}
const BEHAVIORS: Array[String] = ["curious", "wary", "aggressive"]
## The species name is the first name of a friend, and boxes for names have this much room.
const LONGEST_NAME := 12
## On the card of a battle, in pixels of its view.
const CARD_WIDTH := 86
const LEVELS := 20
## In every party from the start, see main.gd.
const STARTER := &"ampust"
const INK := Color("#172422")
## Of the pixels at the edge of a key frame, how many are outline.
const MIN_OUTLINE := 0.88
## Of the pixels of a picture, how many differ between two poses.
const MIN_DIFFERENCE := 0.08
## How it moves in battle, where it has frames for that: how few and how many different
## ones. What each is for is in docs/book/src/making/battle-animation.md.
const MOTIONS: Dictionary[StringName, Array] = {
	&"stance": [4, 6], &"calm": [2, 2], &"back": [2, 4],
	&"windup": [2, 4], &"strike": [2, 4], &"hit": [2, 4], &"instinct": [2, 4], &"spent": [2, 4],
}
## Only for a creature that waits for a blow: how it goes down, once, and how it stays there.
const WAITING: Dictionary[StringName, Array] = {&"lower": [2, 4], &"waiting": [2, 4]}
## Of the two outlines together, how much only one has: standing ready is seen from the
## black shape alone.
const MIN_STANCE := 0.2
## A motion that must be over by then, because the creature does something else, and one
## that must have come to its last frame, in seconds.
const OVER_AFTER: Dictionary[StringName, float] = {
	&"back": BattleActor.RETURN_SECONDS, &"hit": BattleActor.RECOIL_SECONDS,
}
const THERE_AFTER: Dictionary[StringName, float] = {&"windup": 0.3, &"strike": BattleActor.DASH_SECONDS, &"spent": 0.3}


## Everything that is wrong or missing.
static func problems(creature: CreatureDefinition) -> Array[String]:
	return (
		words(creature) + numbers(creature) + growth(creature) + pictures(creature)
		+ places(creature) + call_of(creature) + meeting(creature)
	)


## Of a file that may not even load: which of the files it names are missing.
static func missing_files(path: String) -> Array[String]:
	var result: Array[String] = []
	for file in named_files(path):
		if not FileAccess.file_exists(file) and not ResourceLoader.exists(file):
			result.append("%s is missing, and this creature names it" % file)
	return result


static func named_files(path: String) -> Array[String]:
	var result: Array[String] = []
	for entry in ResourceLoader.get_dependencies(path):
		# "uid::type::path" or only the path.
		result.append(entry.get_slice("::", entry.get_slice_count("::") - 1))
	return result


static func has_id_of_its_file(content: Resource) -> bool:
	return String(content.id).to_lower() == content.resource_path.get_file().get_basename()


# --- What is written about it ---


static func words(creature: CreatureDefinition) -> Array[String]:
	var result: Array[String] = []
	if not has_id_of_its_file(creature):
		result.append("its ID is '%s', but its file is %s" % [creature.id, creature.resource_path.get_file()])
	if creature.species_name.is_empty():
		result.append("no name: fill in species_name")
	elif creature.species_name.length() > LONGEST_NAME:
		result.append("the name has %d letters, and there is room for %d" % [creature.species_name.length(), LONGEST_NAME])
	elif BattleArt.text_width(creature.species_name) > CARD_WIDTH:
		result.append("the name is too wide for its card in a battle")
	for other in ContentCatalog.creatures():
		if other.id != creature.id and other.species_name == creature.species_name:
			result.append("%s is called %s too" % [other.id, other.species_name])
	if creature.species_text.is_empty():
		result.append("no words about it: fill in species_text")
	if creature.habits.is_empty():
		result.append("the journal cannot tell how it lives: fill in habits")
	if creature.diet.is_empty():
		result.append("the journal cannot tell what it eats: fill in diet")
	if creature.habitat.is_empty():
		result.append("no habitat: fill in where it lives")
	for place in creature.habitat:
		if not FieldJournal.HABITATS.has(place):
			result.append("the journal has no words for the habitat '%s': add them to HABITATS in field_journal.gd" % place)
	return result


# --- Its numbers and moves ---


static func numbers(creature: CreatureDefinition) -> Array[String]:
	var result: Array[String] = []
	for affinity in creature.affinities():
		if ContentCatalog.affinity(affinity) == null:
			result.append("there is no affinity '%s'" % affinity)
	if creature.base_exp < 420 or creature.base_exp > 800:
		result.append("base_exp is %d, and has to be from 420 to 800" % creature.base_exp)
	for statistic: String in ["base_max_hp", "attack", "defense", "speed"]:
		if creature.get(statistic) <= 0:
			result.append("%s has to be more than 0" % statistic)
	for statistic in CreatureDefinition.GROWTHS:
		if creature.get(statistic) <= 0:
			result.append("%s has to be more than 0" % statistic)
	if creature.growth_sum() != CreatureDefinition.GROWTH_SUM:
		result.append("its growth comes to %d in ten levels, and has to come to %d, like everybody's: take from one what you give another" % [
			creature.growth_sum(), CreatureDefinition.GROWTH_SUM,
		])
	if creature.behavior not in BEHAVIORS:
		result.append("there is no behavior '%s', only %s" % [creature.behavior, ", ".join(BEHAVIORS)])
	if ContentCatalog.temper(creature.temper) == null:
		result.append("no temper: there is no '%s' in src/data/tempers" % creature.temper)
	if ContentCatalog.creature_trait(creature.trait_id) == null:
		result.append("no trait: there is no '%s' in src/data/traits" % creature.trait_id)
	if not creature.adaptation_id.is_empty() and ContentCatalog.adaptation(creature.adaptation_id) == null:
		result.append("there is no adaptation '%s' for the familiar" % creature.adaptation_id)
	if creature.recruitment != null and not ContentCatalog.recruitment_conditions().has(creature.recruitment):
		result.append("recruitment has to be a file of src/data/recruitment")
	if creature.observation != null:
		if not ContentCatalog.recruitment_conditions().has(creature.observation):
			result.append("observation has to be a file of src/data/recruitment")
		if creature.observation.kind != RecruitmentCondition.Kind.OBSERVE:
			result.append("observation has to be of the kind that is watched")
	return result + _moves(creature)


static func _moves(creature: CreatureDefinition) -> Array[String]:
	var result: Array[String] = []
	for move_id in creature.learnset:
		if ContentCatalog.move(move_id) == null:
			result.append("it learns '%s', and there is no such move" % move_id)
		if creature.learnset[move_id] < 1:
			result.append("it learns '%s' at level %d; the first level is 1" % [move_id, creature.learnset[move_id]])
	var first := creature.moves_by(1)
	if first.size() != 4 or techniques_in(first) != 3:
		result.append("at level 1 it has to know three techniques and one Instinct, and knows %d and %d" % [
			techniques_in(first), first.size() - techniques_in(first),
		])
		return result
	if creature.learnset.size() - 4 not in [1, 2]:
		result.append("it has to learn one or two more moves later, and learns %d" % (creature.learnset.size() - 4))
	for level in range(1, LEVELS + 1):
		var equipped := CreatureInstance.new(creature, level).equipped_moves
		if equipped.size() != 4 or techniques_in(equipped) != 3:
			result.append("at level %d it cannot equip three techniques and one Instinct" % level)
			break
	return result


## How many of these moves are techniques.
static func techniques_in(move_ids: Array[StringName]) -> int:
	return move_ids.filter(func(id: StringName) -> bool:
		return ContentCatalog.move(id) != null and not ContentCatalog.move(id).is_instinct
	).size()


static func growth(creature: CreatureDefinition) -> Array[String]:
	var result: Array[String] = []
	if creature.evolves_to.is_empty():
		if creature.evolution_level != 0:
			result.append("it evolves at level %d, but evolves_to is empty" % creature.evolution_level)
		return result
	var form := ContentCatalog.creature(creature.evolves_to)
	if form == null:
		result.append("it evolves into '%s', and there is no such creature" % creature.evolves_to)
	elif form.id == creature.id:
		result.append("it evolves into itself")
	elif form.trait_id != creature.trait_id:
		result.append("%s, into which it evolves, has to have the same trait" % form.species_name)
	elif not keeps_shape(creature, form):
		result.append("%s, into which it evolves, has to grow the way it does, only more so" % form.species_name)
	if creature.evolution_level <= 1:
		result.append("it evolves, but evolution_level is %d" % creature.evolution_level)
	return result


## `form` grows where `young` grows more than the even growth, and less where it grows less, each
## at least as far from even, and all together further.
static func keeps_shape(young: CreatureDefinition, form: CreatureDefinition) -> bool:
	var young_growth := young.growth()
	var form_growth := form.growth()
	var further := 0
	for index in CreatureDefinition.EVEN_GROWTH.size():
		var even := CreatureDefinition.EVEN_GROWTH[index]
		var before := young_growth[index] - even
		var after := form_growth[index] - even
		if before * after < 0 or absi(after) < absi(before):
			return false
		further += absi(after) - absi(before)
	return further > 0


# --- Its pictures ---


static func pictures(creature: CreatureDefinition) -> Array[String]:
	var result: Array[String] = []
	if creature.battle_texture == null:
		result.append("no picture: battle_texture is empty")
		return result
	var rest := image_of(creature.battle_texture)
	if rest.is_invisible():
		result.append("the picture is empty")
		return result
	if rest.detect_alpha() == Image.ALPHA_NONE:
		result.append("the picture has no clear background")
	# A large picture drawn by hand rests on one frame, and is moved for its poses.
	var is_moved := CreaturePortrait.is_hand_drawn(creature)
	if not is_moved:
		result.append_array(_idle(creature, rest))
	if is_moved and creature.battle_poses.is_empty():
		return result
	var seen: Array[Image] = [rest]
	var seen_as: Array[String] = ["the resting picture"]
	for pose in POSES:
		if creature.battle_poses.get(pose) == null:
			result.append("no picture for the pose %s" % pose)
			continue
		var image := image_of(creature.battle_poses[pose])
		if image.get_size() != rest.get_size():
			result.append("the pose %s is %d x %d pixels, and the resting picture %d x %d" % [
				pose, image.get_width(), image.get_height(), rest.get_width(), rest.get_height(),
			])
			continue
		if image.is_invisible():
			result.append("the picture for the pose %s is empty" % pose)
			continue
		if image.get_used_rect().end.y != rest.get_used_rect().end.y:
			result.append("in the pose %s its feet are not on the ground" % pose)
		var outline := outline_of(image)
		if outline < MIN_OUTLINE:
			result.append("the pose %s has an outline around %d of 100 pixels of its edge, and needs %d" % [pose, outline * 100, MIN_OUTLINE * 100])
		if empty_row(image) >= 0:
			result.append("the pose %s has a gap in row %d" % [pose, empty_row(image)])
		for index in seen.size():
			if difference(image, seen[index]) < MIN_DIFFERENCE:
				result.append("the pose %s looks like %s" % [pose, seen_as[index]])
		seen.append(image)
		seen_as.append("the pose %s" % pose)
	if creature.battle_motion != null:
		result.append_array(_motion(creature, rest))
	return result


## The frames between the key frames, and how it stands while a battle goes on.
static func _motion(creature: CreatureDefinition, rest: Image) -> Array[String]:
	var result: Array[String] = []
	var checked := {}
	var wanted := MOTIONS.duplicate()
	if WAITING.keys().any(creature.battle_motion.has_animation):
		wanted.merge(WAITING)
	for name in wanted:
		if not creature.battle_motion.has_animation(name):
			result.append("battle_motion has no '%s'" % name)
			continue
		var pictures_of_it := {}
		var before: Image = null
		var seconds := 0.0
		var last := creature.battle_motion.get_frame_count(name) - 1
		for frame in last + 1:
			var called := "frame %d of '%s'" % [frame + 1, name]
			var texture := creature.battle_motion.get_frame_texture(name, frame)
			var image := image_of(texture)
			if not pictures_of_it.has(texture) and before != null and before.get_data() == image.get_data():
				result.append("%s is the same as the one before" % called)
			before = image
			pictures_of_it[texture] = true
			if frame == last and THERE_AFTER.has(name) and seconds > THERE_AFTER[name] + 0.001:
				result.append("'%s' comes to its last frame after %.2f seconds, and has %.2f" % [name, seconds, THERE_AFTER[name]])
			seconds += creature.battle_motion.get_frame_duration(name, frame) / creature.battle_motion.get_animation_speed(name)
			if name in [&"stance", &"waiting"] and outlines_differ(image, rest) < MIN_STANCE:
				result.append("the outline of %s is too much like the one at rest" % called)
			if not checked.has(texture):
				checked[texture] = true
				result.append_array(_drawn_well(image, rest, called))
		if OVER_AFTER.has(name) and seconds > OVER_AFTER[name] + 0.001:
			result.append("'%s' takes %.2f seconds, and has %.2f" % [name, seconds, OVER_AFTER[name]])
		if pictures_of_it.size() < wanted[name][0] or pictures_of_it.size() > wanted[name][1]:
			result.append("'%s' has %d frames, and needs %d to %d" % [name, pictures_of_it.size(), wanted[name][0], wanted[name][1]])
	return result


static func _drawn_well(image: Image, rest: Image, called: String) -> Array[String]:
	var result: Array[String] = []
	if image.get_size() != rest.get_size():
		return ["%s is not as large as the resting picture" % called]
	if image.is_invisible():
		return ["%s is empty" % called]
	if image.get_used_rect().end.y != rest.get_used_rect().end.y:
		result.append("on %s its feet are not on the ground" % called)
	if outline_of(image) < MIN_OUTLINE:
		result.append("%s has an outline around %d of 100 pixels of its edge, and needs %d" % [called, outline_of(image) * 100, MIN_OUTLINE * 100])
	if empty_row(image) >= 0:
		result.append("%s has a gap in row %d" % [called, empty_row(image)])
	return result


## Of all pixels that at least one of the two covers, the share that the other leaves empty.
static func outlines_differ(a: Image, b: Image) -> float:
	var either := 0
	var one := 0
	for y in a.get_height():
		for x in a.get_width():
			var in_a := a.get_pixel(x, y).a > 0.0
			var in_b := b.get_pixel(x, y).a > 0.0
			either += int(in_a or in_b)
			one += int(in_a != in_b)
	return float(one) / maxi(either, 1)


static func _idle(creature: CreatureDefinition, rest: Image) -> Array[String]:
	var result: Array[String] = []
	var idle := creature.battle_idle
	if idle == null or not idle.has_animation(&"idle") or idle.get_frame_count(&"idle") < 2:
		result.append("it does not move at rest: battle_idle needs two frames named idle")
		return result
	var before: Image = null
	for frame in idle.get_frame_count(&"idle"):
		if idle.get_frame_texture(&"idle", frame) == null:
			result.append("resting frame %d has no picture" % (frame + 1))
			continue
		var image := image_of(idle.get_frame_texture(&"idle", frame))
		if image.get_size() != rest.get_size():
			result.append("resting frame %d is not as large as the first" % (frame + 1))
			continue
		if image.get_used_rect().end.y != rest.get_used_rect().end.y:
			result.append("on resting frame %d its feet are not on the ground" % (frame + 1))
		if empty_row(image) >= 0:
			result.append("resting frame %d has a gap in row %d" % [frame + 1, empty_row(image)])
		if before != null and before.get_data() == image.get_data():
			result.append("resting frame %d is the same as the one before" % (frame + 1))
		before = image
	return result


## Always with the same kind of pixels, so that two pictures can be compared.
static func image_of(texture: Texture2D) -> Image:
	var image := texture.get_image()
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	return image


## The first row without a pixel between its head and its feet, or -1.
static func empty_row(image: Image) -> int:
	var used := image.get_used_rect()
	for y in range(used.position.y, used.end.y):
		if image.get_region(Rect2i(0, y, image.get_width(), 1)).is_invisible():
			return y
	return -1


## The share of the pixels at its edge that are ink.
static func outline_of(image: Image) -> float:
	var edge := 0
	var ink := 0
	var whole := Rect2i(Vector2i.ZERO, image.get_size())
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a == 0.0:
				continue
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next := Vector2i(x, y) + step
				if not whole.has_point(next) or image.get_pixelv(next).a == 0.0:
					edge += 1
					ink += int(image.get_pixel(x, y).is_equal_approx(INK))
					break
	return float(ink) / edge


## The share of the pixels that differ between two pictures of one size.
static func difference(a: Image, b: Image) -> float:
	var count := 0
	for y in a.get_height():
		for x in a.get_width():
			count += int(a.get_pixel(x, y) != b.get_pixel(x, y))
	return float(count) / (a.get_width() * a.get_height())


# --- Where it wears something ---


## Whoever can be a friend can be dressed. The guardian wears nothing.
static func places(creature: CreatureDefinition) -> Array[String]:
	var result: Array[String] = []
	if creature.battle_texture == null or not can_befriend(creature):
		return result
	for point: StringName in POINTS:
		if AttachmentPoints.point(creature.id, &"idle", 0, point) == null:
			result.append("no place for %s: the point '%s' is not in assets/gen/creature_points.json" % [POINTS[point], point])
			continue
		for picture: Array in _pictures_with_points(creature):
			result.append_array(_place(creature, point, picture[0], picture[1], picture[2], picture[3]))
	return result


## [[animation, frame, its picture, what it is called], ...]
static func _pictures_with_points(creature: CreatureDefinition) -> Array:
	var result := []
	var idle := creature.battle_idle
	if idle != null and idle.has_animation(&"idle"):
		for frame in idle.get_frame_count(&"idle"):
			result.append([&"idle", frame, idle.get_frame_texture(&"idle", frame), "resting frame %d" % (frame + 1)])
	else:
		result.append([&"idle", 0, creature.battle_texture, "the resting picture"])
	for pose in POSES:
		if creature.battle_poses.get(pose) != null:
			result.append([pose, 0, creature.battle_poses[pose], "the pose %s" % pose])
	if creature.battle_motion != null:
		for name in creature.battle_motion.get_animation_names():
			for frame in creature.battle_motion.get_frame_count(name):
				result.append([StringName(name + "_motion"), frame, creature.battle_motion.get_frame_texture(name, frame), "frame %d of '%s'" % [frame + 1, name]])
	return result.filter(func(picture: Array) -> bool: return picture[2] != null)


static func _place(
	creature: CreatureDefinition, point: StringName, animation: StringName, frame: int, texture: Texture2D, called: String
) -> Array[String]:
	var result: Array[String] = []
	var at: Variant = AttachmentPoints.point(creature.id, animation, frame, point)
	if at == null:
		result.append("no place for %s on %s: the point '%s' is missing" % [POINTS[point], called, point])
		return result
	var image := image_of(texture)
	if animation != &"idle":
		# A pose bends, so the point may lie just beside it.
		if not image.get_used_rect().grow(2).has_point(at):
			result.append("the point '%s' is not on the creature on %s" % [point, called])
		return result
	if not Rect2i(Vector2i.ZERO, image.get_size()).has_point(at) or image.get_pixelv(at).a == 0.0:
		result.append("the point '%s' is not on the creature on %s" % [point, called])
	for accessory: StringName in AttachmentPoints.accessory_ids():
		if AttachmentPoints.accessory_point(accessory) == point and not _touches(creature, image, frame, accessory):
			result.append("%s does not touch it on %s" % [ContentCatalog.item(accessory).display_name, called])
	return result


## Does any pixel of the cosmetic lie on the creature?
static func _touches(creature: CreatureDefinition, image: Image, frame: int, accessory: StringName) -> bool:
	var size := Vector2(image.get_size())
	var worn := {AttachmentPoints.accessory_point(accessory): accessory}
	var grain := cosmetic_grain(creature)
	for placed: Array in AttachmentPoints.cosmetic_rects(Rect2(Vector2.ZERO, size), size, creature.id, &"idle", frame, worn, grain):
		var picture := image_of(AttachmentPoints.accessory_texture(placed[0]))
		var part := Rect2i(placed[2])
		for y in part.size.y:
			for x in part.size.x:
				var at := Vector2i(placed[1].position + (Vector2(x, y) + Vector2(0.5, 0.5)) * grain)
				if picture.get_pixelv(part.position + Vector2i(x, y)).a == 0.0 or not Rect2i(Vector2i.ZERO, image.get_size()).has_point(at):
					continue
				if image.get_pixelv(at).a > 0.0:
					return true
	return false


## How many pixels of its picture one of a cosmetic covers in a battle at 1280 x 720.
static func cosmetic_grain(creature: CreatureDefinition) -> float:
	if not CreaturePortrait.is_hand_drawn(creature):
		return 1.0
	var used := creature.battle_texture.get_image().get_used_rect()
	return BattleActor.PIXEL / BattleActor.VIEW_SCALE / BattleActor.pixel_scale(creature.battle_texture, used, BattleActor.VIEW_SCALE)


# --- What is heard, and where it is met ---


static func call_of(creature: CreatureDefinition) -> Array[String]:
	var result: Array[String] = []
	if creature.voice == null:
		result.append("no call: voice is empty")
	elif Sound.name_of(creature.voice) != "calls/%s" % creature.id:
		result.append("its call is '%s', and has to be 'calls/%s'" % [Sound.name_of(creature.voice), creature.id])
	return result


static func can_befriend(creature: CreatureDefinition) -> bool:
	return creature.recruitment != null or friends().has(creature.id)


static func meeting(creature: CreatureDefinition) -> Array[String]:
	var result: Array[String] = []
	if friends().has(creature.id) or opponents().has(creature.id):
		return result
	if ContentCatalog.spawns().any(func(spawn: SpawnDefinition) -> bool: return spawn.creature == creature.id):
		result.append("it lives in the world, but nobody can befriend it: recruitment is empty, and nothing evolves into it")
	else:
		result.append("nobody can meet it: no file in src/data/spawns names it")
	return result


## Species that can travel with the player.
static func friends() -> Array[StringName]:
	var result: Array[StringName] = [STARTER]
	for spawn in ContentCatalog.spawns():
		var creature := ContentCatalog.creature(spawn.creature)
		if creature != null and creature.recruitment != null and not result.has(creature.id):
			result.append(creature.id)
	for id in result:
		var creature := ContentCatalog.creature(id)
		if creature != null and not creature.evolves_to.is_empty() and not result.has(creature.evolves_to):
			result.append(creature.evolves_to)
	return result


## Species of the rival and the guardian.
static func opponents() -> Array[StringName]:
	var result: Array[StringName] = []
	for encounter in ContentCatalog.encounters():
		for creature in encounter.creatures:
			result.append(creature.species)
	return result
