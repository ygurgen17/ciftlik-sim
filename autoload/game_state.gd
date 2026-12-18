extends Node
## Oyun durumunun sahibi. Eylemleri çalıştırır, olayları yayınlar.

var player: PlayerState


func _ready() -> void:
	player = PlayerState.new_game(Database.economy)


func new_game() -> void:
	player = PlayerState.new_game(Database.economy)
	EventBus.state_reset.emit()
	EventBus.state_changed.emit()
	SaveManager.save_game()


func load_state(d: Dictionary) -> void:
	player = PlayerState.from_dict(d)
	EventBus.state_reset.emit()
	EventBus.state_changed.emit()


## Bir eylem sonucunu işler: bildirim + olaylar + kayıt
func apply(result: Dictionary) -> Dictionary:
	_handle_events(result.get("events", []))
	if str(result.get("msg", "")) != "":
		EventBus.notify.emit(result["msg"], result["ok"])
	EventBus.state_changed.emit()
	if result["ok"]:
		SaveManager.save_game()
	return result


func advance(minutes: int) -> void:
	var events := Simulation.advance(player, Database, minutes, false)
	_handle_events(events)
	EventBus.state_changed.emit()


func _handle_events(events: Array) -> void:
	var save := false
	for e in events:
		match e["type"]:
			"work_done":
				var job: Dictionary = Database.jobs.get(e["job_id"], {})
				EventBus.notify.emit("%s tamamlandı: +%d TL" % [job.get("name", "İş"), e["pay"]], true)
				EventBus.job_finished.emit(e["job_id"], e["pay"])
				save = true
			"day":
				EventBus.notify.emit("Yeni gün: Gün %d" % e["day"], true)
				EventBus.day_passed.emit(e["day"])
				save = true
			"hour":
				save = true
	if save:
		SaveManager.save_game()
