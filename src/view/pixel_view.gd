class_name PixelView
extends Node
## Decides how many screen pixels one source pixel gets, so that it is always a
## whole number and no pixel of a picture is drawn wider than the next one.
##
## This node, an autoload, fits the interface to the window. The camera of the
## world, the battle and the start menu's picture ask the functions below for
## their own size. All sizes here are in screen pixels.
##
## It also remembers whether the player wants the whole screen.

## Interface and world are laid out with three units for a source pixel.
const PIXEL := ExplorationWorld.PIXEL
## The world never shows people smaller than this.
const SMALLEST_WORLD_PIXEL := 2
## Four tiles, in source pixels: a phone held upright always sees this much of
## the world from left to right, whatever lies above and below.
const NARROWEST := 128
## The size the interface is laid out for, and the one for a window that is higher than
## wide. Every screen has room in both.
const LAYOUT := Vector2i(1280, 720)
const UPRIGHT_LAYOUT := Vector2i(720, 1280)
## The letters of the interface have two units for a pixel, so at half the size they are
## whole. A window with a little more room than that gets a larger layout instead of
## uneven letters.
const HALF := 0.5
const NEARLY_HALF := 0.6
## Smaller windows are not allowed where the game has a say. Half the layouts.
const SMALLEST_WINDOW := Vector2i(640, 360)
const SMALLEST_UPRIGHT := Vector2i(360, 640)
## Sizes that are a whole number but for a rounding error count as whole.
const ALMOST := 0.001

static var screen_settings := ScreenSettings.new()


func _ready() -> void:
	get_window().size_changed.connect(_fit_interface)
	_fit_interface()
	# A test or tool runs the engine with a script of its own. A browser gives the window
	# any size, and the whole screen only to a player who has just asked for it.
	if get_tree().get_script() == null and not OS.has_feature("web"):
		var window := get_window()
		screen_settings.path = ScreenSettings.PATH
		screen_settings.read(DisplayServer.screen_get_size(window.current_screen), window.size)
		if screen_settings.full_screen:
			window.mode = Window.MODE_FULLSCREEN
		window.size_changed.connect(_limit_window)
		_limit_window()


## Safari on an iPhone gives the whole screen to films only. A button that does nothing would
## look broken, so the menus leave it out there.
static func has_full_screen() -> bool:
	if not OS.has_feature("web"):
		return true
	return JavaScriptBridge.eval("Boolean(document.fullscreenEnabled || document.webkitFullscreenEnabled)", true) == true


## As the player chooses it in a menu; it is kept for the next start.
static func show_full_screen(window: Window, full_screen: bool) -> void:
	window.mode = Window.MODE_FULLSCREEN if full_screen else Window.MODE_WINDOWED
	screen_settings.full_screen = full_screen
	screen_settings.write()


## The project stretches the interface to the window. This takes that back to
## the next whole pixel.
func _fit_interface() -> void:
	var window := get_window()
	var layout := layout_for(window.size)
	if window.content_scale_size != layout:
		window.content_scale_size = layout
	var stretched := fit(window.size, layout)
	if stretched <= 0.0:
		return
	var filter := filter_at(interface_scale(stretched) / HALF)
	window.canvas_item_default_texture_filter = (
		Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR if filter == CanvasItem.TEXTURE_FILTER_LINEAR
		else Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	)
	var factor := interface_scale(stretched) / stretched
	if not is_equal_approx(window.content_scale_factor, factor):
		window.content_scale_factor = factor


static func layout_for(window: Vector2) -> Vector2i:
	return UPRIGHT_LAYOUT if Upright.is_upright(window) else LAYOUT


## Keeps the player from making the window too small to read. It can still be turned from
## one shape to the other, because the limit turns with it.
func _limit_window() -> void:
	get_window().min_size = SMALLEST_UPRIGHT if Upright.is_upright(get_window().size) else SMALLEST_WINDOW


## How often a layout of this size goes into the window.
static func fit(window: Vector2, layout: Vector2) -> float:
	return minf(window.x / layout.x, window.y / layout.y)


## Screen pixels for one unit of the interface. In a window smaller than the
## layout, less than the full size would make the words too small to read.
static func interface_scale(stretched: float) -> float:
	if stretched >= HALF and stretched < NEARLY_HALF:
		return HALF
	if stretched < 1.0:
		return stretched
	return floorf(stretched * PIXEL + ALMOST) / PIXEL


## Screen pixels for one source pixel of the world: the same as in the interface
## or, in a small window, the nearest whole number. `shown` is all there is to
## see, in source pixels; the world is drawn larger before the view would leave it.
static func world_pixel(window: Vector2, stretched: float, shown: Vector2) -> int:
	var size := stretched * PIXEL
	var pixel := maxi(SMALLEST_WORLD_PIXEL, roundi(size) if stretched < 1.0 else floori(size + ALMOST))
	var filling := mini(covering(window, shown), maxi(1, floori(window.x / NARROWEST)))
	return maxi(pixel, filling)


## Where a pixel of a letter gets less than one of the screen, sharp pixels would leave
## out even more strokes. A letter that is one pixel wide can be lost all the same, so
## SMALLEST_WINDOW is the smallest that is good to read.
static func filter_at(letter_pixel: float) -> CanvasItem.TextureFilter:
	return CanvasItem.TEXTURE_FILTER_LINEAR if letter_pixel < 1.0 - ALMOST else CanvasItem.TEXTURE_FILTER_NEAREST


## The smallest whole number at which a picture of this size fills the window.
static func covering(window: Vector2, picture: Vector2) -> int:
	return ceili(maxf(window.x / picture.x, window.y / picture.y) - ALMOST)


## Screen pixels for one pixel of a battle, whose creatures are drawn at twice
## that. Below 2 the next whole number could be half the size and too small to
## read, so there only the creatures keep whole pixels, and below 1 nothing does.
static func battle_pixel(window: Vector2, view: Vector2) -> float:
	var size := fit(window, view) + ALMOST
	if size < 1.0:
		return size
	return floorf(size) if size >= 2.0 else floorf(size * 2.0) / 2.0


## Screen pixels for one unit of the interface, across and down, as it is drawn
## now. Godot rounds the size of the layout, so the two can differ a little.
static func drawn_scale(viewport: Viewport) -> Vector2:
	return viewport.get_stretch_transform().get_scale()


## The size of the window that the viewport fills.
static func window_size(viewport: Viewport) -> Vector2:
	return viewport.get_visible_rect().size * drawn_scale(viewport)


## How often the interface's layout goes into the window that shows this.
static func stretched(viewport: Viewport) -> float:
	return fit(window_size(viewport), (viewport as Window).content_scale_size)


## Put a place on whole screen pixels.
static func on_screen_pixels(place: Vector2, viewport: Viewport) -> Vector2:
	var scale := drawn_scale(viewport)
	return (place * scale).round() / scale
