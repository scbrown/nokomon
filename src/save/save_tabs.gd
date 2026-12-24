class_name SaveTabs
extends RefCounted
## Keeps two browser tabs from undoing each other's saves.
##
## On the web every tab has its own copy of the files, read when the page opens,
## and storing one replaces what another tab has stored. So every save leaves a
## mark that all tabs can read, and a tab saves only while the last mark is the
## one it knows. A reload brings the files and the mark up to date.
##
## Elsewhere, and in a browser that forbids it, there is no mark and no limit.

const KEY := "nokomon_last_save"

var _known := _read()


func may_save() -> bool:
	return _read() == _known


## This tab has saved.
func note_save() -> void:
	_store("%d-%d" % [Time.get_unix_time_from_system() * 1000, randi()])
	_known = _read()


## The mark, or empty.
func _read() -> String:
	if not OS.has_feature("web"):
		return ""
	var mark = JavaScriptBridge.eval("(() => { try { return localStorage.getItem('%s') } catch { return null } })()" % KEY, true)
	return mark if mark is String else ""


func _store(mark: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try { localStorage.setItem('%s', '%s') } catch {}" % [KEY, mark], true)
