class_name BattleLayout
extends RefCounted
## Where everything of a battle stands, in pixels of its view: side by side, or one above
## the other in a window that is higher than wide. BattleScreen draws nothing beyond it.

## The size of the backdrops.
const BACKDROP := Vector2(640, 360)
## Where every backdrop has the two rings painted, in its own pixels, by side.
const RINGS: Array[Vector2] = [Vector2(170, 222), Vector2(462, 183)]

static var wide := BattleLayout.new()
static var upright := _make_upright()
## Where the battle gets one screen pixel for each of its own, as on a phone, its words are
## drawn twice as large and have more room: these are the same with larger boxes for them.
static var wide_large := _make_wide_large()
static var upright_large := _make_upright_large()

var view := Vector2(640, 360)
## How many times larger than TEXT_SIZE the words of the boxes are.
var words := 1
## Where the backdrop shows, and how much of its left side is cut off.
var field := Rect2(Vector2.ZERO, BACKDROP)
var cut := 0.0
## By side: the feet of the creatures, their cards, and where a tag is thrown from.
var feet: Array[Vector2] = RINGS.duplicate()
## By side: how far a creature may step from the middle of its ring towards the other,
## where it would be cut off at the edge of the view. It stays on its ring.
var steps: Array[float] = [0.0, 0.0]
var cards: Array[Rect2] = [Rect2(26, 247, 200, 52), Rect2(26, 16, 186, 40)]
var tag_from: Array[Vector2] = [Vector2(20, 236), Vector2(520, 90)]
## By side, where a card shows status and stages, and whether its rows go on upwards. Nothing
## of the other side, no box and no list lies in it, see BattleCard.place_tags(). The
## player's stops before the techniques; the opponent's before the rival.
var tag_rooms: Array[Rect2] = [Rect2(44, 207, 188, 38), Rect2(44, 58, 472, 38)]
var tags_up: Array[bool] = [true, false]
var rival := Rect2(516, 14, 106, 104)
## The events while they are played.
var message := Rect2(18, 305, 604, 47)
## Said beside the events in the first battle, and where the events are while it is.
var lesson := Rect2(232, 247, 390, 52)
var message_taught := Rect2(18, 305, 604, 47)
## What the opponent is about to do and what a command does. The lists cover it.
var hint := Rect2(232, 247, 390, 52)
## Techniques, Instinct, Switch, Offer Food and Withdraw, for a wild creature and for
## others, to whom no food can be offered.
var wild_commands: Array[Rect2] = _row([122, 124, 98, 122, 118], 5)
var commands: Array[Rect2] = _row([145, 145, 145, 0, 145], 8)
## The first technique, and from one to the next.
var technique := Rect2(232, 206, 390, 46)
var technique_step := 50.0
## The first friend, and from one to the next.
var friend := Rect2(232, 206, 193, 46)
var friend_step := Vector2(197, 50)
## Closes a list.
var back := Rect2(18, 305, 206, 47)
## Asks who comes in after a faint: words, not a box, so that nobody takes them for a
## button. In an upright window they stand above the list, and the list goes down by
## `asked_step`: nothing that looks like a button is left under the thumb.
var question := Rect2(30, 318, 190, 22)
var asked_step := 0.0


static func for_window(window: Vector2) -> BattleLayout:
	var is_upright := Upright.is_upright(window)
	var plain := upright if is_upright else wide
	if PixelView.battle_pixel(window, plain.view) >= LargeLetters.LARGER:
		return plain
	return upright_large if is_upright else wide_large


## The feet of both, in pixels of the backdrop.
func feet_in_picture() -> Array[Vector2]:
	var places: Array[Vector2] = []
	for place in feet:
		places.append(place - field.position + Vector2(cut, 0))
	return places


static func _make_upright() -> BattleLayout:
	var layout := BattleLayout.new()
	layout.view = Vector2(360, 640)
	layout.field = Rect2(0, 42, 360, 338)
	# Both rings are in the picture, and both stand on their own, at its two edges.
	layout.cut = 136.0
	layout.feet = [RINGS[0] - Vector2(layout.cut, 0) + layout.field.position, RINGS[1] - Vector2(layout.cut, 0) + layout.field.position]
	# The rings are 404 apart from their outer edges, more than the view is wide, and the
	# widest creatures reach far behind their feet. Each ring has room to step inwards.
	layout.steps = [44.0, 36.0]
	layout.cards = [Rect2(26, 324, 200, 52), Rect2(26, 10, 186, 40)]
	layout.tag_rooms = [Rect2(44, 284, 306, 38), Rect2(44, 52, 198, 38)]
	layout.tag_from = [Vector2(-10, 296), Vector2(330, 140)]
	layout.rival = Rect2(244, 10, 106, 104)
	layout.message = Rect2(10, 386, 340, 94)
	layout.lesson = Rect2(10, 486, 340, 52)
	layout.message_taught = layout.message
	layout.hint = Rect2(10, 386, 340, 66)
	layout.wild_commands = _pairs(5)
	layout.commands = _pairs(5)
	layout.commands[4] = layout.commands[3]
	layout.technique = Rect2(10, 386, 340, 60)
	layout.technique_step = 64.0
	layout.friend = Rect2(10, 386, 168, 46)
	layout.friend_step = Vector2(172, 50)
	layout.back = Rect2(10, 580, 340, 47)
	layout.question = Rect2(14, 388, 332, 22)
	layout.asked_step = 26.0
	return layout


## Each card above its own creature, with the name in a row of its own: the player's at
## the left with its tags below, the opponent's at the right with its tags in a column
## under its end. The rival's picture stands between the two creatures, the words take the
## place of the player's card above the commands, two lines for the hint and three for the
## events, and the lesson goes below the events. Nothing of a card lies on a creature of
## any species.
static func _make_wide_large() -> BattleLayout:
	var layout := BattleLayout.new()
	layout.words = 2
	layout.cards = [Rect2(26, 4, 288, 64), Rect2(396, 4, 236, 44)]
	layout.tag_rooms = [Rect2(44, 70, 214, 38), Rect2(556, 50, 80, 98)]
	layout.tags_up = [false, false]
	layout.tag_from = [Vector2(20, 60), Vector2(620, 40)]
	layout.rival = Rect2(259, 70, 106, 104)
	layout.hint = Rect2(18, 236, 604, 66)
	layout.message = Rect2(18, 236, 604, 116)
	layout.message_taught = Rect2(18, 236, 604, 74)
	layout.lesson = Rect2(18, 314, 604, 38)
	layout.question = Rect2(236, 176, 386, 30)
	return layout


## The opponent's card as upright, with its tags below. The player's card below its own
## creature's ring, with its tags above it at the right, then four lines for the hint and
## the commands a little lower. Nothing of a card lies on a creature of any species.
static func _make_upright_large() -> BattleLayout:
	var layout := _make_upright()
	layout.words = 2
	layout.cards = [Rect2(12, 280, 288, 64), Rect2(12, 4, 228, 44)]
	layout.tag_rooms = [Rect2(150, 240, 206, 38), Rect2(30, 50, 210, 38)]
	layout.tags_up = [true, false]
	layout.tag_from = [Vector2(-10, 300), Vector2(330, 30)]
	layout.hint = Rect2(10, 346, 340, 122)
	layout.message = Rect2(10, 386, 340, 121)
	layout.message_taught = layout.message
	layout.lesson = Rect2(10, 512, 340, 66)
	layout.wild_commands = _pairs(5, 470)
	layout.commands = _pairs(5, 470)
	layout.commands[4] = layout.commands[3]
	layout.back = Rect2(10, 590, 340, 47)
	layout.question = Rect2(14, 380, 332, 30)
	layout.asked_step = 34.0
	return layout


static func _row(widths: Array, gap: float) -> Array[Rect2]:
	var places: Array[Rect2] = []
	var x := 18.0
	for width: float in widths:
		places.append(Rect2(x, 305, width, 47))
		x += width + gap if width > 0 else 0.0
	return places


## Two and two, and a last one alone over the whole width.
static func _pairs(count: int, top := 460.0) -> Array[Rect2]:
	var places: Array[Rect2] = []
	for index in count:
		var width := 340.0 if index == count - 1 and index % 2 == 0 else 168.0
		places.append(Rect2(10 + 172 * (index % 2), top + 51 * (index / 2), width, 47))
	return places
