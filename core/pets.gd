class_name Pets
extends RefCounted
## Evcil hayvan kuralları. Kediler satın alınamaz; kendi kendine bir tarlayı sahiplenebilir.


static func is_buyable(db, pet_id: String) -> bool:
	return bool(db.pets.get(pet_id, {}).get("buyable", false))


## Kedinin sahiplenebileceği boş tarlalar
static func free_territories(s: PlayerState, db) -> Array:
	var taken := s.cat_homes.values()
	var out: Array = []
	for id in db.places:
		if db.places[id].get("cat_territory", false) and not (id in taken):
			out.append(id)
	return out


## Gün başında çağrılır. Sahipsiz kediler şansa bağlı tarla sahiplenir.
## Dönen: [{"cat": id, "place": id}, ...]
static func daily_adoptions(s: PlayerState, db, rng: RandomNumberGenerator) -> Array:
	var result: Array = []
	var chance := float(db.economy.get("cat_adopt_chance_per_day", 0.5))
	for id in db.pets:
		var pet: Dictionary = db.pets[id]
		if pet["kind"] != "cat" or s.cat_homes.has(id):
			continue
		if rng.randf() >= chance:
			continue
		var free := free_territories(s, db)
		if free.is_empty():
			break
		var place: String = free[rng.randi() % free.size()]
		s.cat_homes[id] = place
		result.append({"cat": id, "place": place})
	return result
