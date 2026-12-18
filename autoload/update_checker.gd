extends Node
## GitHub Releases üzerinden yeni sürüm kontrolü.

signal update_available(version: String, url: String, notes: String)
signal check_finished(found: bool, message: String)

const API_URL := "https://api.github.com/repos/ygurgen17/ciftlik-sim/releases/latest"

var _http: HTTPRequest
var _busy := false


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	add_child(_http)
	_http.request_completed.connect(_on_completed)


func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


func check() -> void:
	if _busy:
		return
	_busy = true
	var headers := PackedStringArray(["User-Agent: ciftlik-sim", "Accept: application/vnd.github+json"])
	var err := _http.request(API_URL, headers)
	if err != OK:
		_busy = false
		check_finished.emit(false, "Bağlantı kurulamadı.")


func _on_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_busy = false
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		check_finished.emit(false, "Sürüm bilgisi alınamadı.")
		return
	var d: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not d is Dictionary:
		check_finished.emit(false, "Sürüm bilgisi okunamadı.")
		return
	var tag := str(d.get("tag_name", ""))
	if not VersionUtil.is_newer(tag, current_version()):
		check_finished.emit(false, "Oyun güncel (v%s)." % current_version())
		return
	var url := str(d.get("html_url", ""))
	for a in d.get("assets", []):
		if str(a.get("name", "")).ends_with(".apk"):
			url = str(a.get("browser_download_url", url))
			break
	update_available.emit(tag.trim_prefix("v"), url, str(d.get("body", "")))
	check_finished.emit(true, "Yeni sürüm bulundu.")
