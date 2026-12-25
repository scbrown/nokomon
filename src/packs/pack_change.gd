@abstract
class_name PackChange
extends RefCounted
## One change of a pack: something of the game that is another way while the pack is on. There
## is one kind for each message of the workshop that a pack may hold, see PackFile.KINDS.
##
## read() looks at everything and changes nothing, and what it refuses never gets into the game.
## put() cannot fail any more, except where a file cannot be written.

## In messages and values a path of the game is written like this, and in no other way.
const PATH := "^res://[a-z0-9_]+(/[a-z0-9_]+)*\\.[a-z0-9]+$"
const NOT_THERE := "This game has no %s."

static var _path_form := RegEx.create_from_string(PATH)

## What it changes. Of two changes with the same key the later one wins.
var key := ""


## Take over what a message says. Returns why that cannot be, or "". `added` are the paths
## that the pack itself adds to the game before this change.
@abstract func read(message: Dictionary, added: Dictionary[String, StringName]) -> String


## Change the game. False if that failed; then nothing is changed.
@abstract func put() -> bool


## Everything is again as the game has it. Packs takes all changes back, the last one first.
@abstract func take_back() -> void


## Whether the later one of the two hides something of the other.
func meets(other: PackChange) -> bool:
	return key == other.key


## Whether this is the path of a file in this folder of the game with this ending. No way leads
## up, into a part of a file, or out of the game.
static func is_path(value: Variant, folder: String, ending: String) -> bool:
	return value is String and _path_form.search(value) != null and value.begins_with(folder) and value.get_extension() == ending


static func is_number(value: Variant, least: float, most: float) -> bool:
	return (value is float or value is int) and is_finite(value) and value >= least and value <= most


static func is_whole(value: Variant, least: float, most: float) -> bool:
	return is_number(value, least, most) and value == floorf(value)
