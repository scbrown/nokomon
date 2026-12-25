class_name Remembrance
extends RefCounted
## What the people of the farms, of the old path, of Brassleaf and of Fernwood remember of
## what the player DID, and how they are to the player for it, in words and deeds. Only rules
## and words: no nodes, no input, no timers. features/remembrance.gd shows it in the world.
##
## Everything follows from facts that a deed has set. Nobody counts, and no group is for or
## against the player: two groups see one deed differently, and so do two people of one group.
## Whoever was disappointed can be won back, and only by a deed that is still possible then:
## that is why each of those deeds can only be done after what it makes up for.

## What somebody does when the player comes near: greets first, comes over, opens the door,
## asks for help, falls silent, or keeps to the other side.
enum Act { GREETS, COMES, OPENS, ASKS, SILENT, AWAY }

## Two of a group are enough for its place in the Field Journal.
const SHOWN := 2
## The groups in the order of the journal: a title, and who belongs to it.
const GROUPS: Dictionary[StringName, Dictionary] = {
	&"farms": {"title": "The farm families", "people": [&"farmer", &"farmhand"]},
	&"path": {"title": "Those who care for the old path", "people": [&"orchardist"]},
	&"town": {"title": "The people of Brassleaf", "people": [&"elder", &"child", &"porter", &"mill_keeper"]},
	&"fernwood": {"title": "Those who look after Fernwood", "people": [&"doctor", &"milliner"]},
}
const NAMES: Dictionary[StringName, String] = {
	&"farmer": "The farmer", &"farmhand": "The farmhand", &"orchardist": "The orchard keeper",
	&"elder": "The elder", &"child": "The child", &"porter": "The porter", &"mill_keeper": "The mill keeper",
	&"doctor": "The doctor", &"milliner": "The milliner",
}

## World facts for the deeds that make up for something, see features/helping_hands.gd and
## nurse_log.gd.
const SHEAVES := &"farms_sheaves_in"
const BARREL := &"town_barrel_filled"
const TADPOLES := &"pool_last_carried"
const LOG_TENDED := &"nurse_log_tended"

## Who has said what last, as person=memory with commas between them, the latest at the end.
const TOLD := &"people_told"
## Followed by the ID of somebody who has given the player something already.
const GAVE := "people_gave_"
## Followed by a habitat: the last day on which it was worn out by battles.
const WORN_DAY := "people_worn_day_"
## The creatures are at ease again after one night, and people after two. Then it is
## something to speak of for a while.
const WORN_FOR := 2
const QUIET_UNTIL := 5

## What each of them remembers. The first one that is true counts. It is true when every deed
## of `if` was done and none of `unless`; see holds() for their names.
##
## `calls` stands in the world when the player comes near, and `words` are said then. Whoever
## is SILENT has `silence` for the first time the player speaks to them. `gift` is handed over
## once, with `giving`. `page` is what the journal keeps. {name} is the familiar.
const MEMORIES: Dictionary[StringName, Array] = {
	&"farmer": [
		{
			"id": "field_gone", "if": ["path_through"], "unless": ["sheaves"], "act": Act.SILENT,
			"calls": "The farmer has seen you, and looks at the field.",
			"silence": "The farmer looks at you as one looks at the weather, and says nothing.",
			"words": ["What I cut is still lying behind the gate. One pair of arms is one pair of arms."],
			"page": "It is a long table for one.",
		},
		{
			"id": "sheaves", "if": ["path_through", "sheaves"], "act": Act.OPENS,
			"calls": "\"{name}! And you. Come in, both of you.\"",
			"words": [
				"I found the sheaves in the barn, and nobody had been asked. It was like that here when there were more of us.",
				"There is a bed under the roof that nobody sleeps in now. Knock in the evening.",
			],
			"page": "The sheaves were in the barn, and nobody had been asked.",
		},
		{
			"id": "worn", "if": ["worn_farms"], "act": Act.AWAY,
			"calls": "The farmer turns round and goes to the other side.",
			"words": ["There was one by my gate this morning that could hardly stand. Whatever you have to settle, do not settle it in my hedges."],
			"page": "Do not settle it in my hedges.",
		},
		{
			"id": "quiet", "if": ["quiet_farms"], "act": Act.GREETS,
			"calls": "\"Good morning, {name}. Hear that? Nothing.\"",
			"words": ["It has been quiet behind the hedge. The larks are up before I am again."],
			"page": "It has been quiet behind the hedge.",
		},
		{
			"id": "table", "if": ["path_around"], "act": Act.COMES, "gift": &"moss_biscuit",
			"calls": "The farmer has seen {name}, and comes over.",
			"words": ["Nobody had to go. I know what that was weighed against, and I am glad all the same."],
			"giving": "Baked this morning, from the field by the bank. It is for whoever walks beside you.",
			"page": "Nobody had to go. I know what that was weighed against.",
		},
		{
			"id": "two_fields", "if": ["path_lane"], "unless": ["ditch"], "act": Act.ASKS,
			"calls": "\"Have you a moment? And has {name}?\"",
			"words": [
				"Two narrow fields want more water than one wide one. And a stone as big as a calf sits in my ditch, below the slag heap.",
				"I cannot move it. I am too proud to ask my neighbor, so I am asking you.",
			],
			"page": "I am too proud to ask my neighbor, so I am asking you.",
		},
		{
			"id": "ditch", "if": ["ditch"], "act": Act.COMES, "gift": &"moss_biscuit",
			"calls": "The farmer waves with both arms, and comes over.",
			"words": ["My father looked at that stone for thirty years. You looked at it once."],
			"giving": "It is not much. But it is from the end of the field that has water now.",
			"page": "My father looked at that stone for thirty years.",
		},
		{
			"id": "mill", "if": ["water_town"], "act": Act.GREETS,
			"calls": "\"There is {name}! Good day to both of you.\"",
			"words": ["When the wheel turns in Brassleaf I sleep better, and that is a long way for a wheel."],
			"page": "When the wheel turns in Brassleaf I sleep better.",
		},
	],
	&"farmhand": [
		{
			"id": "cloth", "if": ["path_around"], "unless": ["herd_again"], "act": Act.SILENT,
			"calls": "The farmhand pulls at a knot that is tight already.",
			"silence": "The farmhand nods at {name}, but not at you, and goes on with the knot.",
			"words": ["You set the stakes, and I tied the cloth. I am not saying that it was only you."],
			"page": "I am not saying that it was only you.",
		},
		{
			"id": "cloth_seen", "if": ["path_around", "herd_again"], "act": Act.COMES,
			"calls": "The farmhand comes over, and speaks low.",
			"words": [
				"You have been there at dusk, too. I saw your prints beside mine.",
				"Do not tell them inside. Or do. One of us should.",
			],
			"page": "I saw your prints beside mine.",
		},
		{
			"id": "worn", "if": ["worn_farms"], "act": Act.AWAY,
			"calls": "The farmhand takes the long way round you.",
			"words": ["I count them at dusk, you know. Yesterday I was done very quickly."],
			"page": "Yesterday I was done counting very quickly.",
		},
		{
			"id": "quiet", "if": ["quiet_farms"], "act": Act.GREETS,
			"calls": "\"All there, {name}!\"",
			"words": ["Last night I counted until it was dark. All of them are back, and so is the one too many."],
			"page": "All of them are back, and so is the one too many.",
		},
		{
			"id": "lane", "if": ["path_lane"], "act": Act.GREETS,
			"calls": "\"Mind the ropes, {name}!\"",
			"words": ["Twelve days beside you with a spade. I know now how you dig, and that is how one gets to know people."],
			"page": "I know now how you dig.",
		},
		{
			"id": "ditch", "if": ["ditch"], "act": Act.GREETS,
			"calls": "\"{name}! The frogs were asking for you.\"",
			"words": ["I always said that it would take a horse. Now they ask me every day what kind of horse that was."],
			"page": "I always said that it would take a horse.",
		},
	],
	&"orchardist": [
		{
			"id": "cloth", "if": ["path_around"], "unless": ["herd_again"], "act": Act.AWAY,
			"calls": "The orchard keeper goes away between the trees.",
			"words": ["I am not angry. I only do not know what to say to anybody while I can see that cloth."],
			"page": "I do not know what to say while I can see that cloth.",
		},
		{
			"id": "counted", "if": ["path_around", "herd_again"], "act": Act.COMES,
			"calls": "The orchard keeper comes out from under the trees to meet you.",
			"words": [
				"You stood there when they turned? How many were they? Say it slowly.",
				"So few. Then somebody has counted them, at least. I will leave one branch for them, where it is in nobody's way.",
			],
			"page": "Somebody has counted them, at least.",
		},
		{
			"id": "trees", "if": ["path_lane"], "unless": ["herd_again"], "act": Act.SILENT,
			"calls": "The orchard keeper stands and looks at three stumps.",
			"silence": "The orchard keeper lays a hand on the bark of the nearest tree, and does not turn round.",
			"words": ["You asked, and I gave. That does not mean that I want to talk about it."],
			"page": "You asked, and I gave.",
		},
		{
			"id": "trees_seen", "if": ["path_lane", "herd_again"], "act": Act.COMES, "gift": &"honeyed_seed",
			"calls": "The orchard keeper has waited for you, and comes over.",
			"words": ["You were there when they went under the arch? Did they touch the props? Then my trees have met them after all."],
			"giving": "Seeds from the oldest of the three, in honey. Give them to somebody who buries things and forgets where.",
			"page": "Then my trees have met them after all.",
		},
		{
			"id": "antlers", "if": ["path_through"], "act": Act.COMES, "gift": &"honeyed_seed",
			"calls": "The orchard keeper comes toward you with both hands full.",
			"words": ["{name}! Not one apple was left! I have not been so happy about an empty basket since I was small."],
			"giving": "They dropped these. Seeds, and I have put honey on them. I did not know what else to do with my hands.",
			"page": "I have not been so happy about an empty basket since I was small.",
			# What still waits is told by somebody who is not silent.
			"asks": {"unless": "sheaves", "line": "But I hear one scythe over there now, where there were four. What it cut lies behind the gate, and nobody dares to offer."},
		},
		{
			"id": "worn", "if": ["worn_farms"], "act": Act.AWAY,
			"calls": "The orchard keeper takes up a pail and goes away from you.",
			"words": ["They lie in my grass until they can stand again. I carry water to them. You need not say anything."],
			"page": "They lie in my grass until they can stand again.",
		},
		{
			"id": "quiet", "if": ["quiet_farms"], "act": Act.GREETS,
			"calls": "\"Come and look, {name}. There is nobody here!\"",
			"words": ["Nobody has lain in my grass for days. I had almost got used to carrying water."],
			"page": "Nobody has lain in my grass for days.",
		},
		{
			"id": "herd", "if": ["herd"], "act": Act.GREETS,
			"calls": "\"You stood still for them, {name} and you.\"",
			"words": ["Most people go closer. Then there is nothing to see but backs."],
			"page": "Most people go closer.",
		},
	],
	&"elder": [
		{
			"id": "barrel", "if": ["water_pool", "barrel"], "act": Act.COMES, "gift": &"moss_biscuit",
			"calls": "The elder comes to meet you, with something in a cloth.",
			"words": ["The barrel was full, and nobody would say who it was. Then the child drew me two ears, longer than the head."],
			"giving": "I had it put by for a guest. Now I have one.",
			"page": "The barrel was full, and nobody would say who it was.",
		},
		{
			"id": "bread", "if": ["water_pool", "path_around"], "act": Act.GREETS,
			"calls": "\"Good day, {name}. I am speaking to you again.\"",
			"words": ["We still count the buckets. But nobody here counts slices, and that was you as well. One can be cross about the one and thankful for the other."],
			"page": "One can be cross about the one and thankful for the other.",
		},
		{
			"id": "dry", "if": ["water_pool"], "act": Act.AWAY,
			"calls": "The elder goes to the other side of the street.",
			"words": ["I know that they sing again out there, and I am happy for them. I would only like to be happy by myself today."],
			"page": "I would only like to be happy by myself today.",
		},
		{
			"id": "well", "if": ["water_town"], "act": Act.COMES, "gift": &"moss_biscuit",
			"calls": "The elder comes over, and walks like somebody younger.",
			"words": ["I let the bucket down this morning, and it came up heavy. Then I let it down again, only to feel it."],
			"giving": "The first thing that I have baked since spring. It is a little hard. So am I.",
			"page": "The bucket came up heavy. I let it down again, only to feel it.",
		},
	],
	&"child": [
		{
			"id": "singing", "if": ["water_pool"], "act": Act.GREETS,
			"calls": "\"{name}! I heard them again last night!\"",
			"words": ["I am supposed to be sad about the beans. I was, until it got dark."],
			"page": "I was sad about the beans, until it got dark.",
		},
		{
			"id": "secret", "if": ["water_town"], "unless": ["tadpoles"], "act": Act.ASKS,
			"calls": "\"{name}! Can you keep a secret?\"",
			"words": [
				"There is one puddle left in the pool, and something swims in it. I am not allowed to go that far. You are.",
				"There is plenty of water in the ice pond. I am only saying.",
			],
			"page": "Something swims in the last puddle. I am only saying.",
		},
		{
			"id": "tadpoles", "if": ["water_town", "tadpoles"], "act": Act.COMES,
			"calls": "The child runs up to you, and stops just before {name}.",
			"words": ["Did they wriggle? Did one have legs already? I have told nobody. Only the elder. And the porter."],
			"page": "I have told nobody. Only the elder. And the porter.",
		},
	],
	&"porter": [
		{
			"id": "gone", "if": ["path_through"], "unless": ["sheaves"], "act": Act.SILENT,
			"calls": "The porter looks down the line, where three people went.",
			"silence": "The porter rubs at a button that shines already, and waits for you to go past.",
			"words": ["They asked me when there would be a train back. I said that I would write."],
			"page": "They asked me when there would be a train back.",
		},
		{
			"id": "sheaves", "if": ["path_through", "sheaves"], "act": Act.GREETS,
			"calls": "\"Good day, {name}. I have written about you.\"",
			"words": ["I wrote to the three who went that the sheaves are in. They ought to know that somebody took their places for a day."],
			"page": "Somebody took their places for a day.",
		},
		{
			"id": "arms", "if": ["water_pool"], "unless": ["barrel"], "act": Act.ASKS,
			"calls": "\"Has one of you a hand free? Or a paw?\"",
			"words": [
				"The barrel west of the red house is for those who can no longer carry. I fill it after my round, and it empties faster than I do.",
				"It is a long way up from the river with two buckets. I do not say that to blame anybody. I say it because of the barrel.",
			],
			"page": "I do not say that to blame anybody. I say it because of the barrel.",
		},
		{
			"id": "barrel", "if": ["water_pool", "barrel"], "act": Act.GREETS,
			"calls": "\"There go four good paws, if one counts yours!\"",
			"words": ["I came along with my two buckets, and there was nowhere to put them. So I sat down. I can recommend it."],
			"page": "I came with my two buckets, and there was nowhere to put them.",
		},
		{
			"id": "labels", "if": ["water_town"], "act": Act.GREETS,
			"calls": "\"Make way for {name}!\"",
			"words": ["I have labels to write again. Flour, flour, flour. I never knew what a beautiful word that is."],
			"page": "I have labels to write again.",
		},
	],
	&"mill_keeper": [
		{
			"id": "little", "if": ["water_town", "path_through"], "unless": ["sheaves"], "act": Act.ASKS,
			"calls": "\"You there, with {name}! Are you going west?\"",
			"words": ["The last barley lies cut behind the gate at the farms, and there is one pair of hands to bring it in. I would go, but the wheel does not wait."],
			"page": "I would go, but the wheel does not wait.",
		},
		{
			"id": "sheaves", "if": ["water_town", "path_through", "sheaves"], "act": Act.GREETS,
			"calls": "\"{name}! Eleven loaves!\"",
			"words": ["That is what your sheaves make. I have worked it out twice, and the second time it was eleven again."],
			"page": "Your sheaves make eleven loaves.",
		},
		{
			"id": "wheel", "if": ["water_town"], "act": Act.GREETS,
			"calls": "\"Listen, {name}! That is the wheel.\"",
			"words": ["In spring I had packed my bag. I keep flour in it now."],
			"page": "In spring I had packed my bag. I keep flour in it now.",
		},
	],
	&"doctor": [
		{
			# Whoever is brought is healed, whatever the doctor thinks.
			"id": "worn", "if": ["worn_fernwood"], "act": Act.SILENT,
			"calls": "The doctor does not look up.",
			"words": ["I heal whoever is brought to me, and I do not ask. But I have two nests, and Fernwood had one bad day. Let it have a few good ones."],
			"page": "I have two nests, and Fernwood had one bad day.",
		},
		{
			"id": "quiet", "if": ["quiet_fernwood"], "act": Act.GREETS,
			"calls": "\"Come in, {name}. We have nothing to do!\"",
			"words": ["Both nests are empty. That is how I like them best, and nobody tells you that when you become a doctor."],
			"page": "Both nests are empty. That is how I like them best.",
		},
		{
			"id": "puddle", "if": ["water_town"], "unless": ["tadpoles"], "act": Act.ASKS,
			"calls": "\"Before you sit down, {name}: are your paws still wet?\"",
			"words": [
				"I drink that water, too, so I will not preach. But in the bed of the pool is one last puddle, and it is full of small ones.",
				"They need a hat full of water, and somebody who walks with care. The ice pond is deep enough for all of them.",
			],
			"page": "I drink that water, too, so I will not preach.",
		},
		{
			"id": "tadpoles", "if": ["water_town", "tadpoles"], "act": Act.COMES, "gift": &"honeyed_seed",
			"calls": "The doctor has put something aside for you.",
			"words": ["On Sunday I walked out to the pond and counted them. At forty one of them looked at me, and I had to begin again."],
			"giving": "My patients left you this. That is, I took it out of their bowl, and nobody bit me.",
			"page": "At forty one of them looked at me, and I had to begin again.",
		},
		{
			"id": "pool", "if": ["water_pool"], "act": Act.GREETS,
			"calls": "\"Come in, {name}. Do you hear how quiet it is?\"",
			"words": ["Nobody has been brought in from the pool since. I boil my water twice and use it three times, and I would rather do that."],
			"page": "Nobody has been brought in from the pool since.",
		},
		{
			"id": "snags", "if": ["snags"], "act": Act.GREETS,
			"calls": "\"Wipe your paws, {name}. No, leave it. That is good mud.\"",
			"words": ["I pulled at that stump whenever I came past, for two years. In the end I only said good day to it."],
			"page": "I pulled at that stump for two years.",
		},
	],
	&"milliner": [
		{
			"id": "log", "if": ["log_broken"], "unless": ["log_tended"], "act": Act.SILENT,
			"calls": "The milliner bends low over the table.",
			"silence": "The milliner threads a needle that has a thread in it already.",
			"words": [
				"I once sewed whole birds onto hats, so I will not preach about a log. But I came past it, and I know what grew there.",
				"Moss likes shade, and a little water. I am only talking to my needle.",
			],
			"page": "I know what grew there.",
		},
		{
			"id": "ribbon", "if": ["water_town"], "unless": ["tadpoles"], "act": Act.SILENT,
			"calls": "The milliner lays a cloth over the green silk.",
			"silence": "The milliner holds a green ribbon up to the light, and puts it away again.",
			"words": ["I drank two glasses of that water today. Then I thought of the reeds, and could not do green."],
			"page": "Then I thought of the reeds, and could not do green.",
		},
		{
			"id": "worn", "if": ["worn_fernwood"], "act": Act.SILENT,
			"calls": "The milliner picks feathers off the table.",
			"silence": "The milliner counts feathers into a box, and shuts the lid.",
			"words": ["The wind brought these down from Fernwood this morning. I did not ask for feathers. I never will again."],
			"page": "I did not ask for feathers.",
		},
		{
			"id": "quiet", "if": ["quiet_fernwood"], "act": Act.GREETS,
			"calls": "\"Not one feather, {name}!\"",
			"words": ["The wind has come down from Fernwood for days, and has brought me nothing but leaves. I am very pleased with it."],
			"page": "The wind has brought me nothing but leaves.",
		},
		{
			"id": "moss", "if": ["log_broken", "log_tended"], "act": Act.GREETS,
			"calls": "\"{name}, your paws are green!\"",
			"words": ["Somebody has laid that moss in the shade. It brings nobody back. It is still the right thing to do with moss."],
			"page": "It is still the right thing to do with moss.",
		},
		{
			"id": "tadpoles", "if": ["water_town", "tadpoles"], "act": Act.GREETS,
			"calls": "\"Look, {name}. I am doing green again.\"",
			"words": ["Out of the puddle and into the pond, in a hat! I would have lent you a better one."],
			"page": "I am doing green again.",
		},
		{
			"id": "reeds", "if": ["water_pool"], "act": Act.COMES, "gift": &"honeyed_seed",
			"calls": "The milliner holds something out to you.",
			"words": ["The reeds are loud again. I stood there until my shoes were wet through, and they are the only ones I have."],
			"giving": "I found it in the lining of an old hat. It has waited for somebody who would know what to do with it.",
			"page": "The reeds are loud again.",
		},
		{
			"id": "around", "if": ["log_left"], "act": Act.GREETS,
			"calls": "\"Good day, {name}. Eight steps, I know!\"",
			"words": ["I walked around that log today, and there was a path already. Somebody had walked around it before me."],
			"page": "Somebody had walked around it before me.",
		},
		{
			"id": "snags", "if": ["snags"], "act": Act.GREETS,
			"calls": "\"Good day, {name}. You smell of pool!\"",
			"words": ["The water is so clear that I saw my own hat in it. I have changed the ribbon since."],
			"page": "The water is so clear that I saw my own hat in it.",
		},
	],
}
## From somebody who was glad to see the player before and has nothing new.
const AGAIN: Dictionary[StringName, String] = {
	&"farmer": "\"Good day, {name}. And you.\"", &"farmhand": "\"There you are, {name}!\"",
	&"orchardist": "\"Good day, {name}. Come in under the trees.\"", &"elder": "\"Good day, {name}. Good day, you two.\"",
	&"child": "\"{name}! {name}!\"", &"porter": "\"Good day, {name}. No train yet.\"",
	&"mill_keeper": "\"Good day, {name}. Mind the wheel.\"", &"doctor": "\"Ah, {name}. Come in.\"",
	&"milliner": "\"Good day, {name}. What are you wearing?\"",
}
## Nobody hands over anything that has no room.
const NO_ROOM := "Your satchel is full. I will keep something for you."
## These are glad of the player. The others have something against them, or a question.
const GLAD: Array[Act] = [Act.GREETS, Act.COMES, Act.OPENS]


# --- What happened ------------------------------------------------------------


## Call this whenever a fact has changed: a day of too many battles is remembered for longer
## than the creatures themselves are uneasy.
static func note_fact(session: GameSession, fact: StringName) -> void:
	if not String(fact).begins_with(Habitats.BEATEN):
		return
	for habitat in Habitats.ALL:
		if fact == StringName(Habitats.BEATEN + habitat) and Habitats.ease_in(session, habitat) != Habitats.Ease.CALM:
			session.world_state.set_fact(StringName(WORN_DAY + habitat), session.clock.day)


## Whether this was done, by the names in MEMORIES.
static func holds(deed: String, session: GameSession) -> bool:
	var facts := session.world_state
	match deed:
		"water_town":
			return WaterDecision.made(facts) == WaterDecision.TOWN
		"water_pool":
			return WaterDecision.made(facts) == WaterDecision.POOL
		"path_through":
			return PathDecision.made(facts) == PathDecision.THROUGH
		"path_around":
			return PathDecision.made(facts) == PathDecision.AROUND
		"path_lane":
			return PathDecision.made(facts) == PathDecision.LANE
		"herd":
			return _is_set(facts, PathDecision.HERD_SEEN)
		"herd_again":
			return _is_set(facts, PathDecision.HERD_SEEN_AGAIN)
		"ditch":
			return _is_set(facts, &"farms_ditch_open")
		"snags":
			var cleared: Variant = facts.get_fact(&"pool_snags_cleared", 0)
			return cleared is int and cleared >= Habitats.SNAGS
		"log_left":
			return str(facts.get_fact(&"nurse_log", "")) == "left"
		"log_broken":
			return str(facts.get_fact(&"nurse_log", "")) == "broken"
		"log_tended":
			return _is_set(facts, LOG_TENDED)
		"sheaves":
			return _is_set(facts, SHEAVES)
		"barrel":
			return _is_set(facts, BARREL)
		"tadpoles":
			return _is_set(facts, TADPOLES)
		"worn_farms":
			return _days_since_worn(session, [Habitats.FARMS]) < WORN_FOR
		"worn_fernwood":
			return _days_since_worn(session, [Habitats.FERNWOOD, Habitats.POOL]) < WORN_FOR
		"quiet_farms":
			return _is_quiet(_days_since_worn(session, [Habitats.FARMS]))
		"quiet_fernwood":
			return _is_quiet(_days_since_worn(session, [Habitats.FERNWOOD, Habitats.POOL]))
	assert(false, "Nobody knows the deed '%s'" % deed)
	return false


static func _is_set(facts: WorldState, fact: StringName) -> bool:
	return facts.get_fact(fact) is bool and facts.get_fact(fact)


static func _is_quiet(days: int) -> bool:
	return days >= WORN_FOR and days < QUIET_UNTIL


## A very long time where that never happened, and in older saves.
static func _days_since_worn(session: GameSession, habitats: Array[StringName]) -> int:
	var days := 1000
	for habitat in habitats:
		var day: Variant = session.world_state.get_fact(StringName(WORN_DAY + habitat), 0)
		if day is int and day > 0:
			days = mini(days, maxi(0, session.clock.day - day))
	return days


# --- What they remember now ---------------------------------------------------


## What this one has in mind when they see the player: one of MEMORIES, or nothing at all.
static func of(id: StringName, session: GameSession) -> Dictionary:
	for memory: Dictionary in MEMORIES.get(id, []):
		var is_done: bool = memory["if"].all(holds.bind(session))
		if is_done and not memory.get("unless", []).any(holds.bind(session)):
			return memory
	return {}


## What somebody does now when the player comes near. Whoever has come over once and has told
## it only greets from then on.
static func act_of(id: StringName, session: GameSession) -> Act:
	var memory := of(id, session)
	assert(not memory.is_empty())
	if memory.act == Act.COMES and is_told(id, session) and not has_gift(id, session):
		return Act.GREETS
	return memory.act


static func is_glad(id: StringName, session: GameSession) -> bool:
	var memory := of(id, session)
	return not memory.is_empty() and memory.act in GLAD


## What stands over them then.
static func call_of(id: StringName, session: GameSession) -> String:
	var memory := of(id, session)
	var is_old: bool = memory.act in GLAD and is_told(id, session) and not has_gift(id, session)
	return _named(AGAIN[id] if is_old else memory.calls, session)


static func silence_of(id: StringName, session: GameSession) -> String:
	return _named(of(id, session).get("silence", ""), session)


static func words_of(id: StringName, session: GameSession) -> PackedStringArray:
	var memory := of(id, session)
	var words := PackedStringArray(memory.get("words", []))
	if memory.has("asks") and not holds(memory.asks.unless, session):
		words.append(memory.asks.line)
	for index in words.size():
		words[index] = _named(words[index], session)
	return words


## Something small waits for the player here. Everybody gives something once.
static func has_gift(id: StringName, session: GameSession) -> bool:
	return of(id, session).has("gift") and not _is_set(session.world_state, StringName(GAVE + id))


## Hands it over, if there is room, and returns the words that go with it.
static func give(id: StringName, session: GameSession) -> PackedStringArray:
	if not has_gift(id, session):
		return []
	var memory := of(id, session)
	if session.inventory.add_item(ContentCatalog.item(memory.gift)) == 0:
		return [NO_ROOM]
	session.world_state.set_fact(StringName(GAVE + id), true)
	return [_named(memory.giving, session)]


static func _named(line: String, session: GameSession) -> String:
	return line.replace("{name}", session.familiar.called())


# --- What they have said ------------------------------------------------------


## They have said what they think. The journal keeps the last of it.
static func note_told(id: StringName, session: GameSession) -> void:
	var memory := of(id, session)
	var told := _told(session)
	if told.get(id, "") == memory.id:
		return
	# The latest at the end.
	told.erase(id)
	told[id] = memory.id
	var parts: PackedStringArray = []
	for who: StringName in told:
		parts.append("%s=%s" % [who, told[who]])
	session.world_state.set_fact(TOLD, ",".join(parts))


## They have spoken of what they have in mind now.
static func is_told(id: StringName, session: GameSession) -> bool:
	return _told(session).get(id, "") == of(id, session).get("id", "-")


static func has_heard_any(session: GameSession) -> bool:
	return not _told(session).is_empty()


## For the journal: what the latest two of this group have said, by who they are.
static func pages(group: StringName, session: GameSession) -> PackedStringArray:
	var lines: PackedStringArray = []
	var told := _told(session)
	for id: StringName in told:
		if id in GROUPS[group].people:
			lines.append("%s: \"%s\"" % [NAMES[id], _memory(id, told[id]).page])
	return lines.slice(-SHOWN)


## Person and memory. What a damaged or a later save has there and nobody knows is left out.
static func _told(session: GameSession) -> Dictionary:
	var result := {}
	for part in str(session.world_state.get_fact(TOLD, "")).split(",", false):
		var pair := part.split("=")
		if pair.size() == 2 and not _memory(StringName(pair[0]), pair[1]).is_empty():
			result[StringName(pair[0])] = pair[1]
	return result


static func _memory(id: StringName, memory_id: String) -> Dictionary:
	for memory: Dictionary in MEMORIES.get(id, []):
		if memory.id == memory_id:
			return memory
	return {}
