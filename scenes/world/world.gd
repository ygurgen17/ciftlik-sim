extends Node2D
## Köy haritası. Şimdilik kodla çiziliyor (geçici grafik); ileride TileMapLayer + sprite.

signal tapped(world_pos: Vector2)

var map_size := Vector2(1400, 2100)


func _ready() -> void:
	var ms: Array = Database.economy.get("map_size", [1400, 2100])
	map_size = Vector2(float(ms[0]), float(ms[1]))
	EventBus.state_changed.connect(queue_redraw)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tapped.emit(get_global_mouse_position())
		get_viewport().set_input_as_handled()


func place_rect(p: Dictionary) -> Rect2:
	var r: Array = p["rect"]
	return Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))


## Oyuncunun etkileşim alanındaki yer (yoksa boş)
func place_at(pos: Vector2) -> Dictionary:
	for id in Database.places:
		var p: Dictionary = Database.places[id]
		if place_rect(p).grow(60).has_point(pos):
			return p
	return {}


func _draw() -> void:
	var font := ThemeDB.fallback_font
	# Zemin
	draw_rect(Rect2(Vector2.ZERO, map_size), Color("#7cb342"))
	for i in 220:
		var x := fmod(i * 197.0, map_size.x)
		var y := fmod(i * 331.0, map_size.y)
		draw_circle(Vector2(x, y), 5, Color("#689f38"))
	# Yollar
	var road := Color("#d7ccc8")
	draw_rect(Rect2(map_size.x / 2 - 45, 0, 90, map_size.y), road)
	draw_rect(Rect2(0, 560, map_size.x, 70), road)
	draw_rect(Rect2(0, 1340, map_size.x, 70), road)
	draw_rect(Rect2(0, 1040, map_size.x, 60), road)

	var active_place := ""
	if GameState.player and GameState.player.active_job != "":
		active_place = str(Database.jobs[GameState.player.active_job]["place"])

	for id in Database.places:
		var p: Dictionary = Database.places[id]
		var r := place_rect(p)
		var col := Color(str(p["color"]))
		match str(p.get("style", "")):
			"field":
				draw_rect(r, col)
				var y := r.position.y + 20
				while y < r.end.y - 10:
					draw_line(Vector2(r.position.x + 10, y), Vector2(r.end.x - 10, y), col.darkened(0.25), 4)
					y += 28
			"meadow":
				draw_rect(r, col)
				for i in 40:
					var px := r.position.x + fmod(i * 53.0, r.size.x - 20) + 10
					var py := r.position.y + fmod(i * 37.0, r.size.y - 20) + 10
					draw_line(Vector2(px, py), Vector2(px - 4, py - 12), col.darkened(0.3), 3)
			"orchard":
				draw_rect(r, col.darkened(0.1))
				var ty := r.position.y + 50
				while ty < r.end.y - 20:
					var tx := r.position.x + 50
					while tx < r.end.x - 20:
						draw_circle(Vector2(tx, ty), 26, Color("#2e7d32"))
						draw_circle(Vector2(tx + 8, ty - 6), 6, Color("#e53935"))
						tx += 90
					ty += 90
			"greenhouse":
				draw_rect(r, col)
				var gx := r.position.x
				while gx < r.end.x:
					draw_line(Vector2(gx, r.position.y), Vector2(gx, r.end.y), Color("#80deea"), 3)
					gx += 34
			"sign":
				draw_rect(Rect2(r.position.x + r.size.x / 2 - 6, r.position.y + 40, 12, 60), Color("#5d4037"))
				draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 60), col)
			"bench":
				draw_rect(Rect2(r.position.x, r.position.y + 20, r.size.x, 22), col)
				draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 12), col.darkened(0.2))
			_:
				# bina
				draw_rect(r, col)
				var roof := PackedVector2Array([
					Vector2(r.position.x - 12, r.position.y),
					Vector2(r.end.x + 12, r.position.y),
					Vector2(r.position.x + r.size.x / 2, r.position.y - 50)])
				draw_colored_polygon(roof, col.darkened(0.35))
				draw_rect(Rect2(r.position.x + r.size.x / 2 - 22, r.end.y - 60, 44, 60), Color("#4e342e"))
		draw_rect(r, Color(0, 0, 0, 0.35), false, 3)
		if id == active_place:
			draw_rect(r.grow(10), Color("#ffeb3b"), false, 8)
		# İsim
		var label_pos := Vector2(r.position.x, r.end.y + 30)
		if str(p.get("style", "")) == "sign":
			label_pos = Vector2(r.position.x, r.position.y + 40)
		draw_string_outline(font, label_pos, str(p["name"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, 6, Color(0, 0, 0, 0.7))
		draw_string(font, label_pos, str(p["name"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 24, Color.WHITE)
