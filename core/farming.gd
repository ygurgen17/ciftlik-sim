class_name Farming
extends RefCounted
## Oyuncunun kendi çiftliği: kira, genişletme, tarla döngüsü, büyüme, XP/seviye, ambar.
## Karo durumları: weeds → (temizle) grass → (sür) plowed → (ek) planted → (hasat) grass
##                 planted + çok bekletilirse → withered → (temizle) grass
## Karo: {"s": durum, "c": ürün, "g": büyüme dakikası, "w": sulandı mı}

const TOOLS := ["hoe", "seed", "water", "sickle"]


static func key(t: Vector2i) -> String:
	return "%d,%d" % [t.x, t.y]


static func land(db, id: String) -> Dictionary:
	return db.lands.get(id, {})


static func owns(s: PlayerState, id: String) -> bool:
	return s.farms.has(id)


static func rent_active(s: PlayerState, id: String) -> bool:
	return owns(s, id) and int(s.farms[id]["rent_until"]) >= s.day


## Açık (kullanılabilir) alan: (1,1)'den başlayan kare
static func is_unlocked(s: PlayerState, id: String, t: Vector2i) -> bool:
	var a := int(s.farms[id]["area"])
	return t.x >= 1 and t.y >= 1 and t.x < 1 + a and t.y < 1 + a


static func tile(s: PlayerState, id: String, t: Vector2i) -> Dictionary:
	var tiles: Dictionary = s.farms[id]["tiles"]
	return tiles.get(key(t), {"s": "weeds"})


# ---------- Seviye ----------

static func level_for(db, xp: int) -> int:
	var table: Array = db.economy.get("level_xp", [0, 25, 70])
	var lv := 1
	for i in table.size():
		if xp >= int(table[i]):
			lv = i + 1
	return lv


static func next_level_xp(db, level: int) -> int:
	var table: Array = db.economy.get("level_xp", [0, 25, 70])
	if level >= table.size():
		return int(table[-1])
	return int(table[level])


static func add_xp(s: PlayerState, db, amount: int, events: Array) -> void:
	var before := s.level
	s.xp += amount
	s.level = level_for(db, s.xp)
	if s.level > before:
		events.append({"type": "level_up", "level": s.level})


# ---------- Ambar ----------

static func barn_used(s: PlayerState, db) -> int:
	var n := 0
	for id in s.inventory:
		if db.items.get(id, {}).get("crop", false):
			n += int(s.inventory[id])
	return n


static func barn_capacity(db) -> int:
	return int(db.economy.get("barn_capacity", 60))


# ---------- Kira / genişletme ----------

static func rent(s: PlayerState, db, id: String, weekly: bool) -> Dictionary:
	var l := land(db, id)
	if l.is_empty():
		return Actions._err("Arazi bulunamadı.")
	var price := int(l["rent_weekly"] if weekly else l["rent_daily"])
	var days := 7 if weekly else 1
	if s.money < price:
		return Actions._err("Yeterli paran yok (%d TL gerekli)." % price)
	s.money -= price
	if not owns(s, id):
		s.farms[id] = {"rent_until": s.day + days - 1, "area": int(l.get("start_area", 4)), "tiles": {}}
		return Actions._ok("%s kiralandı! Harita'dan çiftliğine gidebilirsin." % l["name"])
	var until := maxi(int(s.farms[id]["rent_until"]), s.day - 1) + days
	s.farms[id]["rent_until"] = until
	return Actions._ok("Kira uzatıldı. Gün %d sonuna kadar senin." % until)


static func next_expansion(s: PlayerState, db, id: String) -> Dictionary:
	var a := int(s.farms[id]["area"])
	for e in land(db, id).get("expansions", []):
		if int(e["area"]) > a:
			return e
	return {}


static func expand(s: PlayerState, db, id: String) -> Dictionary:
	if not rent_active(s, id):
		return Actions._err("Önce kirayı öde.")
	var e := next_expansion(s, db, id)
	if e.is_empty():
		return Actions._err("Arazi en büyük boyutunda.")
	if s.level < int(e["level"]):
		return Actions._err("Genişletmek için seviye %d gerekli." % int(e["level"]))
	if s.money < int(e["cost"]):
		return Actions._err("Yeterli paran yok (%d TL gerekli)." % int(e["cost"]))
	s.money -= int(e["cost"])
	s.farms[id]["area"] = int(e["area"])
	return Actions._ok("Arazi genişledi: %dx%d" % [int(e["area"]), int(e["area"])])


# ---------- Tarla işlemleri ----------

static func crop_available(s: PlayerState, db, crop_id: String) -> String:
	var c: Dictionary = db.crops.get(crop_id, {})
	if c.is_empty():
		return "Tohum bulunamadı."
	if s.level < int(c["level"]):
		return "%s için seviye %d gerekli." % [c["name"], int(c["level"])]
	var season := Simulation.season_index(s.day, int(db.economy.get("days_per_season", 10)))
	var in_season := false
	for x in c.get("seasons", [0, 1, 2, 3]):
		if int(x) == season:
			in_season = true
	if not in_season:
		return "%s bu mevsimde ekilmez." % c["name"]
	return ""


## Bir karoya alet uygular. Dönen: {"ok", "msg", "events", "fx": "dirt"/"water"/"harvest"/"", "xp", "money"}
static func act(s: PlayerState, db, id: String, t: Vector2i, tool: String, crop_id: String = "") -> Dictionary:
	var eco: Dictionary = db.economy
	if s.location != id:
		return Actions._err("Çiftliğinde değilsin.")
	if not rent_active(s, id):
		return Actions._err("Kira süresi doldu. Emlakçı'dan kirayı yenile.")
	if s.is_working():
		return Actions._err("Şu an başka bir iştesin.")
	var sz: Array = land(db, id).get("size", [10, 10])
	if t.x < 0 or t.y < 0 or t.x >= int(sz[0]) or t.y >= int(sz[1]):
		return Actions._err("")
	if not is_unlocked(s, id, t):
		return Actions._err("Bu alan kilitli. Araziyi genişletmelisin.")
	var tl := tile(s, id, t).duplicate()
	var st := str(tl["s"])
	var cost := 0.0
	var xp := 0
	var money := 0
	var fx := ""
	var msg := ""
	var events: Array = []
	match tool:
		"hoe":
			if st == "weeds" or st == "withered":
				cost = float(eco.get("energy_clear", 2))
				tl = {"s": "grass"}
				xp = 1
				fx = "dirt"
			elif st == "grass":
				cost = float(eco.get("energy_plow", 1))
				tl = {"s": "plowed"}
				xp = 1
				fx = "dirt"
			else:
				return Actions._err("")
		"seed":
			if st != "plowed":
				return Actions._err("" if st == "planted" else "Önce toprağı sür.")
			var why := crop_available(s, db, crop_id)
			if why != "":
				return Actions._err(why)
			var c: Dictionary = db.crops[crop_id]
			if s.money < int(c["seed_price"]):
				return Actions._err("Tohum için paran yetmiyor.")
			cost = float(eco.get("energy_plant", 0.5))
			money = -int(c["seed_price"])
			tl = {"s": "planted", "c": crop_id, "g": 0.0, "w": false}
			fx = "dirt"
		"water":
			if st != "planted" or bool(tl.get("w", false)) or is_ripe(db, tl):
				return Actions._err("")
			cost = float(eco.get("energy_water", 0.5))
			tl["w"] = true
			fx = "water"
		"sickle":
			if st != "planted" or not is_ripe(db, tl):
				return Actions._err("")
			var c2: Dictionary = db.crops[tl["c"]]
			var yld := int(c2.get("yield", 1))
			if barn_used(s, db) + yld > barn_capacity(db):
				return Actions._err("Ambar dolu! Marketten ürün sat.")
			cost = float(eco.get("energy_harvest", 0.5))
			s.add_item(str(tl["c"]), yld)
			xp = int(c2["xp"])
			msg = "+%d %s" % [yld, c2["name"]]
			tl = {"s": "grass"}
			fx = "harvest"
		_:
			return Actions._err("")
	if s.energy < cost:
		return Actions._err("Enerjin bitti. Bir şey ye veya dinlen.")
	s.energy -= cost
	s.money += money
	s.farms[id]["tiles"][key(t)] = tl
	add_xp(s, db, xp, events)
	return {"ok": true, "msg": msg, "events": events, "fx": fx, "xp": xp, "money": money}


# ---------- Büyüme ----------

static func is_ripe(db, tl: Dictionary) -> bool:
	if str(tl.get("s", "")) != "planted":
		return false
	return float(tl.get("g", 0)) >= float(db.crops[tl["c"]]["grow_minutes"])


## 0 tohum, 1 filiz, 2 büyüyor, 3 olgun
static func stage(db, tl: Dictionary) -> int:
	if str(tl.get("s", "")) != "planted":
		return -1
	var r := float(tl.get("g", 0)) / float(db.crops[tl["c"]]["grow_minutes"])
	if r >= 1.0:
		return 3
	if r >= 0.55:
		return 2
	if r >= 0.15:
		return 1
	return 0


## Her oyun dakikası çağrılır
static func tick_minute(s: PlayerState, db, events: Array) -> void:
	var eco: Dictionary = db.economy
	var slow := float(eco.get("unwatered_growth", 0.5))
	var rot := float(eco.get("rot_minutes", 720))
	for id in s.farms:
		var tiles: Dictionary = s.farms[id]["tiles"]
		for k in tiles:
			var tl: Dictionary = tiles[k]
			if str(tl["s"]) != "planted":
				continue
			var grow := float(db.crops[tl["c"]]["grow_minutes"])
			tl["g"] = float(tl["g"]) + (1.0 if bool(tl.get("w", false)) else slow)
			if float(tl["g"]) >= grow + rot:
				tiles[k] = {"s": "withered"}
				events.append({"type": "withered", "farm": id})


static func on_new_day(s: PlayerState, db, events: Array) -> void:
	for id in s.farms:
		if int(s.farms[id]["rent_until"]) == s.day - 1:
			events.append({"type": "rent_expired", "farm": id})
		elif int(s.farms[id]["rent_until"]) == s.day:
			events.append({"type": "rent_last_day", "farm": id})
