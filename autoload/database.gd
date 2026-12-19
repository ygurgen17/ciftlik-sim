extends Node
## Oyun verileri (data/*.json). Denge ayarları koddan değil buradan yapılır.

var economy: Dictionary = {}
var items: Dictionary = {}
var jobs: Dictionary = {}
var places: Dictionary = {}
var pets: Dictionary = {}
var farms: Dictionary = {}
var lands: Dictionary = {}
var crops: Dictionary = {}


func _ready() -> void:
	load_all()


func load_all() -> void:
	economy = _read("res://data/economy.json")
	items = _index(_read("res://data/items.json"))
	jobs = _index(_read("res://data/jobs.json"))
	places = _index(_read("res://data/places.json"))
	pets = _index(_read("res://data/pets.json"))
	farms = _index(_read("res://data/farms.json"))
	lands = _index(_read("res://data/lands.json"))
	crops = _index(_read("res://data/crops.json"))


func _read(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("Veri dosyası açılamadı: " + path)
		return {}
	var data: Variant = JSON.parse_string(f.get_as_text())
	if data == null:
		push_error("JSON hatası: " + path)
		return {}
	return data


func _index(arr: Variant) -> Dictionary:
	var out: Dictionary = {}
	if arr is Array:
		for e in arr:
			out[str(e["id"])] = e
	return out


func location_name(loc: String) -> String:
	if loc == "town":
		return "Köy Merkezi"
	if lands.has(loc):
		return "%s (senin)" % lands[loc]["name"]
	return str(farms.get(loc, {}).get("name", loc))


## Çiftlik haritası tanımı (NPC çiftliği veya arazi)
func map_def(loc: String) -> Dictionary:
	if lands.has(loc):
		return lands[loc]
	return farms.get(loc, {})


func season_name(day: int) -> String:
	var seasons: Array = economy.get("seasons", ["İlkbahar", "Yaz", "Sonbahar", "Kış"])
	return str(seasons[Simulation.season_index(day, int(economy.get("days_per_season", 10)))])
