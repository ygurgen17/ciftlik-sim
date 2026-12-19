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
		EventBus.notify.emit("%s, %s yerini sahiplendi!" % [cat["name"], Database.location_name(a["place"])], true)
		EventBus.cat_adopted.emit(a["cat"], a["place"])


func _handle_events(events: Array) -> void:
	var save := false
	var withered := 0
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
			"level_up":
				EventBus.notify.emit("Tebrikler! Seviye %d oldun. Yeni tohumlar açıldı." % e["level"], true)
				EventBus.level_up.emit(e["level"])
				save = true
			"withered":
				withered += 1
			"rent_expired":
				EventBus.notify.emit("%s kirası doldu. Emlakçı'dan yenile." % Database.location_name(e["farm"]), false)
			"rent_last_day":
				EventBus.notify.emit("%s kirasının son günü!" % Database.location_name(e["farm"]), false)
	if withered > 0:
		EventBus.notify.emit("%d karoda ürün çürüdü. Zamanında hasat et!" % withered, false)
	if save:
		SaveManager.save_game()


## Oyun kapalıyken geçen süre: ürünler büyür, oyuncunun ihtiyaçları değişmez
func apply_offline() -> void:
	if player == null or player.saved_at <= 0.0:
		return
	var elapsed := Time.get_unix_time_from_system() - player.saved_at
	var spm := float(Database.economy.get("real_seconds_per_game_minute", 0.5))
	var minutes := mini(int(elapsed / spm), int(Database.economy.get("offline_max_minutes", 1440)))
	if minutes < 10:
		return
	var events := Simulation.advance(player, Database, minutes, false, true)
	_handle_events(events)
	EventBus.notify.emit("Sen yokken %d sa %d dk geçti, ürünlerin büyüdü." % [floori(minutes / 60.0), minutes % 60], true)
	EventBus.state_changed.emit()
