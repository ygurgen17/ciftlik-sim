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

	# Kendi çiftliği
	var f := PlayerState.new_game(db.economy)
	f.money = 200
	check(not Actions.travel(f, db, "kucuk_bahce")["ok"], "kiralamadan gidilmez")
	check(Farming.rent(f, db, "kucuk_bahce", false)["ok"] and f.money == 140, "günlük kira")
	check(Actions.travel(f, db, "kucuk_bahce")["ok"], "kiralık araziye gidilir")
	var t := Vector2i(1, 1)
	check(not Farming.is_unlocked(f, "kucuk_bahce", Vector2i(6, 6)), "kilitli alan")
	check(not Farming.act(f, db, "kucuk_bahce", t, "seed", "marul")["ok"], "otlu yere ekilmez")
	check(Farming.act(f, db, "kucuk_bahce", t, "hoe")["ok"] and Farming.tile(f, "kucuk_bahce", t)["s"] == "grass", "temizle")
	check(Farming.act(f, db, "kucuk_bahce", t, "hoe")["ok"] and Farming.tile(f, "kucuk_bahce", t)["s"] == "plowed", "sür")
	check(not Farming.act(f, db, "kucuk_bahce", t, "seed", "domates")["ok"], "seviye kilidi")
	var m1 := f.money
	check(Farming.act(f, db, "kucuk_bahce", t, "seed", "marul")["ok"] and f.money == m1 - 5, "ek, tohum parası")
	check(not Farming.act(f, db, "kucuk_bahce", t, "sickle")["ok"], "olmadan hasat yok")
	check(Farming.act(f, db, "kucuk_bahce", t, "water")["ok"], "sula")
	Simulation.advance(f, db, 240, false, true)
	check(Farming.stage(db, Farming.tile(f, "kucuk_bahce", t)) == 3, "sulanan marul 240 dk'da olgun")
	var r2 := Farming.act(f, db, "kucuk_bahce", t, "sickle")
	check(r2["ok"] and f.item_count("marul") == 2, "hasat ambara gider")
	check(f.xp >= 4, "XP kazanılır")
	# sulanmayan yavaş büyür ve çürür
	var t2 := Vector2i(2, 1)
	Farming.act(f, db, "kucuk_bahce", t2, "hoe"); Farming.act(f, db, "kucuk_bahce", t2, "hoe")
	Farming.act(f, db, "kucuk_bahce", t2, "seed", "marul")
	Simulation.advance(f, db, 240, false, true)
	check(Farming.stage(db, Farming.tile(f, "kucuk_bahce", t2)) == 1, "sulanmayan yavaş büyür")
	Simulation.advance(f, db, 2000, false, true)
	check(Farming.tile(f, "kucuk_bahce", t2)["s"] == "withered", "hasat edilmeyen çürür")
	# satış
	var mb := f.money
	check(Actions.sell(f, db, "marul", 2)["ok"] and f.money == mb + 12, "ürün satışı")
	# seviye
	check(Farming.level_for(db, 0) == 1 and Farming.level_for(db, 25) == 2, "seviye tablosu")
	# kira bitişi
	f.location = "town"
	Simulation.advance(f, db, 1440 * 2, false, true)
	check(not Farming.rent_active(f, "kucuk_bahce"), "kira süresi biter")
	check(not Actions.travel(f, db, "kucuk_bahce")["ok"], "süresi biten araziye gidilmez")
	f.money = 1000
	check(Farming.rent(f, db, "kucuk_bahce", true)["ok"] and Farming.rent_active(f, "kucuk_bahce"), "kira yenilenir")
	check(not Farming.expand(f, db, "kucuk_bahce")["ok"], "genişletme seviye ister")
	f.xp = 30; f.level = 2
	check(Farming.expand(f, db, "kucuk_bahce")["ok"] and f.farms["kucuk_bahce"]["area"] == 6, "genişletme")
	var f2 := PlayerState.from_dict(JSON.parse_string(JSON.stringify(f.to_dict())))
	check(f2.farms["kucuk_bahce"]["area"] == 6 and Farming.tile(f2, "kucuk_bahce", t2)["s"] == "withered", "çiftlik kaydedilir")
	# çevrimdışı: ihtiyaçlar düşmez
	var h0 := f.hunger
	Simulation.advance(f, db, 600, false, true)
	check(f.hunger == h0, "çevrimdışıyken açlık düşmez")

	db.free()
	print("Testler: %d geçti, %d başarısız" % [passed, failures])
	quit(1 if failures > 0 else 0)
