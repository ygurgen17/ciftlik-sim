class_name Simulation
extends RefCounted
## Zamanın ilerlemesi ve ihtiyaçlar. Dakika bazlı, saf mantık.
## Dönen olaylar: {"type": "hour"|"day"|"work_done", ...}


static func advance(s: PlayerState, db, minutes: int, sleeping: bool = false, offline: bool = false) -> Array:
	var events: Array = []
	for i in minutes:
		_tick(s, db, sleeping, events, offline)
	return events


static func _tick(s: PlayerState, db, sleeping: bool, events: Array, offline: bool = false) -> void:
	var eco: Dictionary = db.economy
	Farming.tick_minute(s, db, events)
	if offline:
		_advance_clock(s, db, events)
		return
	var hunger_rate := float(eco.get("hunger_per_hour", 3.5)) / 60.0
	if sleeping:
		hunger_rate *= 0.5
	s.hunger = maxf(0.0, s.hunger - hunger_rate)

	if not sleeping:
		s.energy -= float(eco.get("energy_per_hour_awake", 1.0)) / 60.0
	if s.hunger <= 0.0:
		s.energy -= float(eco.get("starving_energy_penalty_per_hour", 4.0)) / 60.0

	if s.is_working():
		s.energy -= float(s.work["energy_per_min"])
		s.work["remaining"] = int(s.work["remaining"]) - 1
		if int(s.work["remaining"]) <= 0:
			var job_id: String = s.work["job_id"]
			var pay: int = int(s.work["pay"])
			s.money += pay
			s.total_earned += pay
			s.jobs_done_today.append(job_id)
			s.active_job = ""
			s.work = {}
			events.append({"type": "work_done", "job_id": job_id, "pay": pay})

	s.energy = clampf(s.energy, 0.0, 100.0)
	_advance_clock(s, db, events)


static func _advance_clock(s: PlayerState, db, events: Array) -> void:
	s.minute += 1
	if s.minute >= 1440:
		s.minute = 0
		s.day += 1
		s.jobs_done_today = []
		events.append({"type": "day", "day": s.day})
		Farming.on_new_day(s, db, events)
	if s.minute % 60 == 0:
		events.append({"type": "hour", "hour": s.hour()})


static func season_index(day: int, days_per_season: int) -> int:
	return floori((day - 1) / float(days_per_season)) % 4


static func year(day: int, days_per_season: int) -> int:
	return floori((day - 1) / float(days_per_season * 4)) + 1
