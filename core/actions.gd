class_name Actions
extends RefCounted
## Oyuncu eylemleri (komut katmanı).
## Her eylem doğrulanır, durumu değiştirir ve {"ok", "msg", "events"?} döner.
## Multiplayer'da aynı fonksiyonlar sunucuda çalışacak.


static func _ok(msg: String, events: Array = []) -> Dictionary:
	return {"ok": true, "msg": msg, "events": events}


static func _err(msg: String) -> Dictionary:
	return {"ok": false, "msg": msg, "events": []}


static func buy(s: PlayerState, db, item_id: String, qty: int = 1) -> Dictionary:
	var item: Dictionary = db.items.get(item_id, {})
	if item.is_empty():
		return _err("Ürün bulunamadı.")
	if s.is_working():
		return _err("Çalışırken alışveriş yapamazsın.")
	var cost := int(item["price"]) * qty
	if s.money < cost:
		return _err("Yeterli paran yok (%d TL gerekli)." % cost)
	s.money -= cost
	s.add_item(item_id, qty)
	return _ok("%s alındı (-%d TL)." % [item["name"], cost])


static func eat(s: PlayerState, db, item_id: String) -> Dictionary:
	var item: Dictionary = db.items.get(item_id, {})
	if item.is_empty() or item.get("category", "") != "food":
		return _err("Bu yenmez.")
	if s.hunger >= 99.0:
		return _err("Zaten toksun.")
	if not s.remove_item(item_id, 1):
		return _err("Çantanda %s yok." % item["name"])
	s.hunger = minf(100.0, s.hunger + float(item.get("hunger", 0)))
	s.energy = minf(100.0, s.energy + float(item.get("energy", 0)))
	return _ok("%s yedin." % item["name"])


static func accept_job(s: PlayerState, db, job_id: String) -> Dictionary:
	var job: Dictionary = db.jobs.get(job_id, {})
	if job.is_empty():
		return _err("İş bulunamadı.")
	if s.is_working() or s.active_job != "":
		return _err("Önce mevcut işini bitir.")
	if job_id in s.jobs_done_today:
		return _err("Bu iş bugün yapıldı. Yarın tekrar gel.")
	s.active_job = job_id
	return _ok("İş kabul edildi. Harita'dan %s yerine git." % db.location_name(job["farm"]))


static func cancel_job(s: PlayerState) -> Dictionary:
	if s.is_working():
		return _err("Çalışırken vazgeçemezsin.")
	if s.active_job == "":
		return _err("Aktif işin yok.")
	s.active_job = ""
	return _ok("İşten vazgeçtin.")


static func work_energy_cost(s: PlayerState, db, job: Dictionary) -> float:
	var eco: Dictionary = db.economy
	var cost := float(job["energy"])
	if s.hunger < float(eco.get("hungry_threshold", 20)):
		cost *= float(eco.get("hungry_work_energy_multiplier", 1.5))
	return cost


static func start_work(s: PlayerState, db, job_id: String) -> Dictionary:
	var job: Dictionary = db.jobs.get(job_id, {})
	if job.is_empty():
		return _err("İş bulunamadı.")
	if s.is_working():
		return _err("Zaten çalışıyorsun.")
	if s.active_job != job_id:
		return _err("Bu işi önce İş Panosu'ndan kabul et.")
	if s.location != str(job["farm"]):
		return _err("Bu iş %s yerinde yapılır." % db.location_name(job["farm"]))
	var h := s.hour()
	if h < int(job["start_hour"]) or h >= int(job["end_hour"]):
		return _err("Çalışma saatleri: %02d:00 - %02d:00" % [int(job["start_hour"]), int(job["end_hour"])])
	var cost := work_energy_cost(s, db, job)
	if s.energy < cost:
		return _err("Enerjin yetersiz (%d gerekli). Dinlen veya bir şey ye." % ceili(cost))
	var minutes := int(job["minutes"])
	s.work = {
		"job_id": job_id,
		"remaining": minutes,
		"total": minutes,
		"energy_per_min": cost / minutes,
		"pay": int(job["pay"]),
	}
	return _ok("%s başladı." % job["name"])


static func sleep(s: PlayerState, db, paid: bool) -> Dictionary:
	var eco: Dictionary = db.economy
	if s.is_working():
		return _err("Çalışırken uyuyamazsın.")
	if paid:
		var price := int(eco.get("lodging_price", 40))
		if s.money < price:
			return _err("Pansiyon %d TL. Paran yetmiyor; park bankında uyuyabilirsin." % price)
		s.money -= price
	var events := Simulation.advance(s, db, int(eco.get("sleep_minutes", 480)), true)
	var target := float(eco.get("lodging_energy" if paid else "bench_energy", 60))
	s.energy = maxf(s.energy, target)
	var msg := "Pansiyonda iyi uyudun." if paid else "Bankta uyudun, pek dinlenemedin."
	return _ok(msg, events)


## Yolculuk süresi (dakika): köy merkezi üzerinden
static func travel_minutes(db, from: String, to: String) -> int:
	var m := 0
	for loc in [from, to]:
		if loc != "town":
			m += int(db.map_def(loc).get("travel_minutes", 20))
	return m


static func travel(s: PlayerState, db, dest: String) -> Dictionary:
	if s.is_working():
		return _err("Çalışırken yolculuk yapamazsın.")
	if dest == s.location:
		return _err("Zaten buradasın.")
	if dest != "town" and not db.farms.has(dest) and not db.lands.has(dest):
		return _err("Böyle bir yer yok.")
	if db.lands.has(dest) and not Farming.rent_active(s, dest):
		return _err("Bu araziyi kullanmak için Emlakçı'dan kiralamalısın.")
	var minutes := travel_minutes(db, s.location, dest)
	var events := Simulation.advance(s, db, minutes, false)
	s.location = dest
	s.pos = Vector2(-1, -1) ## Harita giriş noktasını kullanır
	return _ok("%s yerine vardın (%d dk yol)." % [db.location_name(dest), minutes], events)


static func sell(s: PlayerState, db, item_id: String, qty: int = 1) -> Dictionary:
	var item: Dictionary = db.items.get(item_id, {})
	if item.is_empty() or not item.has("sell"):
		return _err("Bu ürün satılmıyor.")
	qty = mini(qty, s.item_count(item_id))
	if qty <= 0:
		return _err("Satacak ürünün yok.")
	s.remove_item(item_id, qty)
	var gain := int(item["sell"]) * qty
	s.money += gain
	s.total_earned += gain
	return _ok("%d %s satıldı (+%d TL)." % [qty, item["name"], gain])


static func soup_kitchen(s: PlayerState, db) -> Dictionary:
	if s.is_working():
		return _err("Çalışırken gidemezsin.")
	if s.soup_used_day == s.day:
		return _err("Aşevinden bugün yararlandın. Yarın gel.")
	s.soup_used_day = s.day
	s.hunger = minf(100.0, s.hunger + float(db.economy.get("soup_kitchen_hunger", 35)))
	return _ok("Sıcak bir çorba içtin.")
