extends RefCounted
## The line to type in, on a page: a real text field over the one that the game draws. Only
## such a field brings up the keyboard of a phone, with its key for speaking, and the page gives it
## to a finger only when the finger touches the field itself.
##
## What is typed in it never comes to the game as keys.

signal submitted(words: String)
## A finger is on it, or it has been asked for. This comes before the game loses the keys.
signal wanted
signal left
signal closed

const MAKE := """
window.nokomonField ??= (() => {
	const field = document.createElement('input');
	Object.assign(field, {type: 'text', maxLength: 2000, autocomplete: 'off', enterKeyHint: 'send', id: 'nokomon-field'});
	Object.assign(field.style, {
		position: 'fixed', display: 'none', boxSizing: 'border-box', margin: 0, border: 0, outline: 'none', padding: '0 0.4em',
		borderRadius: 0, background: '#e6d9b8', color: '#2b1d16', fontFamily: 'ui-monospace, monospace', zIndex: 10,
	});
	document.body.append(field);
	let tell = () => {};
	const canvas = document.querySelector('canvas');
	field.addEventListener('pointerdown', () => tell('wanted', ''));
	field.addEventListener('focus', () => tell('wanted', ''));
	field.addEventListener('blur', () => tell('left', ''));
	for (const kind of ['keydown', 'keyup', 'keypress']) field.addEventListener(kind, (event) => {
		event.stopPropagation();
		if (kind !== 'keydown' || event.isComposing) return;
		if (event.key === 'Enter') { event.preventDefault(); tell('submitted', field.value); }
		if (event.key === 'Escape') { event.preventDefault(); tell('closed', ''); }
	});
	return {
		hear(told) { tell = told; },
		place(left, top, width, height) {
			const area = canvas.getBoundingClientRect();
			Object.assign(field.style, {
				display: 'block', left: area.left + left * area.width + 'px', top: area.top + top * area.height + 'px',
				width: width * area.width + 'px', height: height * area.height + 'px',
				// Smaller letters make an iPhone enlarge the whole page.
				fontSize: Math.max(16, height * area.height * 0.55) + 'px',
			});
		},
		hide() { field.style.display = 'none'; },
		focus() { field.focus(); },
		leave() { field.blur(); canvas.focus(); },
		text() { return field.value; },
		write(words) { field.value = words; },
		hint(words) { field.placeholder = words; },
	};
})();
"""

var _field: JavaScriptObject
## Kept, or the page could not call it.
var _told: JavaScriptObject
var _area := Rect2()


func _init() -> void:
	JavaScriptBridge.eval(MAKE, true)
	_field = JavaScriptBridge.get_interface("nokomonField")
	_told = JavaScriptBridge.create_callback(_on_told)
	_field.hear(_told)


func _on_told(told: Array) -> void:
	match told[0]:
		"submitted":
			submitted.emit(told[1])
		"wanted":
			wanted.emit()
		"left":
			left.emit()
		"closed":
			closed.emit()


## `area` in shares of the window.
func place(area: Rect2) -> void:
	if area != _area:
		_area = area
		_field.place(area.position.x, area.position.y, area.size.x, area.size.y)


func hide() -> void:
	_area = Rect2()
	_field.hide()


func focus() -> void:
	_field.focus()


## The keys go back to the game.
func leave() -> void:
	_field.leave()


func text() -> String:
	return _field.text()


func write(words: String) -> void:
	_field.write(words)


func hint(words: String) -> void:
	_field.hint(words)
