extends Node
## Yerel kayıt (user://save.json). İleride bulut kayıt bu arayüzün arkasına eklenir.

const PATH := "user://save.json"


func _ready() -> void:
	load_game()


func save_game() -> void:
	if GameState.player == null:
		return
	GameState.player.saved_at = Time.get_unix_time_from_system()
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_error("Kayıt yazılamadı")
		return
	f.store_string(JSON.stringify(GameState.player.to_dict()))


func load_game() -> bool:
	if not FileAccess.file_exists(PATH):
		return false
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return false
	var d: Variant = JSON.parse_string(f.get_as_text())
	if d is Dictionary:
		GameState.load_state(d)
		GameState.apply_offline.call_deferred()
		return true
	return false


var _away := false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST \
			or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		save_game()
		_away = true
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		if _away:
			_away = false
			GameState.apply_offline()
			save_game()
