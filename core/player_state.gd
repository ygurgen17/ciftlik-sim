class_name PlayerState
extends RefCounted
## Oyuncunun ve tek oyunculu dünyanın tüm durumu.
## Saf veri: sahne/Node bağımlılığı yok. İleride sunucu aynı yapıyı kullanır.

const SAVE_VERSION := 1

var money: int = 0
var hunger: float = 80.0 ## Tokluk (100 = tamamen tok)
var energy: float = 100.0
var day: int = 1
var minute: int = 420 ## Günün dakikası (0..1439)
var inventory: Dictionary = {} ## item_id -> adet
var active_job: String = ""
var work: Dictionary = {} ## Boş değilse oyuncu çalışıyor
var jobs_done_today: Array = []
var soup_used_day: int = 0
var pos: Vector2 = Vector2(700, 1000)
var total_earned: int = 0
var xp: int = 0
var level: int = 1
var farms: Dictionary = {} ## arazi_id -> {"rent_until", "area", "tiles"}
var saved_at: float = 0.0 ## gerçek zaman (unix), çevrimdışı ilerleme için
var location: String = "town" ## "town" veya çiftlik id
var cat_homes: Dictionary = {} ## kedi_id -> sahiplendiği yer id


static func new_game(eco: Dictionary) -> PlayerState:
	var s := PlayerState.new()
	s.money = int(eco.get("start_money", 0))
	s.hunger = float(eco.get("start_hunger", 80))
	s.energy = float(eco.get("start_energy", 100))
	s.minute = int(eco.get("start_hour", 7)) * 60
	var sp: Array = eco.get("start_position", [700, 1000])
	s.pos = Vector2(float(sp[0]), float(sp[1]))
	return s


func is_working() -> bool:
	return not work.is_empty()


func hour() -> int:
	return floori(minute / 60.0)


func clock_text() -> String:
	return "%02d:%02d" % [hour(), minute % 60]


func item_count(id: String) -> int:
	return int(inventory.get(id, 0))


func add_item(id: String, n: int = 1) -> void:
	inventory[id] = item_count(id) + n


func remove_item(id: String, n: int = 1) -> bool:
	var c := item_count(id)
	if c < n:
		return false
	if c == n:
		inventory.erase(id)
	else:
		inventory[id] = c - n
	return true


func to_dict() -> Dictionary:
	return {
		"save_version": SAVE_VERSION,
		"money": money,
		"hunger": hunger,
		"energy": energy,
		"day": day,
		"minute": minute,
		"inventory": inventory.duplicate(),
		"active_job": active_job,
		"work": work.duplicate(),
		"jobs_done_today": jobs_done_today.duplicate(),
		"soup_used_day": soup_used_day,
		"pos": [pos.x, pos.y],
		"total_earned": total_earned,
		"cat_homes": cat_homes.duplicate(),
		"location": location,
		"xp": xp,
		"level": level,
		"farms": farms.duplicate(true),
		"saved_at": saved_at,
	}


static func from_dict(d: Dictionary) -> PlayerState:
	var s := PlayerState.new()
	s.money = int(d.get("money", 0))
	s.hunger = float(d.get("hunger", 80))
	s.energy = float(d.get("energy", 100))
	s.day = int(d.get("day", 1))
	s.minute = int(d.get("minute", 420))
	var inv: Dictionary = d.get("inventory", {})
	for k in inv:
		s.inventory[str(k)] = int(inv[k])
	s.active_job = str(d.get("active_job", ""))
	var w: Dictionary = d.get("work", {})
	if not w.is_empty():
		s.work = {
			"job_id": str(w.get("job_id", "")),
			"remaining": int(w.get("remaining", 0)),
			"total": int(w.get("total", 1)),
			"energy_per_min": float(w.get("energy_per_min", 0)),
			"pay": int(w.get("pay", 0)),
		}
	for j in d.get("jobs_done_today", []):
		s.jobs_done_today.append(str(j))
	s.soup_used_day = int(d.get("soup_used_day", 0))
	var p: Array = d.get("pos", [700, 1000])
	s.pos = Vector2(float(p[0]), float(p[1]))
	s.total_earned = int(d.get("total_earned", 0))
	s.location = str(d.get("location", "town"))
	s.xp = int(d.get("xp", 0))
	s.level = int(d.get("level", 1))
	s.saved_at = float(d.get("saved_at", 0.0))
	var fs: Dictionary = d.get("farms", {})
	for fid in fs:
		var f: Dictionary = fs[fid]
		var tiles: Dictionary = {}
		var src: Dictionary = f.get("tiles", {})
		for k in src:
			var t: Dictionary = src[k]
			var nt := {"s": str(t.get("s", "weeds"))}
			if t.has("c"):
				nt["c"] = str(t["c"])
				nt["g"] = float(t.get("g", 0))
				nt["w"] = bool(t.get("w", false))
			tiles[str(k)] = nt
		s.farms[str(fid)] = {"rent_until": int(f.get("rent_until", 0)), "area": int(f.get("area", 4)), "tiles": tiles}
	var ch: Dictionary = d.get("cat_homes", {})
	for k in ch:
		s.cat_homes[str(k)] = str(ch[k])
	return s
