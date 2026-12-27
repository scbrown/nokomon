class_name ReportSending
extends Node
## Where a bug report goes. Only a page that serves the game with
## `<meta name="nokomon-reports" content="/some/path">` takes reports, and only at an
## address of its own origin: then a report is sent there as application/json. Without
## that line nothing is sent and no request is made; the player keeps the report as a file.
##
## The answer is read, not only its number. The page answers, and the book's answer table
## (making/bug-reports.md) names the same pairs:
##   201 {"status": "received"}: stored, also for a repeat of an id it has stored. A thank-you.
##   200 {"status": "blocked", "reply": TEXT}: nothing stored; the player sees the reply and
##   may send the report again without words.
##   400, 411, 413, 415 {"error": TEXT}: never taken, so it is offered as a file.
## Only a definite temporary failure permits a retry. An interrupted request may have
## received a refusal, so the player can save it but the game never replays it.

## Each retry can finish while the next one is still waiting.
signal answer_ready(answered: Dictionary)

## KEPT: thanked for. BLOCKED: refused with a reply, nothing kept. REFUSED: never taken.
## WAITS: queued for retry. UNKNOWN: delivery uncertain. UNSENT: no slot, no POST.
enum Outcome { KEPT, BLOCKED, REFUSED, WAITS, UNKNOWN, UNSENT }

const META := "nokomon-reports"
const FOLDER := "user://reports"
const WAITING := "user://reports/waiting"
const KEPT := 5
const SENT := "Thank you, it is written down."
const NOT_SENT := "It could not be sent now. It is kept and goes at the next start, or save it as a file."
const NOT_KEPT := "The report could not be kept."
const NO_SPACE := "The report could not be queued. Save it as a file instead."
const UNCERTAIN := "We could not confirm delivery. It will not be sent again. You can save a file."
const BLOCKED_TELL := "Nothing was written down."
const REFUSED_TELL := "The page does not take this report. Save it as a file instead."
## Statuses that will never take the report, however often it is sent.
const NEVER: Array[int] = [400, 411, 413, 415]
## A longer answer is not read, and so not understood.
const MOST_ANSWER_BYTES := 4096
## The one status and word that confirm a report was stored.
const STORED_STATUS := 201
const STORED_WORD := "received"
## The one status and word of a report refused for its words, with a reply.
const BLOCKED_STATUS := 200
const BLOCKED_WORD := "blocked"

## Sends a report and returns its answer, {"status": int, "body": String}, status 0 for none:
## (url, text) -> Dictionary, awaited. A test replaces it to see every request that would leave.
var post := _post
## The address reports go to, or empty. Read once, at the start.
var address := ""
## Where reports are kept as files, and where those that wait to be sent are.
var folder := FOLDER
var waiting := WAITING


func _ready() -> void:
	address = resolve(_meta_content(), _page_address())


## The address that `content` names for a page at `page`, or empty when it names none
## or another origin. Only `/a/path` and a full address of the same origin are taken.
static func resolve(content: String, page: String) -> String:
	var origin := origin_of(page)
	content = content.strip_edges()
	if origin.is_empty() or content.is_empty() or not _is_plain(content):
		return ""
	if content.begins_with("/"):
		# Two slashes, or a backslash a browser takes for one, name another host.
		if content.begins_with("//") or content.begins_with("/\\"):
			return ""
		return origin + content
	var path_starts := content.find("/", content.find("://") + 3) if content.contains("://") else -1
	if path_starts > 0 and content.left(path_starts).to_lower() == origin:
		return origin + content.substr(path_starts)
	return ""


## scheme://host[:port] of an http or https address, in small letters, or empty.
static func origin_of(page: String) -> String:
	var scheme_ends := page.find("://")
	if scheme_ends < 0:
		return ""
	var scheme := page.left(scheme_ends).to_lower()
	if scheme != "http" and scheme != "https":
		return ""
	var rest := page.substr(scheme_ends + 3)
	var host_ends := rest.length()
	for mark in ["/", "?", "#"]:
		var at := rest.find(mark)
		if at >= 0:
			host_ends = mini(host_ends, at)
	var host := rest.left(host_ends).to_lower()
	if host.is_empty() or host.contains("@") or host.contains("\\"):
		return ""
	return scheme + "://" + host


static func _is_plain(text: String) -> bool:
	for letter in text:
		if letter.unicode_at(0) <= 32 or letter == "\\":
			return false
	return true


## What an answer means: {"outcome": Outcome, "reply": String}, the reply only when blocked.
static func answer(status: int, body: String) -> Dictionary:
	if status in NEVER:
		return {"outcome": Outcome.REFUSED, "reply": ""}
	if status < 200 or status >= 300 or body.to_utf8_buffer().size() > MOST_ANSWER_BYTES:
		return {"outcome": Outcome.WAITS, "reply": ""}
	var json := JSON.new()
	if json.parse(body) != OK:
		return {"outcome": Outcome.WAITS, "reply": ""}
	var said: Variant = json.data
	if not said is Dictionary or not said.get("status") is String:
		return {"outcome": Outcome.WAITS, "reply": ""}
	if status == STORED_STATUS and said.status == STORED_WORD:
		return {"outcome": Outcome.KEPT, "reply": ""}
	if status == BLOCKED_STATUS and said.status == BLOCKED_WORD:
		var reply: Variant = said.get("reply")
		if reply is String and not plain(reply).strip_edges().is_empty():
			return {"outcome": Outcome.BLOCKED, "reply": plain(reply).strip_edges()}
	return {"outcome": Outcome.WAITS, "reply": ""}


## The text without the letters that steer a terminal or turn the text: the C0 and C1 controls
## but the new line, and the marks of direction. A Label shows the rest as it is, never as markup.
static func plain(text: String) -> String:
	var result := ""
	for letter in text:
		var code := letter.unicode_at(0)
		if (code < 32 and letter != "\n") or (code >= 127 and code < 160) or (code >= 0x202a and code <= 0x202e) or (code >= 0x2066 and code <= 0x2069):
			continue
		result += letter
	return result


## Sends the report, or keeps it to send later: {"outcome", "reply", "tell"}, with what to tell
## the player. Empty without an address.
func send(text: String, id: String) -> Dictionary:
	if address.is_empty():
		return {}
	var declined := {"outcome": Outcome.UNSENT, "tell": NO_SPACE, "text": text, "reply": "", "path": ""}
	var release := await _lock("id:" + id)
	if not release.is_valid():
		return declined
	var claim := _pending(text, false)
	var path := await _reserve(claim, id)
	var result := declined
	if not path.is_empty():
		result = await _deliver(path, text, claim)
	release.call()
	return result


## Hold the ID until the POST settles. A second tab must skip a busy report,
## including when it tries to dismiss a file offer during delivery. Only new
## reservations also need the short lock covering the five-slot count.
static var _local_locks := {}


func _lock(key: String) -> Callable:
	if not OS.has_feature("web"):
		var name := waiting + "/" + key
		if _local_locks.has(name):
			return Callable()
		_local_locks[name] = true
		return func() -> void: _local_locks.erase(name)
	var window := JavaScriptBridge.get_interface("window")
	window.nokomonLockKey = key
	JavaScriptBridge.eval("""(() => {
		const key = window.nokomonLockKey;
		delete window.nokomonLockKey;
		const ticket = {state: 'waiting'};
		const fail = () => { ticket.state = 'failed'; };
		try {
			navigator.locks.request('nokomon:reports:' + key,
				{ifAvailable: key !== 'slots'}, lock => {
					if (!lock) return fail();
					return new Promise(resolve => {
						ticket.release = resolve;
						ticket.state = 'held';
					});
				}).catch(fail);
		} catch (_) { fail(); }
		window.nokomonTicket = ticket;
	})()""", true)
	var ticket: JavaScriptObject = window.nokomonTicket
	window.nokomonTicket = null
	if ticket == null:
		return Callable()
	while ticket.state == "waiting":
		await get_tree().process_frame
	if ticket.state != "held":
		return Callable()
	return func() -> void: ticket.release()


func _id(path: String) -> String:
	return path.get_file().get_basename().get_slice("-", 1)


## Reserve room for the reply in the same storage slot. Only a ready record
## may leave the browser. Old bare reports could already have been posted.
func _pending(text: String, ready: bool) -> String:
	return JSON.stringify({"attempt": ReportFormat.new_id(), "ready": ready, "text": text, "reserve": " ".repeat(MOST_ANSWER_BYTES + 128)})


func _deliver(path: String, text: String, claim: String) -> Dictionary:
	var answered: Dictionary = await post.call(address, text)
	var current := _matches(path, claim)
	var status := int(answered.get("status", 0))
	var meant := answer(status, String(answered.get("body", "")))
	match meant.outcome:
		Outcome.KEPT:
			meant["persisted"] = current and _retire(path)
			meant["tell"] = SENT
		Outcome.BLOCKED, Outcome.REFUSED:
			meant["text"] = text
			meant["attempt"] = ReportFormat.new_id()
			var record := JSON.stringify(meant)
			var saved := path if current else ""
			# Replace atomically. If replacement is denied, keep a separate
			# answer alongside the inert original until acknowledgment.
			if current and not _write(path, record):
				saved = path.get_basename() + ".answer"
				if not _write(saved, record):
					saved = ""
			meant["persisted"] = not saved.is_empty()
			meant["path"] = saved
			meant["snapshot"] = record
			meant["original"] = claim
			meant["tell"] = BLOCKED_TELL if meant.outcome == Outcome.BLOCKED else REFUSED_TELL
		_:
			if current and status in [409, 429, 503] and _write(path, _pending(text, true)):
				meant["tell"] = NOT_SENT
			else:
				return _unknown(path, text, claim)
	return meant


func _matches(path: String, snapshot: String) -> bool:
	if snapshot.is_empty() or _read(path) != snapshot:
		return false
	return not path.ends_with(".json") or (path.get_file().get_basename() + ".answer") not in _files()


func _unknown(path: String, text: String, snapshot: String) -> Dictionary:
	return {"outcome": Outcome.UNKNOWN, "reply": "", "tell": UNCERTAIN, "snapshot": snapshot, "text": text, "path": path}


func _record(path: String) -> Dictionary:
	var raw := _read(path)
	if raw.is_empty():
		return {}
	var json := JSON.new()
	if json.parse(raw) == OK and json.data is Dictionary:
		var saved: Dictionary = json.data
		if saved.get("text") is String:
			if path.ends_with(".json") and saved.get("ready") is bool and saved.has("reserve"):
				saved["snapshot"] = raw
				return saved if saved.ready else _unknown(path, saved.text, raw)
			var outcome: Variant = saved.get("outcome")
			if (outcome == Outcome.BLOCKED or outcome == Outcome.REFUSED) and saved.get("reply") is String:
				var result := {"snapshot": raw, "outcome": int(saved.outcome), "reply": plain(saved.reply), "text": saved.text, "path": path}
				if path.ends_with(".answer"):
					result["original"] = _read(path.get_basename() + ".json")
				return result
	return _unknown(path, raw, raw) if path.ends_with(".json") else {}


## A separate answer from an earlier version or a failed replacement
## supersedes its matching report, even when both files survived.
func _records() -> Dictionary:
	var records := {}
	var files := _files()
	files.sort()
	for file in files:
		if file.ends_with(".json") and file.get_basename() + ".answer" in files:
			continue
		if file.ends_with(".json") or file.ends_with(".answer"):
			var path := waiting.path_join(file)
			var record := _record(path)
			if not record.is_empty():
				records[path] = record
	return records


func saved_answers() -> Array:
	var answers := []
	for record: Dictionary in _records().values():
		if record.has("outcome"):
			answers.append(record)
	return answers


func shown(answered: Dictionary) -> bool:
	var path: String = answered.path
	if path.is_empty():
		return false
	var release := await _lock("id:" + _id(path))
	if not release.is_valid():
		return false
	var retired := _matches(path, answered.snapshot) and _dismiss(answered)
	release.call()
	return retired


func _dismiss(answered: Dictionary) -> bool:
	var path: String = answered.path
	if path.ends_with(".answer"):
		var original := path.get_basename() + ".json"
		if original.get_file() in _files() and not _read(original).is_empty():
			if _read(original) != answered.original or not _retire(original):
				return false
	return _retire(path)


func send_waiting() -> void:
	if address.is_empty():
		return
	var records := _records()
	for path: String in records:
		var record: Dictionary = records[path]
		if not record.get("ready", false):
			continue
		var release := await _lock("id:" + _id(path))
		if not release.is_valid():
			continue
		var claim := _pending(record.text, false)
		var meant := {}
		if _matches(path, record.snapshot) and _write(path, claim):
			meant = await _deliver(path, record.text, claim)
		release.call()
		if meant.get("outcome") in [Outcome.BLOCKED, Outcome.REFUSED, Outcome.UNKNOWN]:
			answer_ready.emit(meant)


## Web file writes can still be waiting for IndexedDB when the page reloads.
## Use synchronous, origin-local storage for the outbox. Pass data separately
## from the script, and treat denied storage and quota errors as failed writes.
func _browser(operation: String, path := "", text := "") -> Variant:
	var window := JavaScriptBridge.get_interface("window")
	window.nokomonOutbox = JavaScriptBridge.create_object("Array", operation, path, text)
	return JavaScriptBridge.eval("""(function(){
		const [op, path, text] = window.nokomonOutbox;
		delete window.nokomonOutbox;
		try {
			const store = window.localStorage;
			const prefix = 'nokomon:reports:';
			const key = prefix + path;
			switch (op) {
				case 'list': return JSON.stringify(Object.keys(store)
					.filter(k => k.startsWith(prefix + path))
					.map(k => k.slice(prefix.length + path.length)));
				case 'read': return store.getItem(key);
				case 'remove': store.removeItem(key); return store.getItem(key) === null;
				case 'write': store.setItem(key, text); return store.getItem(key) === text;
			}
		} catch (_) { return null; }
	})()""", true)


func _files() -> PackedStringArray:
	if OS.has_feature("web"):
		var names: Variant = _browser("list", waiting + "/")
		return PackedStringArray(JSON.parse_string(names)) if names is String else PackedStringArray()
	return DirAccess.get_files_at(waiting) if DirAccess.dir_exists_absolute(waiting) else PackedStringArray()


func _read(path: String) -> String:
	if OS.has_feature("web"):
		var value: Variant = _browser("read", path)
		return value if value is String else ""
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""


func _remove(path: String) -> bool:
	if OS.has_feature("web"):
		return true if _browser("remove", path) else false
	return DirAccess.remove_absolute(path) == OK


func _retire(path: String) -> bool:
	return _remove(path) or _write(path, "")


func _write(path: String, text: String) -> bool:
	if OS.has_feature("web"):
		return true if _browser("write", path, text) else false
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	var stored := file.store_string(text)
	file.close()
	if stored and DirAccess.rename_absolute(path + ".tmp", path) == OK:
		return true
	DirAccess.remove_absolute(path + ".tmp")
	return false


func keep_waiting(text: String, id: String) -> String:
	var release := await _lock("id:" + id)
	if not release.is_valid():
		return ""
	var path := await _reserve(_pending(text, true), id)
	release.call()
	return path


func _reserve(record: String, id: String) -> String:
	var release := await _lock("slots")
	if not release.is_valid():
		return ""
	var path := _insert(record, id)
	release.call()
	return path


func _insert(record: String, id: String) -> String:
	if not OS.has_feature("web") and DirAccess.make_dir_recursive_absolute(waiting) != OK:
		return ""
	var records := _records()
	for existing: String in records:
		if _id(existing) == id:
			return ""
	if _waiting_count(records) >= KEPT:
		return ""
	var path := waiting.path_join("%d-%s.json" % [int(Time.get_unix_time_from_system() * 1000), id])
	return path if _write(path, record) else ""


func waiting_count() -> int:
	return _waiting_count(_records())


func _waiting_count(records: Dictionary) -> int:
	var count := 0
	for record: Dictionary in records.values():
		if record.has("ready") or record.get("outcome") == Outcome.UNKNOWN:
			count += 1
	return count


## The report as a file the player has: a download, or the share sheet where there is
## one, in a browser; elsewhere a file in a folder that the answer names.
func save_file(text: String, id: String) -> String:
	var name := "nokomon-report-%s-%s.json" % [Time.get_datetime_string_from_system(true).replace(":", "-").replace("T", "-"), id.left(8)]
	if OS.has_feature("web"):
		_offer_in_browser(text, name)
		return "The report is %s as %s." % ["shared or downloaded" if _can_share() else "downloaded", name]
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder.path_join(name)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return NOT_KEPT
	file.store_string(text)
	file.close()
	return "The report is kept in the folder %s, as %s." % [ProjectSettings.globalize_path(folder), name]


## A redirect is not followed: the report goes to the page's own address and nowhere else, and
## an answer that sends it on is no thank-you. A longer answer than is read is none.
func _post(url: String, text: String) -> Dictionary:
	var request := HTTPRequest.new()
	request.timeout = 20.0
	request.max_redirects = 0
	request.body_size_limit = MOST_ANSWER_BYTES
	add_child(request)
	if request.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, text) != OK:
		request.queue_free()
		return {"status": 0, "body": ""}
	var answered: Array = await request.request_completed
	request.queue_free()
	if answered[0] != HTTPRequest.RESULT_SUCCESS:
		return {"status": 0, "body": ""}
	return {"status": answered[1], "body": (answered[3] as PackedByteArray).get_string_from_utf8()}


func _meta_content() -> String:
	if not OS.has_feature("web"):
		return ""
	var content: Variant = JavaScriptBridge.eval(
		"(function(){var m=document.querySelector('meta[name=\"%s\"]');return m?String(m.getAttribute('content')||''):'';})()" % META,
		true
	)
	return content if content is String else ""


func _page_address() -> String:
	if not OS.has_feature("web"):
		return ""
	var page: Variant = JavaScriptBridge.eval("String(window.location.href)", true)
	return page if page is String else ""


func _can_share() -> bool:
	return OS.has_feature("web") and JavaScriptBridge.eval(
		"!!(navigator.canShare&&navigator.canShare({files:[new File(['{}'],'a.json',{type:'application/json'})]}))", true
	) == true


## The share sheet where the browser has one, else a download.
func _offer_in_browser(text: String, name: String) -> void:
	if not _can_share():
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), name, "application/json")
		return
	var window := JavaScriptBridge.get_interface("window")
	window.nokomonReport = text
	window.nokomonReportName = name
	JavaScriptBridge.eval("""(function(){
		var t=window.nokomonReport,n=window.nokomonReportName;delete window.nokomonReport;
		var f=new File([t],n,{type:'application/json'});
		navigator.share({files:[f]}).catch(function(){
			var a=document.createElement('a');a.href=URL.createObjectURL(f);a.download=n;a.click();
			setTimeout(function(){URL.revokeObjectURL(a.href);},1000);
		});
	})()""", true)
