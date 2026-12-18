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


var _rng := RandomNumberGenerator.new()


func _cat_adoptions() -> void:
	_rng.randomize()
	for a in Pets.daily_adoptions(player, Database, _rng):
		var cat: Dictionary = Database.pets[a["cat"]]
		var place: Dictionary = Database.places[a["place"]]
		EventBus.notify.emit("%s, %s yerini sahiplendi!" % [cat["name"], place["name"]], true)
		EventBus.cat_adopted.emit(a["cat"], a["place"])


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
				_cat_adoptions()
				EventBus.day_passed.emit(e["day"])
				save = true
			"hour":
				save = true
	if save:
		SaveManager.save_game()
