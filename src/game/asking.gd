class_name Asking
extends RefCounted
## What the book of the game answers to a question of the player, as rules without nodes. The
## answers are pieces of the pages in docs/book/src, made into FILE by tools/knowledge/players.py,
## which searches in the same way. tests/asked.json holds both to it.
##
## Nothing is told that the save does not know. Every piece has its moment for that: "a&b=2|c"
## is a, and b with the value 2 or c.

enum Known { NO, LATER, YES }

const FILE := "res://assets/book/player_answers.json"
## So many questions are offered for one reason, and altogether.
const FOR_A_REASON := 3
const OFFERED := 9
## So many go with an answer.
const OTHERS := 3
## Below this part of its health somebody is hurt.
const HURT := 0.6
## Whoever has fewer friends is new to it.
const NEW_FRIENDS := 3
const HERE := {
	Habitats.FERNWOOD: &"fernwood", Habitats.POOL: &"fernwood", Habitats.FARMS: &"farms",
	Habitats.POND: &"pond", Habitats.ICEHOUSE: &"icehouse",
}


class Answer:
	var known := Known.NO
	## Empty when it is not known.
	var question := ""
	## Said instead of an answer.
	var says := ""
	## Short, and first. The rest only when the player wants it.
	var hint := ""
	var more: PackedStringArray = []
	## Where in the book it stands.
	var page := ""
	var address := ""
	## Other questions with an answer, by number.
	var others: Array[int] = []


## For all sessions: it never changes while the game runs.
static var _made: Dictionary
static var _little: Dictionary[String, bool] = {}
static var _letters := RegEx.create_from_string("[a-z0-9]+")
## For each question what its words are worth, the words of its title, those that have to be
## said, and its question word.
static var _index: Array[Dictionary] = []
static var _count: Dictionary[String, int] = {}

var session: GameSession
## Where the player stands who asks, for the question that the present goal answers.
var standing_at := Vector2.INF


func _init(game_session: GameSession) -> void:
	session = game_session
	if _made.is_empty():
		_made = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		for word: String in _made.little.split(" "):
			_little[word] = true


# --- What the save knows --------------------------------------------------------


func has_come(moment: String) -> bool:
	if moment.is_empty():
		return true
	for group in moment.split("&"):
		if not Array(group.split("|")).any(_knows):
			return false
	return true


func _knows(part: String) -> bool:
	if part.begins_with("item:"):
		return session.inventory.find_entry(part.trim_prefix("item:")) != null
	if part.begins_with("move:"):
		var move := StringName(part.trim_prefix("move:"))
		return session.friends().any(func(friend: CreatureInstance) -> bool: return friend.known_moves.has(move))
	var facts := session.world_state
	if part.contains(">="):
		var value: Variant = facts.get_fact(part.get_slice(">=", 0), 0)
		return (value is int or value is float) and value >= part.get_slice(">=", 1).to_int()
	if part.contains("="):
		return str(facts.get_fact(part.get_slice("=", 0), "")) == part.get_slice("=", 1)
	if facts.get_fact(part):
		return true
	return session.friends().any(func(friend: CreatureInstance) -> bool:
		return part in [FieldJournal.SEEN + friend.definition.id, FieldJournal.FRIEND + friend.definition.id])


## [text, whether it goes on in the paragraph before], for all that may be told.
func _told(number: int) -> Array[Array]:
	var told: Array[Array] = []
	var ask: Dictionary = _made.asks[number]
	if not has_come(_made.moments[int(ask.get("when", 0))]):
		return told
	for piece: int in ask.tell:
		var entry: Array = _made.pieces[piece]
		if has_come(_made.moments[int(entry[0])]):
			told.append([entry[1], entry.size() > 2 and not told.is_empty()])
	return told


func is_told(number: int) -> bool:
	return not _told(number).is_empty()


# --- Answers --------------------------------------------------------------------


static func question(number: int) -> String:
	var ask: Dictionary = _made.asks[number]
	return _way(number)[0].replace("{name}", ask.get("name", ""))


static func _way(number: int) -> Array:
	return _made.ways[int(_made.asks[number].way)]


## The answer to one of the questions.
func of(number: int) -> Answer:
	var answer := Answer.new()
	var told := _told(number)
	if told.is_empty():
		answer.known = Known.LATER
		answer.says = _made.say.later
		var hint := int(_way(number)[4])
		if hint >= 0:
			answer.hint = _made.pieces[hint][1]
		return answer
	answer.known = Known.YES
	answer.question = question(number)
	answer.hint = told[0][0]
	var rest := told.slice(1)
	# Whoever asks where to go hears it, and then where it always stands.
	if _made.asks[number].get("goal", 0):
		answer.hint = StoryGuide.line(session.party, session.world_state, standing_at)
		rest = told
	for piece in rest:
		if piece[1] and not answer.more.is_empty():
			answer.more[-1] += " " + piece[0]
		else:
			answer.more.append(piece[0])
	var page: Array = _made.pages[int(_made.asks[number].at)]
	# The name of a page may be a secret, too.
	if has_come(_made.moments[int(page[2])]):
		answer.address = page[0]
		answer.page = page[1]
	return answer


## What the book says to these words of the player.
func answer(words: String) -> Answer:
	var found := search(words)
	var result: Answer
	if found.is_empty() or found[0][1] < _made.sure:
		result = Answer.new()
		result.says = _made.say.unknown
	else:
		# Of those that fit as well as the first, rather one that may be told.
		var first := found.find_custom(func(entry: Array) -> bool: return entry[1] >= found[0][1] and is_told(entry[0]))
		result = of(found[maxi(first, 0)][0])
	for entry in found:
		if result.others.size() == OTHERS:
			break
		if question(entry[0]) != result.question and is_told(entry[0]):
			result.others.append(entry[0])
	return result


# --- Searching ------------------------------------------------------------------


static func stem(word: String) -> String:
	if word.length() > 4 and word.ends_with("ies"):
		word = word.left(-3) + "y"
	elif word.length() > 3 and word.ends_with("s") and not word.ends_with("ss"):
		word = word.left(-1)
	if word.length() > 5 and word.ends_with("ing"):
		word = word.left(-3)
	elif word.length() > 4 and word.ends_with("ed"):
		word = word.left(-2)
	if word.length() > 3 and word.ends_with("e"):
		word = word.left(-1)
	if word.length() > 3 and word[-1] == word[-2]:
		word = word.left(-1)
	return word


## What a text is about, each word once and as one of all that mean the same.
static func _words(text: String) -> Array[String]:
	var words: Array[String] = []
	for found in _letters.search_all(text.to_lower().replace("'", "").replace("’", "")):
		var word := stem(found.get_string())
		if _little.has(word):
			continue
		word = _made.same.get(word, word)
		if not words.has(word):
			words.append(word)
	return words


static func _kind(text: String) -> String:
	for word in _letters.search_all(text.to_lower()):
		if word.get_string() in _made.kinds:
			return word.get_string()
	return ""


## Makes ready what a search needs, for so many more questions. All of them at once would take
## a moment, so the page does it little by little while somebody reads.
static func prepare(count: int) -> void:
	for number in range(_index.size(), mini(_index.size() + count, (_made.asks as Array).size())):
		var ask: Dictionary = _made.asks[number]
		var title := question(number)
		var weights: Dictionary[String, float] = {}
		for word in _words("%s %s" % [title, _way(number)[1]]):
			weights[word] = _made.worth[0]
		for word in _words(_made.pages[int(ask.at)][1]):
			weights.get_or_add(word, _made.worth[1])
		for piece: int in ask.tell:
			for word in _words(_made.pieces[piece][1]):
				weights.get_or_add(word, _made.worth[2])
		for word in weights:
			_count[word] = _count.get(word, 0) + 1
		_index.append({
			"weights": weights, "title": _words(title), "kind": _kind(title),
			"name": _words(ask.name) if _way(number)[2] else [] as Array[String],
		})


## A word that many questions have says little, and one that none has says most.
static func _rare(word: String) -> float:
	return log(1.0 + float(_index.size()) / _count.get(word, 1))


## [number, how sure], the best first: those that are sure enough, and of these the one that is
## asked in the most similar words.
static func search(text: String) -> Array[Array]:
	prepare((_made.asks as Array).size())
	var asked := _words(text)
	var kind := _kind(text)
	var whole := 0.0
	for word in asked:
		whole += _rare(word)
	var found: Array[Array] = []
	for number in _index.size():
		var entry := _index[number]
		if not (entry.name as Array).all(asked.has):
			continue
		var sure := 0.0
		for word in asked:
			sure += _rare(word) * entry.weights.get(word, 0.0) / whole
		if sure <= 0.0:
			continue
		var said := 0.0
		var close := 0.0
		for word: String in entry.title:
			said += _rare(word)
			close += _rare(word) if asked.has(word) else 0.0
		var order: float = sure + _made.close * close / maxf(1.0, said)
		if not kind.is_empty() and kind == entry.kind:
			order += _made.same_kind
		found.append([number, sure, snappedf(order, 0.000001) + (10.0 if sure >= _made.sure else 0.0)])
	found.sort_custom(func(left: Array, right: Array) -> bool:
		return left[2] > right[2] or (left[2] == right[2] and left[0] < right[0]))
	return found


# --- What fits now --------------------------------------------------------------


## The reasons to ask something, the most urgent first. Each is a word that a question in
## players.toml has under "fits".
func reasons(place: Vector2, near: Array[StringName]) -> Array[StringName]:
	var now: Array[StringName] = []
	var party := session.party
	var facts := session.world_state
	var here := Habitats.at(place)
	var may := {
		&"fainted": party.any(func(friend: CreatureInstance) -> bool: return friend.is_fainted()),
		&"hurt": party.any(func(friend: CreatureInstance) -> bool: return friend.current_hp < friend.max_hp() * HURT),
		&"status": party.any(func(friend: CreatureInstance) -> bool: return not friend.status.is_empty()),
		&"near_it": not near.is_empty(),
		&"near": not near.is_empty(),
		&"no_treats": session.inventory.first_treat() == null,
		&"lost_corin": _has_lost(facts, &"corin_vale") and not facts.get_fact(&"rival_beaten"),
		&"lost_guardian": _has_lost(facts, &"hollow_guardian") and not facts.get_fact(&"guardian_calmed"),
		&"new": party.size() < NEW_FRIENDS,
		&"rain": session.clock.is_raining(),
		&"night": session.clock.is_night(),
		&"graves": FenInside.has_place(place),
		HERE.get(here, &""): HERE.has(here),
		&"hollow": here.is_empty() and place.x >= ExplorationWorld.HOLLOW_X and place.y <= ExplorationWorld.WORLD_SIZE.y,
		&"town": here.is_empty() and place.x < ExplorationWorld.SETTLEMENT_RIGHT,
		&"full": party.size() >= SaveData.MAX_PARTY_SIZE,
		&"new_friend": party.size() in [2, NEW_FRIENDS],
		&"unlearned": not facts.get_fact(ContentCatalog.adaptation(&"glow").fact()),
		&"always": true,
	}
	for reason: StringName in may:
		if may[reason]:
			now.append(reason)
	return now


static func _has_lost(facts: WorldState, encounter: StringName) -> bool:
	return bool(facts.get_fact(Readiness.lost_fact(ContentCatalog.encounter(encounter))))


## Questions to choose from, for whoever stands at `place` with these species around them.
func fitting(place: Vector2, near: Array[StringName] = []) -> Array[int]:
	var names := near.map(func(species: StringName) -> String: return ContentCatalog.creature(species).species_name)
	var offered: Array[int] = []
	for reason in reasons(place, near):
		var count := 0
		for number in (_made.asks as Array).size():
			if count == FOR_A_REASON or offered.size() == OFFERED:
				break
			if not String(reason) in _way(number)[3] or offered.has(number):
				continue
			if reason == &"near_it" and not _made.asks[number].get("name", "") in names:
				continue
			if is_told(number):
				offered.append(number)
				count += 1
	return offered
