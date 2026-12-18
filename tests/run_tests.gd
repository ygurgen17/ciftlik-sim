extends SceneTree
## Çekirdek mantık testleri.
## Çalıştır: godot --headless -s res://tests/run_tests.gd

var failures := 0
var passed := 0


func check(cond: bool, name: String) -> void:
	if cond:
		passed += 1
	else:
		failures += 1
		printerr("BAŞARISIZ: " + name)


func _initialize() -> void:
	var db = load("res://autoload/database.gd").new()
	db.load_all()
	check(db.items.size() > 0 and db.jobs.size() > 0 and db.places.size() > 0, "veriler yüklendi")
	for id in db.jobs:
		check(db.farms.has(db.jobs[id]["farm"]), "iş çiftliği mevcut: " + id)

	# Yeni oyun
	var s := PlayerState.new_game(db.economy)
	check(s.money == 0, "0 TL ile başlar")
	check(s.hour() == 7, "07:00'de başlar")

	# Parasızken alışveriş
	check(not Actions.buy(s, db, "ekmek")["ok"], "parasız alışveriş yapılamaz")

	# Aşevi günde bir
	s.hunger = 30
	check(Actions.soup_kitchen(s, db)["ok"], "aşevi çalışır")
	check(not Actions.soup_kitchen(s, db)["ok"], "aşevi günde bir kez")

	# İş akışı
	check(not Actions.start_work(s, db, "sulama")["ok"], "kabul etmeden çalışılamaz")
	check(Actions.accept_job(s, db, "sulama")["ok"], "iş kabul")
	check(not Actions.accept_job(s, db, "ot_bicme")["ok"], "aynı anda tek iş")
	check(not Actions.start_work(s, db, "sulama")["ok"], "köyden çalışılamaz")
	var m0 := s.minute
	check(Actions.travel(s, db, "zeynep")["ok"] and s.location == "zeynep", "çiftliğe yolculuk")
	check(s.minute == m0 + int(db.farms["zeynep"]["travel_minutes"]), "yolculuk zaman alır")
	check(not Actions.travel(s, db, "zeynep")["ok"], "aynı yere gidilmez")
	check(Actions.start_work(s, db, "sulama")["ok"], "çalışma başlar")
	check(not Actions.travel(s, db, "town")["ok"], "çalışırken yolculuk yok")
	var e0 := s.energy
	var ev := Simulation.advance(s, db, int(db.jobs["sulama"]["minutes"]))
	check(s.money == int(db.jobs["sulama"]["pay"]), "ücret ödendi")
	check(not s.is_working() and s.active_job == "", "iş bitti")
	check(s.energy < e0 - 7.0, "enerji harcandı")
	check(ev.any(func(e): return e["type"] == "work_done"), "work_done olayı")
	check(not Actions.accept_job(s, db, "sulama")["ok"], "aynı iş günde bir kez")

	# Alışveriş ve yemek
	check(Actions.buy(s, db, "ekmek")["ok"], "ekmek alındı")
	check(s.money == 50 and s.item_count("ekmek") == 1, "para düştü, envantere girdi")
	s.hunger = 50
	check(Actions.eat(s, db, "ekmek")["ok"] and s.hunger == 68.0, "yemek tokluk verir")
	check(not Actions.eat(s, db, "ekmek")["ok"], "olmayan yenmez")

	# Çalışma saati dışında
	s.minute = 22 * 60
	check(Actions.accept_job(s, db, "ot_bicme")["ok"], "gece iş kabul edilebilir")
	s.location = "ali"
	check(not Actions.start_work(s, db, "ot_bicme")["ok"], "gece çalışılamaz")
	s.location = "town"
	Actions.cancel_job(s)

	# Uyku ve gün geçişi
	var d0 := s.day
	s.energy = 10
	var keep := s.money
	s.money = 0
	check(not Actions.sleep(s, db, true)["ok"], "parasız pansiyon olmaz")
	s.money = keep
	var r := Actions.sleep(s, db, false)
	check(r["ok"] and s.energy >= 60.0, "bankta uyku enerji verir")
	check(s.day == d0 + 1 and s.minute == 6 * 60, "uyku 8 saat sürer, gün geçer")
	check(s.jobs_done_today.is_empty(), "yeni günde işler sıfırlanır")
	check(Actions.soup_kitchen(s, db)["ok"], "yeni günde aşevi açık")

	# Açlık
	s.hunger = 0
	s.energy = 50
	Simulation.advance(s, db, 60)
	check(s.energy < 49.0 - 3.0, "aç kalınca enerji hızlı düşer")

	# Kayıt
	s.add_item("marul", 3)
	s.pos = Vector2(123, 456)
	var s2 := PlayerState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	check(s2.money == s.money and s2.day == s.day and s2.item_count("marul") == 3 and s2.pos == s.pos, "kayıt geri yüklenir")

	# Mevsim
	check(Simulation.season_index(1, 10) == 0 and Simulation.season_index(11, 10) == 1 and Simulation.season_index(41, 10) == 0, "mevsim döngüsü")

	# Sürüm
	check(VersionUtil.is_newer("v0.1.10", "0.1.9"), "sürüm karşılaştırma 1")
	check(not VersionUtil.is_newer("v0.1.3", "0.1.3"), "sürüm karşılaştırma 2")
	check(not VersionUtil.is_newer("v0.1.2", "0.1.3"), "sürüm karşılaştırma 3")

	# Kediler
	check(not Pets.is_buyable(db, "tekir") and Pets.is_buyable(db, "kangal"), "kedi satılmaz, köpek satılır")
	var ps := PlayerState.new_game(db.economy)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i in 30:
		Pets.daily_adoptions(ps, db, rng)
	var homes := ps.cat_homes.values()
	check(ps.cat_homes.size() == 3, "kediler zamanla tarla sahiplenir")
	var uniq := {}
	for h in homes:
		uniq[h] = true
		check(db.farms[h].get("cat_territory", false), "sadece çiftlik sahiplenilir")
	check(uniq.size() == homes.size(), "bir tarlada tek kedi")
	var ps2 := PlayerState.from_dict(JSON.parse_string(JSON.stringify(ps.to_dict())))
	check(ps2.cat_homes == ps.cat_homes, "kedi yuvaları kaydedilir")

	db.free()
	print("Testler: %d geçti, %d başarısız" % [passed, failures])
	quit(1 if failures > 0 else 0)
