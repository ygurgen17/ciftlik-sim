extends Node2D
## Köy haritası. Statik katman bir kez çizilir; vurgu katmanı ayrı güncellenir.
## Grafikler kodla üretiliyor; ileride sprite/TileMapLayer ile değiştirilebilir.

signal tapped(world_pos: Vector2)

const SOLID_STYLES := ["building", "barn", "greenhouse"]
const ROADS := [Rect2(1150, 0, 100, 1500), Rect2(0, 690, 2400, 90), Rect2(0, 1100, 1150, 70)]
const POND := Rect2(1560, 1180, 170, 150)

var map_size := Vector2(2400, 1500)
var solids: Array[Rect2] = []
var player_pos := Vector2.ZERO

var _trees: Array = []
var _flowers: Array = []
var _grass: ImageTexture
var _dirt: ImageTexture
var _soil: ImageTexture
var _highlight: Node2D
var _time := 0.0


func _ready() -> void:
	var ms: Array = Database.economy.get("map_size", [2400, 1500])
	map_size = Vector2(float(ms[0]), float(ms[1]))
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_grass = _noise_tex(Color("#5f9e35"), Color("#86c24c"), 7, 0.06)
	_dirt = _noise_tex(Color("#c2a77c"), Color("#dbc9a2"), 11, 0.12)
	_soil = _noise_tex(Color("#5d3f2c"), Color("#7f5a40"), 3, 0.18)
	for id in Database.places:
		var p: Dictionary = Database.places[id]
		if str(p.get("style", "")) in SOLID_STYLES:
			solids.append(place_rect(p).grow(-8))
	solids.append(POND.grow(-10))
	_generate_decor()
	_highlight = Node2D.new()
	_highlight.z_index = 5
	add_child(_highlight)
	_highlight.draw.connect(_draw_highlight)


func _process(delta: float) -> void:
	_time += delta
	_highlight.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tapped.emit(get_global_mouse_position())
		get_viewport().set_input_as_handled()


func place_rect(p: Dictionary) -> Rect2:
	var r: Array = p["rect"]
	return Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))


func place_at(pos: Vector2) -> Dictionary:
	for id in Database.places:
		var p: Dictionary = Database.places[id]
		if place_rect(p).grow(60).has_point(pos):
			return p
	return {}


func is_blocked(pos: Vector2) -> bool:
	for r in solids:
		if r.has_point(pos):
			return true
	return false


# ---------- Üretim ----------

func _noise_tex(a: Color, b: Color, seed_val: int, freq: float) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = seed_val
	n.frequency = freq
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var img := n.get_seamless_image(128, 128)
	img.convert(Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			img.set_pixel(x, y, a.lerp(b, img.get_pixel(x, y).r))
	return ImageTexture.create_from_image(img)


func _free_spot(p: Vector2, margin: float) -> bool:
	for r in ROADS:
		if r.grow(margin).has_point(p):
			return false
	if POND.grow(margin + 30).has_point(p):
		return false
	for id in Database.places:
		if place_rect(Database.places[id]).grow(margin + 50).has_point(p):
			return false
	return true


func _generate_decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var tries := 0
	while _trees.size() < 70 and tries < 3000:
		tries += 1
		var p := Vector2(rng.randf_range(20, map_size.x - 20), rng.randf_range(20, map_size.y - 20))
		if _free_spot(p, 40):
			_trees.append([p, rng.randf_range(26, 40)])
			solids.append(Rect2(p - Vector2(10, 0), Vector2(20, 16)))
	var cols := [Color("#ffeb3b"), Color("#f06292"), Color("#ffffff"), Color("#ba68c8")]
	for i in 260:
		var p := Vector2(rng.randf_range(0, map_size.x), rng.randf_range(0, map_size.y))
		if _free_spot(p, 5):
			_flowers.append([p, cols[rng.randi() % cols.size()]])


# ---------- Çizim (statik) ----------

func _draw() -> void:
	draw_texture_rect(_grass, Rect2(Vector2.ZERO, map_size), true)
	for f in _flowers:
		draw_circle(f[0], 4, f[1])
		draw_circle(f[0], 1.5, Color("#ff8f00"))
	for r in ROADS:
		draw_texture_rect(_dirt, r, true)
		draw_rect(r, Color(0, 0, 0, 0.12), false, 3)
	_draw_pond()
	for id in Database.places:
		_draw_place(Database.places[id])
	for t in _trees:
		_draw_tree(t[0], t[1])
	for id in Database.places:
		_draw_label(Database.places[id])


func _draw_pond() -> void:
	var c := POND.get_center()
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * POND.size.x / 2, sin(a) * POND.size.y / 2) * (1.0 + 0.06 * sin(a * 3)))
	draw_colored_polygon(pts, Color("#8d6e63"))
	var inner := PackedVector2Array()
	for p in pts:
		inner.append(c + (p - c) * 0.9)
	draw_colored_polygon(inner, Color("#4fc3f7"))
	draw_line(c + Vector2(-40, -20), c + Vector2(10, -20), Color(1, 1, 1, 0.6), 3)
	draw_line(c + Vector2(0, 15), c + Vector2(35, 15), Color(1, 1, 1, 0.5), 3)


func _draw_tree(p: Vector2, r: float) -> void:
	draw_set_transform(p + Vector2(6, 10), 0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.22))
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(p.x - 6, p.y - 10, 12, 22), Color("#6d4c41"))
	draw_circle(p + Vector2(0, -r * 0.9), r, Color("#2e7d32"))
	draw_circle(p + Vector2(-r * 0.35, -r * 1.05), r * 0.7, Color("#388e3c"))
	draw_circle(p + Vector2(r * 0.25, -r * 1.25), r * 0.55, Color("#43a047"))
	draw_circle(p + Vector2(r * 0.3, -r * 1.35), r * 0.25, Color("#66bb6a"))


func _fence(r: Rect2, gap_side: String) -> void:
	var col := Color("#8d6e63")
	var dark := Color("#5d4037")
	var sides := {
		"top": [r.position, Vector2(r.end.x, r.position.y)],
		"bottom": [Vector2(r.position.x, r.end.y), r.end],
		"left": [r.position, Vector2(r.position.x, r.end.y)],
		"right": [Vector2(r.end.x, r.position.y), r.end],
	}
	for s in sides:
		var a: Vector2 = sides[s][0]
		var b: Vector2 = sides[s][1]
		if s == gap_side:
			var mid := (a + b) / 2
			var dir := (b - a).normalized()
			_fence_segment(a, mid - dir * 50, col, dark)
			_fence_segment(mid + dir * 50, b, col, dark)
		else:
			_fence_segment(a, b, col, dark)


func _fence_segment(a: Vector2, b: Vector2, col: Color, dark: Color) -> void:
	draw_line(a + Vector2(0, -6), b + Vector2(0, -6), col, 4)
	draw_line(a + Vector2(0, 2), b + Vector2(0, 2), col, 4)
	var n := int(a.distance_to(b) / 40.0)
	for i in n + 1:
		var p := a.lerp(b, i / float(maxi(n, 1)))
		draw_rect(Rect2(p.x - 4, p.y - 14, 8, 20), dark)


func _draw_place(p: Dictionary) -> void:
	var r := place_rect(p)
	var col := Color(str(p["color"]))
	var roof := Color(str(p.get("roof", "#5d4037")))
	match str(p.get("style", "")):
		"field":
			draw_texture_rect(_soil, r, true)
			var y := r.position.y + 24
			while y < r.end.y - 12:
				draw_line(Vector2(r.position.x + 12, y), Vector2(r.end.x - 12, y), Color(0, 0, 0, 0.25), 5)
				var x := r.position.x + 30
				while x < r.end.x - 20:
					draw_circle(Vector2(x, y - 8), 5, Color("#7cb342"))
					draw_circle(Vector2(x + 4, y - 11), 3, Color("#9ccc65"))
					x += 46
				y += 38
			_fence(r.grow(10), "bottom" if r.position.y < 690 else "top")
		"meadow":
			draw_rect(r, Color("#8bc34a"))
			for i in 90:
				var px := r.position.x + fmod(i * 61.0, r.size.x - 30) + 15
				var py := r.position.y + fmod(i * 43.0, r.size.y - 30) + 22
				for k in 3:
					draw_line(Vector2(px + k * 5, py), Vector2(px + k * 5 - 5 + k * 3, py - 16), Color("#558b2f"), 3)
			_fence(r.grow(10), "bottom")
		"orchard":
			draw_rect(r, Color("#7cb342"))
			var ty := r.position.y + 70
			while ty < r.end.y:
				var tx := r.position.x + 60
				while tx < r.end.x - 30:
					_draw_tree(Vector2(tx, ty), 30)
					for k in 4:
						draw_circle(Vector2(tx - 14 + k * 9, ty - 34 + (k % 2) * 12), 5, Color("#e53935"))
					tx += 105
				ty += 100
			_fence(r.grow(10), "left")
		"greenhouse":
			draw_rect(Rect2(r.position + Vector2(8, 10), r.size), Color(0, 0, 0, 0.2))
			draw_rect(r, Color("#e0f7fa"))
			var gx := r.position.x + 10
			while gx < r.end.x - 10:
				draw_rect(Rect2(gx, r.position.y + 30, 24, r.size.y - 60), Color("#66bb6a"))
				gx += 44
			draw_rect(r, Color(0.7, 0.95, 1.0, 0.45))
			var fx := r.position.x
			while fx <= r.end.x:
				draw_line(Vector2(fx, r.position.y), Vector2(fx, r.end.y), Color("#90a4ae"), 3)
				fx += r.size.x / 6.0
			draw_line(Vector2(r.position.x, r.get_center().y), Vector2(r.end.x, r.get_center().y), Color("#90a4ae"), 3)
			draw_rect(r, Color("#607d8b"), false, 4)
		"sign":
			for k in [-50, 50]:
				draw_rect(Rect2(r.get_center().x + k - 6, r.position.y + 30, 12, 70), Color("#5d4037"))
			draw_rect(Rect2(r.position.x + 6, r.position.y + 6, r.size.x, 64), Color(0, 0, 0, 0.25))
			draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 64), col)
			draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 64), Color("#4e342e"), false, 4)
			for k in 4:
				draw_rect(Rect2(r.position.x + 14 + k * 38, r.position.y + 10 + (k % 2) * 6, 28, 36), Color("#fffde7"))
				draw_circle(Vector2(r.position.x + 28 + k * 38, r.position.y + 13 + (k % 2) * 6), 3, Color("#e53935"))
		"bench":
			draw_rect(Rect2(r.position.x + 6, r.position.y + 54, r.size.x, 10), Color(0, 0, 0, 0.2))
			for k in 3:
				draw_rect(Rect2(r.position.x, r.position.y + k * 14, r.size.x, 10), col)
			draw_rect(Rect2(r.position.x + 10, r.position.y + 40, 10, 22), Color("#424242"))
			draw_rect(Rect2(r.end.x - 20, r.position.y + 40, 10, 22), Color("#424242"))
		"barn":
			_draw_building(r, col, roof, true)
		_:
			_draw_building(r, col, roof, false)


func _draw_building(r: Rect2, wall: Color, roof: Color, barn: bool) -> void:
	draw_rect(Rect2(r.position + Vector2(10, 12), r.size), Color(0, 0, 0, 0.25))
	var roof_h := r.size.y * 0.55
	var wall_r := Rect2(r.position.x, r.position.y + roof_h, r.size.x, r.size.y - roof_h)
	draw_rect(wall_r, wall)
	draw_rect(Rect2(wall_r.position.x, wall_r.end.y - 10, wall_r.size.x, 10), wall.darkened(0.2))
	var roof_r := Rect2(r.position.x - 10, r.position.y, r.size.x + 20, roof_h + 6)
	draw_rect(roof_r, roof)
	var stripe := roof_r.position.y + 14
	while stripe < roof_r.end.y:
		draw_line(Vector2(roof_r.position.x, stripe), Vector2(roof_r.end.x, stripe), roof.darkened(0.15), 3)
		stripe += 18
	draw_rect(Rect2(roof_r.position.x, roof_r.position.y, roof_r.size.x, 10), roof.lightened(0.15))
	draw_rect(roof_r, roof.darkened(0.35), false, 3)
	var dw := 50.0
	if barn:
		var door := Rect2(wall_r.get_center().x - 45, wall_r.end.y - 78, 90, 78)
		draw_rect(door, Color("#5d4037"))
		draw_line(door.position, door.end, Color.WHITE, 5)
		draw_line(Vector2(door.end.x, door.position.y), Vector2(door.position.x, door.end.y), Color.WHITE, 5)
		draw_rect(door, Color.WHITE, false, 5)
	else:
		var door := Rect2(wall_r.get_center().x - dw / 2, wall_r.end.y - 70, dw, 70)
		draw_rect(door, Color("#5d4037"))
		draw_circle(door.position + Vector2(dw - 10, 38), 4, Color("#ffd54f"))
		for side in [-1, 1]:
			var wx: float = wall_r.get_center().x + side * (wall_r.size.x * 0.3) - 24
			var win := Rect2(wx, wall_r.position.y + 14, 48, 38)
			draw_rect(win, Color("#81d4fa"))
			draw_line(Vector2(win.get_center().x, win.position.y), Vector2(win.get_center().x, win.end.y), Color.WHITE, 3)
			draw_line(Vector2(win.position.x, win.get_center().y), Vector2(win.end.x, win.get_center().y), Color.WHITE, 3)
			draw_rect(win, Color("#5d4037"), false, 3)
	draw_rect(wall_r, wall.darkened(0.4), false, 3)


func _draw_label(p: Dictionary) -> void:
	var font := ThemeDB.fallback_font
	var r := place_rect(p)
	var text := str(p["name"])
	var fsize := 26
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + 24
	var pos := Vector2(r.get_center().x - w / 2, r.end.y + 16)
	if str(p.get("style", "")) in ["field", "meadow", "orchard"]:
		pos.y = r.position.y - 58
	var box := Rect2(pos, Vector2(w, 38))
	draw_rect(box, Color(0, 0, 0, 0.55))
	draw_string(font, box.position + Vector2(12, 28), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color.WHITE)


# ---------- Vurgu (aktif iş) ----------

func _draw_highlight() -> void:
	var s := GameState.player
	if s == null or s.active_job == "":
		return
	var job: Dictionary = Database.jobs.get(s.active_job, {})
	if job.is_empty():
		return
	var r := place_rect(Database.places[job["place"]])
	var a := 0.55 + 0.45 * sin(_time * 4.0)
	_highlight.draw_rect(r.grow(16), Color(1, 0.92, 0.23, a), false, 8)
	var d := r.get_center() - player_pos
	if d.length() > 260:
		var dir := d.normalized()
		var tip := player_pos + dir * (95 + 8 * sin(_time * 6.0))
		var side := dir.orthogonal() * 18
		_highlight.draw_colored_polygon(PackedVector2Array([tip + dir * 26, tip + side, tip - side]), Color("#ffeb3b"))
		_highlight.draw_polyline(PackedVector2Array([tip + dir * 26, tip + side, tip - side, tip + dir * 26]), Color("#5d4037"), 3)
