extends Node
## Sistemler arası iletişim. Sistemler birbirini doğrudan çağırmaz.

signal state_changed
signal state_reset
signal notify(text: String, ok: bool)
signal day_passed(day: int)
signal job_finished(job_id: String, pay: int)
signal level_up(level: int)
signal location_changed(loc: String)
signal cat_adopted(cat_id: String, place_id: String)
