extends Node
## Who writes the spoken words down. There are three ways:
##
## - the workshop, which knows the names of the game: it gets the sound;
## - the browser on the device itself, where it can;
## - the service of the browser's maker. The sound leaves the house then, so somebody has to
##   turn it on, and it is off again as soon as another way is chosen.
##
## A browser may offer this and still stay silent, an iPhone above all. So whoever gives no sign for
## three seconds has failed, and the panel offers the next way.

## The words, and which way they came.
signal heard(words: String, way: String)
## What the browser has understood so far.
signal hearing(words: String)
signal listening
signal failed(why: String)

const WORKSHOP := "workshop"
const DEVICE := "device"
const SERVICE := "service"
const NAMES: Dictionary[String, String] = {WORKSHOP: "workshop", DEVICE: "browser", SERVICE: "service"}
const SILENT_MSEC := 3000
## The workshop has to receive the sound first and then listens to all of it.
const WORKSHOP_SILENT_MSEC := 10_000

const RECOGNISER := """
window.nokomonWords ??= (() => {
	const Recogniser = window.SpeechRecognition || window.webkitSpeechRecognition;
	const lang = 'en-US';
	let current = null;
	return {
		look(told) {
			if (!Recogniser) return;
			told('service', '');
			Recogniser.available?.({langs: [lang], processLocally: true})
				.then((state) => { if (state === 'available') told('device', ''); }).catch(() => {});
		},
		start(told, onDevice, names) {
			const mine = current = new Recogniser();
			let done = '', open = '', isOver = false;
			const end = (kind, words) => { if (!isOver) { isOver = true; told(kind, words); } };
			Object.assign(mine, {lang, continuous: true, interimResults: true});
			if (onDevice) {
				mine.processLocally = true;
				try { mine.phrases = names.split(',').map((name) => new SpeechRecognitionPhrase(name, 4)); } catch {}
			}
			mine.onstart = () => told('listening', '');
			mine.onresult = (event) => {
				done = open = '';
				for (const result of event.results) {
					if (result.isFinal) done += result[0].transcript; else open += result[0].transcript;
				}
				told('hearing', (done + open).trim());
			};
			mine.onerror = (event) => { if (event.error !== 'aborted') end('failed', event.error); };
			mine.onend = () => end('words', (done + open).trim());
			try { mine.start(); } catch (error) { end('failed', String(error)); }
		},
		stop() { current?.stop(); },
		drop() { if (current) { current.onend = current.onresult = null; current.abort(); current = null; } },
	};
})();
"""

var link: Node
var way := WORKSHOP
## What this device can do.
var ways: Array[String] = [WORKSHOP]

var _words: JavaScriptObject
## Kept, or the browser could not call it.
var _told: JavaScriptObject
## When somebody has to give a sign at the latest; 0 while nobody has to.
var _until := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	link.sounds.failed.connect(_fail)
	link.sounds.listening.connect(listening.emit)
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval(RECOGNISER, true)
	_words = JavaScriptBridge.get_interface("nokomonWords")
	_told = JavaScriptBridge.create_callback(_on_told)
	_words.look(_told)


func _process(_delta: float) -> void:
	if _until > 0 and Time.get_ticks_msec() > _until:
		if way != WORKSHOP:
			_words.drop()
		_fail("Nobody has written that down.")


func use(another: String) -> void:
	way = another
	_until = 0
	link.keep("way", way)


## The way after this one. The last one leads to the first.
func next() -> String:
	return ways[(ways.find(way) + 1) % ways.size()]


## Another way that keeps the sound in the house, or the same if there is none.
func other_at_home() -> String:
	for one in ways:
		if one != way and one != SERVICE:
			return one
	return way


func listen() -> void:
	_until = 0
	if way == WORKSHOP:
		link.sounds.listen()
		return
	link.sounds.be_silent()
	link.sounds.is_listening = true
	_until = Time.get_ticks_msec() + SILENT_MSEC
	var names := ContentCatalog.creatures().map(func(creature: CreatureDefinition) -> String: return creature.species_name)
	_words.start(_told, way == DEVICE, ",".join(names))


func stop(keeps: bool) -> void:
	if way == WORKSHOP:
		link.sounds.stop_listening(keeps)
		return
	link.sounds.is_listening = false
	if keeps:
		_until = Time.get_ticks_msec() + SILENT_MSEC
		_words.stop()
	else:
		_until = 0
		_words.drop()


## A recording is on its way to the workshop.
func expect_words() -> void:
	_until = Time.get_ticks_msec() + WORKSHOP_SILENT_MSEC


func got_words() -> void:
	_until = 0


func _fail(why: String) -> void:
	_until = 0
	link.sounds.is_listening = false
	failed.emit(why)


func _on_told(told: Array) -> void:
	match told[0]:
		SERVICE, DEVICE:
			# In the order in which they are offered.
			ways.assign([WORKSHOP, DEVICE, SERVICE].filter(func(one: String) -> bool: return one in ways or one == told[0]))
			var kept := str(link.kept("way", WORKSHOP))
			if kept == told[0]:
				way = kept
		"listening":
			if link.sounds.is_listening:
				_until = 0
			listening.emit()
		"hearing":
			hearing.emit(told[1])
		"words":
			var was_waiting := _until > 0
			_until = 0
			if not String(told[1]).is_empty():
				heard.emit(told[1], way)
			elif was_waiting:
				_fail("Nothing was understood.")
		"failed":
			_fail("The browser cannot do it: %s." % told[1])
