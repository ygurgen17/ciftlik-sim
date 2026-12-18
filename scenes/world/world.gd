extends Node2D
## Köy haritası. Statik katman bir kez çizilir; vurgu katmanı ayrı güncellenir.
## Grafikler kodla üretiliyor; ileride sprite/TileMapLayer ile değiştirilebilir.

signal tapped(world_pos: Vector2)

const SOLID_STYLES := ["building", "barn", "greenhouse"]
const ROADS := [Rect2(850, 0, 100, 1100), Rect2(0, 520, 1800, 80)]
const POND := Rect2(1380, 820, 170, 150)

var map_size := Vector2(2400, 1500)
var solids: Array[Rect2] = []
var player_pos := Vector2.ZERO

var _trees: Array = []
var _flowers: Array = []
var _grass: ImageTexture
var _dirt: ImageTexture
var _soil: ImageTexture
var _highlight: Node2D
var _labels: Node2D
var _time := 0.0
var _rocks: Array = []
var objects: Node2D ## Y sıralı katman: binalar, ağaçlar, hayvanlar, oyuncu
var animals: Dictionary = {}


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
	objects = Node2D.new()
	objects.y_sort_enabled = true
	add_child(objects)
	_build_objects()
	_labels = Node2D.new()
	_labels.z_index = 4
	add_child(_labels)
	_labels.draw.connect(func():
		for id in Database.places:
			_draw_label(Database.places[id]))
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


func in_bounds(p: Vector2) -> bool:
	return Rect2(Vector2.ZERO, map_size).grow(-30).has_point(p)


func spawn_position() -> Vector2:
	var sp: Array = Database.economy.get("start_position", [935, 660])
	return Vector2(float(sp[0]), float(sp[1]))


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
	while _trees.size() < 45 and tries < 3000:
		tries += 1
		var p := Vector2(rng.randf_range(20, map_size.x - 20), rng.randf_range(20, map_size.y - 20))
		if _free_spot(p, 40):
			_trees.append([p, rng.randf_range(26, 40)])
			solids.append(Rect2(p - Vector2(10, 0), Vector2(20, 16)))
	var rt := 0
	while _rocks.size() < 9 and rt < 2000:
		rt += 1
		var rp := Vector2(rng.randf_range(60, map_size.x - 60), rng.randf_range(80, map_size.y - 30))
		if _free_spot(rp, 60):
			_rocks.append(rp)
			solids.append(Rect2(rp.x - 35, rp.y - 22, 70, 22))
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


static func _draw_tree_on(ci: CanvasItem, p: Vector2, r: float) -> void:
	ci.draw_set_transform(p + Vector2(6, 10), 0, Vector2(1.0, 0.45))
	ci.draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.22))
	ci.draw_set_transform(Vector2.ZERO)
	ci.draw_rect(Rect2(p.x - 6, p.y - 10, 12, 22), Color("#6d4c41"))
	ci.draw_circle(p + Vector2(0, -r * 0.9), r, Color("#2e7d32"))
	ci.draw_circle(p + Vector2(-r * 0.35, -r * 1.05), r * 0.7, Color("#388e3c"))
	ci.draw_circle(p + Vector2(r * 0.25, -r * 1.25), r * 0.55, Color("#43a047"))
	ci.draw_circle(p + Vector2(r * 0.3, -r * 1.35), r * 0.25, Color("#66bb6a"))


func _sprite_node(tex_path: String, pos: Vector2, width: float) -> Sprite2D:
	var tex: Texture2D = load(tex_path)
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.centered = false
	sp.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height())
	sp.scale = Vector2.ONE * (width / tex.get_width())
	sp.position = pos
	objects.add_child(sp)
	return sp


func _build_objects() -> void:
	# Görselli binalar
	for id in Database.places:
		var p: Dictionary = Database.places[id]
		if p.has("sprite"):
			var r := place_rect(p)
			var w := r.size.x * (1.3 if p["style"] == "sign" else 1.15)
			_sprite_node(str(p["sprite"]), Vector2(r.get_center().x, r.end.y + 8), w)
		elif str(p.get("style", "")) in ["building", "barn"]:
			# Görseli olmayan binalar kodla çizilir (Y sıralı)
			var n := Node2D.new()
			var r2 := place_rect(p)
			n.position = Vector2(r2.position.x, r2.end.y)
			var pd := p
			n.draw.connect(func():
				var rr := Rect2(Vector2(0, -r2.size.y), r2.size)
				_draw_building_on(n, rr, Color(str(pd["color"])), Color(str(pd.get("roof", "#5d4037"))), pd["style"] == "barn"))
			objects.add_child(n)
		if str(p.get("style", "")) == "orchard":
			var r3 := place_rect(p)
			var ty := r3.position.y + 110
			while ty < r3.end.y + 20:
				var tx := r3.position.x + 70
				while tx < r3.end.x - 40:
					_sprite_node("res://assets/nature/elma_agaci.png", Vector2(tx, ty), 115)
					solids.append(Rect2(tx - 10, ty - 14, 20, 14))
					tx += 115
				ty += 105
	# Ağaçlar
	for t in _trees:
		var tn := Node2D.new()
		tn.position = t[0]
		var rad: float = t[1]
		tn.draw.connect(func(): _draw_tree_on(tn, Vector2.ZERO, rad))
		objects.add_child(tn)
	# Kayalar
	for rp in _rocks:
		_sprite_node("res://assets/nature/kaya.png", rp, 95)
	# Hayvanlar
	var Animal := load("res://scenes/world/animal.gd")
	for id in Database.pets:
		if GameState.player and GameState.player.cat_homes.has(id):
			continue
		var a: Node2D = Animal.new()
		a.pet_id = id
		a.data = Database.pets[id]
		a.world = self
		var h: Array = a.data["home"]
		a.position = Vector2(float(h[0]), float(h[1]))
		objects.add_child(a)
		animals[id] = a
	apply_cat_homes()
	EventBus.cat_adopted.connect(func(_c, _p): apply_cat_homes())
	EventBus.state_reset.connect(apply_cat_homes)


func apply_cat_homes() -> void:
	# Çiftlik sahiplenen kedi köyden ayrılır
	var homes: Dictionary = GameState.player.cat_homes if GameState.player else {}
	for id in animals.keys():
		if homes.has(id):
			animals[id].queue_free()
			animals.erase(id)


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
	if p.has("sprite") or str(p.get("style", "")) in ["building", "barn"]:
		return
	if p.has("ground_sprite"):
		draw_texture_rect(load(str(p["ground_sprite"])), r.grow(30), false)
		return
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
					draw_circle(Vector2(tx + 10, ty + 20), 22, Color(0, 0, 0, 0.08))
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
		"signpost":
			draw_rect(Rect2(r.get_center().x - 6, r.position.y - 30, 12, 90), Color("#5d4037"))
			var bx := r.get_center().x - 10
			var arrow := PackedVector2Array([Vector2(bx, r.position.y - 26), Vector2(bx + 110, r.position.y - 26),
				Vector2(bx + 136, r.position.y - 6), Vector2(bx + 110, r.position.y + 14), Vector2(bx, r.position.y + 14)])
			draw_colored_polygon(arrow, Color("#a1887f"))
			draw_polyline(arrow + PackedVector2Array([arrow[0]]), Color("#4e342e"), 3)
			draw_string(ThemeDB.fallback_font, Vector2(bx + 10, r.position.y), "Çiftlikler", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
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


func _draw_building_on(ci: CanvasItem, r: Rect2, wall: Color, roof: Color, barn: bool) -> void:
	_ci = ci
	_draw_building(r, wall, roof, barn)
	_ci = null


var _ci: CanvasItem = null


func _draw_building(r: Rect2, wall: Color, roof: Color, barn: bool) -> void:
	if _ci == null:
		_ci = self
	_ci.draw_rect(Rect2(r.position + Vector2(10, 12), r.size), Color(0, 0, 0, 0.25))
	var roof_h := r.size.y * 0.55
	var wall_r := Rect2(r.position.x, r.position.y + roof_h, r.size.x, r.size.y - roof_h)
	_ci.draw_rect(wall_r, wall)
	_ci.draw_rect(Rect2(wall_r.position.x, wall_r.end.y - 10, wall_r.size.x, 10), wall.darkened(0.2))
	var roof_r := Rect2(r.position.x - 10, r.position.y, r.size.x + 20, roof_h + 6)
	_ci.draw_rect(roof_r, roof)
	var stripe := roof_r.position.y + 14
	while stripe < roof_r.end.y:
		_ci.draw_line(Vector2(roof_r.position.x, stripe), Vector2(roof_r.end.x, stripe), roof.darkened(0.15), 3)
		stripe += 18
	_ci.draw_rect(Rect2(roof_r.position.x, roof_r.position.y, roof_r.size.x, 10), roof.lightened(0.15))
	_ci.draw_rect(roof_r, roof.darkened(0.35), false, 3)
	var dw := 50.0
	if barn:
		var door := Rect2(wall_r.get_center().x - 45, wall_r.end.y - 78, 90, 78)
		_ci.draw_rect(door, Color("#5d4037"))
		_ci.draw_line(door.position, door.end, Color.WHITE, 5)
		_ci.draw_line(Vector2(door.end.x, door.position.y), Vector2(door.position.x, door.end.y), Color.WHITE, 5)
		_ci.draw_rect(door, Color.WHITE, false, 5)
	else:
		var door := Rect2(wall_r.get_center().x - dw / 2, wall_r.end.y - 70, dw, 70)
		_ci.draw_rect(door, Color("#5d4037"))
		_ci.draw_circle(door.position + Vector2(dw - 10, 38), 4, Color("#ffd54f"))
		for side in [-1, 1]:
			var wx: float = wall_r.get_center().x + side * (wall_r.size.x * 0.3) - 24
			var win := Rect2(wx, wall_r.position.y + 14, 48, 38)
			_ci.draw_rect(win, Color("#81d4fa"))
			_ci.draw_line(Vector2(win.get_center().x, win.position.y), Vector2(win.get_center().x, win.end.y), Color.WHITE, 3)
			_ci.draw_line(Vector2(win.position.x, win.get_center().y), Vector2(win.end.x, win.get_center().y), Color.WHITE, 3)
			_ci.draw_rect(win, Color("#5d4037"), false, 3)
	_ci.draw_rect(wall_r, wall.darkened(0.4), false, 3)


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
	_labels.draw_rect(box, Color(0, 0, 0, 0.55))
	_labels.draw_string(font, box.position + Vector2(12, 28), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color.WHITE)


# ---------- Vurgu (aktif iş) ----------

func _draw_highlight() -> void:
	# Aktif iş varsa: çiftlik yolu tabelasını göster
	var s := GameState.player
	if s == null or s.active_job == "" or not Database.places.has("tabela"):
		return
	var r := place_rect(Database.places["tabela"])
	var a := 0.55 + 0.45 * sin(_time * 4.0)
	_highlight.draw_rect(r.grow(30), Color(1, 0.92, 0.23, a), false, 8)
	var d := r.get_center() - player_pos
	if d.length() > 260:
		var dir := d.normalized()
		var tip := player_pos + dir * (95 + 8 * sin(_time * 6.0))
		var side := dir.orthogonal() * 18
		_highlight.draw_colored_polygon(PackedVector2Array([tip + dir * 26, tip + side, tip - side]), Color("#ffeb3b"))
		_highlight.draw_polyline(PackedVector2Array([tip + dir * 26, tip + side, tip - side, tip + dir * 26]), Color("#5d4037"), 3)
