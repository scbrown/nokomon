class_name SmallAnimal
extends Sprite2D
## The picture of one of the small animals of a habitat. SmallLife decides what it does.

const PICTURE := "small_%s_%s"
## A wing beats, and a frog breathes, once in so long.
const BEAT_SECONDS := 0.12
const BREATH_SECONDS := 0.9
## A pecking bird has its head down for half of this.
const PECK_SECONDS := 0.3
const HOP_SECONDS := 0.16
const SHADOW_RADII := Vector2i(4, 1)

var kind: StringName
var life: SmallLife
var _shadow: Node2D


## `its_kind` is finch, lark, wagtail, frog or moorhen.
func _init(its_kind: StringName, rules: SmallLife) -> void:
	kind = its_kind
	life = rules
	centered = false
	scale = Vector2.ONE * ExplorationWorld.PIXEL
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shadow = Node2D.new()
	_shadow.show_behind_parent = true
	_shadow.draw.connect(func() -> void:
		for row in VisibleCreature.shadow_rows(Vector2(0, -1), SHADOW_RADII, 1):
			_shadow.draw_rect(row, VisibleCreature.SHADOW)
	)
	add_child(_shadow)
	# Who swims has none.
	_shadow.visible = kind != &"moorhen"
	show_life()


## Whether there is anything of it to see.
func is_seen() -> bool:
	return visible and modulate.a > 0.5


func show_life() -> void:
	visible = not life.is_away()
	if not visible:
		return
	var picture := WorldArt.generated(PICTURE % [kind, _pose()])
	if texture != picture:
		texture = picture
	flip_h = life.faces_right
	# On whole source pixels, like everything else.
	var hop := 1.0 if life.state == SmallLife.State.HOP and life.kind != SmallLife.Kind.SWIMMER and fmod(life.seconds, HOP_SECONDS * 2) < HOP_SECONDS else 0.0
	var up := roundf(life.height / ExplorationWorld.PIXEL) + hop
	offset = Vector2(-floorf(picture.get_width() / 2.0), -picture.get_height() - up)
	position = life.place.round()
	modulate.a = snappedf(life.opacity(), 0.25)


func _pose() -> String:
	var leaves := life.state in [SmallLife.State.LEAVE, SmallLife.State.RETURN]
	var beat := int(life.seconds / BEAT_SECONDS) % 2
	match life.kind:
		SmallLife.Kind.SWIMMER:
			return str(int(life.seconds / BREATH_SECONDS) % 2)
		SmallLife.Kind.FROG:
			if life.state in [SmallLife.State.LEAVE, SmallLife.State.HOP]:
				return "leap"
			return "breathe" if int(life.seconds / BREATH_SECONDS) % 2 == 1 else "sit"
	if leaves:
		return "fly_%d" % beat
	if life.state == SmallLife.State.PECK and fmod(life.seconds, PECK_SECONDS) < PECK_SECONDS / 2:
		return "peck"
	return "sit"
