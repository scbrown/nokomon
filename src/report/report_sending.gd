class_name ReportSending
extends Node
## Where a bug report goes. Only a page that serves the game with
## `<meta name="nokomon-reports" content="/some/path">` takes reports, and only at an
## address of its own origin: then a report is sent there as application/json. Without
## that line nothing is sent and no request is made; the player keeps the report as a file.
##
## A report that could not be sent waits in the browser, at most KEPT of them, and goes at
## the next start.

const META := "nokomon-reports"
const FOLDER := "user://reports"
const WAITING := "user://reports/waiting"
const KEPT := 5
const SENT := "Thank you, it is written down."
const NOT_SENT := "It could not be sent now. It is kept and goes at the next start, or save it as a file."
const NOT_KEPT := "The report could not be kept."

## Sends a report and returns the HTTP status, 0 for no answer: (url, text) -> int, awaited.
## A test replaces it to see every request that would leave.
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


## Sends the report, or keeps it to send later. What to tell the player.
func send(text: String, id: String) -> String:
	if address.is_empty():
		return ""
	var status: int = await post.call(address, text)
	if status >= 200 and status < 300:
		return SENT
	keep_waiting(text, id)
	return NOT_SENT


## Sends whatever waits from before. Nothing happens without an address.
func send_waiting() -> void:
	if address.is_empty():
		return
	for file in _waiting_files():
		var path := waiting.path_join(file)
		var text := FileAccess.get_file_as_string(path)
		var status: int = await post.call(address, text)
		if status >= 200 and status < 300:
			DirAccess.remove_absolute(path)


func keep_waiting(text: String, id: String) -> void:
	DirAccess.make_dir_recursive_absolute(waiting)
	var file := FileAccess.open(waiting.path_join("%d-%s.json" % [Time.get_unix_time_from_system(), id.left(8)]), FileAccess.WRITE)
	if file == null:
		return
	file.store_string(text)
	file.close()
	var files := _waiting_files()
	while files.size() > KEPT:
		DirAccess.remove_absolute(waiting.path_join(files[0]))
		files.remove_at(0)


func waiting_count() -> int:
	return _waiting_files().size()


## Oldest first: the names begin with the time.
func _waiting_files() -> PackedStringArray:
	var files := DirAccess.get_files_at(waiting) if DirAccess.dir_exists_absolute(waiting) else PackedStringArray()
	var reports := Array(files).filter(func(name: String) -> bool: return name.ends_with(".json"))
	reports.sort()
	return PackedStringArray(reports)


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


func _post(url: String, text: String) -> int:
	var request := HTTPRequest.new()
	request.timeout = 20.0
	add_child(request)
	if request.request(url, ["Content-Type: application/json"], HTTPClient.METHOD_POST, text) != OK:
		request.queue_free()
		return 0
	var answer: Array = await request.request_completed
	request.queue_free()
	return answer[1] if answer[0] == HTTPRequest.RESULT_SUCCESS else 0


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
