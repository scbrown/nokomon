extends WorldFeature
## Somebody made up for a test of who answers a press: people standing at places, each with
## a mark over them, who talk when asked, or say no. Without places it has no mark at all and
## still takes every press, as a feature that answers without a mark would.

const SAYS := "A made-up line."

## Where each one stands, by their name.
var people: Dictionary[StringName, Vector2] = {}
var reach := 40.0
var takes := true
var last := false
## How often interact() was asked, and by whom it was taken.
var asked := 0
var talked: Array[StringName] = []


func answers_last() -> bool:
	return last


func answerer(place: Vector2) -> StringName:
	var nearest := &""
	var distance := reach
	for id in people:
		if people[id].distance_to(place) <= distance:
			distance = people[id].distance_to(place)
			nearest = id
	return nearest


func mark_over(place: Vector2) -> Vector2:
	var id := answerer(place)
	return NOBODY if id.is_empty() else WorldArt.over_person(people[id])


func interact(place: Vector2) -> bool:
	asked += 1
	if not takes:
		return false
	var id := answerer(place)
	talked.append(id)
	dialogue.say(String(id), [SAYS])
	return true
