extends Node2D
## FarmVille tarzı izometrik çiftlik haritası.
## Izgara (i, j) → dünya: x = (i - j) * TW/2, y = (i + j) * TH/2
## Veri: data/farms.json. Oyuncu kiraladığı çiftlikler de aynı sahneyi kullanacak.

signal tapped(world_pos: Vector2)
signal tile_pressed(t: Vector2i)

const TW := 128.0
const TH := 64.0
const FOOTPRINT := {"house": [3, 3], "barn": [4, 3], "greenhouse": [4, 3], "tree": [1, 1],
	"apple": [1, 1], "rock": [1, 1], "hay": [1, 1]}

var farm_id := ""
var farm: Dictionary = {}
var cols := 14
var rows := 14
var objects: Node2D
var animals: Dictionary = {}
var player_pos := Vector2.ZERO
var map_size := Vector2.ZERO ## Uyumluluk için (kamera)
var bounds := Rect2()

var _occupied: Dictionary = {} ## Vector2i -> true
var _plot_crop: Dictionary = {} ## Vector2i -> crop
var _path: Dictionary = {}
var _grass_a: Color
var _highlight: Node2D
var _tiles_layer: Node2D
var _fx_layer: Node2D
var _time := 0.0
var owned := false ## Oyuncunun kendi arazisi mi
var tool_mode := "" ## Boşsa dokunma = yürü
var _dragging := false
var _last_tile := Vector2i(-99, -99)


func setup(id: String) -> void:
	farm_id = id
	farm = Database.map_def(id)
	owned = Database.lands.has(id)
	var sz: Array = farm.get("size", [14, 14])
	cols = int(sz[0])
	rows = int(sz[1])


func _ready() -> void:
	bounds = Rect2(-rows * TW / 2 - 260, -240, (cols + rows) * TW / 2 + 520, (cols + rows) * TH / 2 + 480)
	map_size = bounds.size
	for p in farm.get("plots", []):
		var r: Array = p["rect"]
		for i in range(int(r[0]), int(r[0]) + int(r[2])):
			for j in range(int(r[1]), int(r[1]) + int(r[3])):
				_plot_crop[Vector2i(i, j)] = str(p["crop"])
	for r in farm.get("paths", []):
		for i in range(int(r[0]), int(r[0]) + int(r[2])):
			for j in range(int(r[1]), int(r[1]) + int(r[3])):
				_path[Vector2i(i, j)] = true
	_tiles_layer = Node2D.new()
	add_child(_tiles_layer)
	_tiles_layer.draw.connect(_draw_owned_tiles)
	if owned:
		EventBus.state_changed.connect(_tiles_layer.queue_redraw)
	objects = Node2D.new()
	objects.y_sort_enabled = true
	add_child(objects)
	_build_objects()
	_highlight = Node2D.new()
	_highlight.z_index = 5
	add_child(_highlight)
	_highlight.draw.connect(_draw_highlight)
	_fx_layer = Node2D.new()
	_fx_layer.z_index = 20
	add_child(_fx_layer)
	_spawn_cats()
	EventBus.cat_adopted.connect(func(_c, _p): _spawn_cats())


func _process(delta: float) -> void:
	_time += delta
	_highlight.queue_redraw()
	if owned and int(_time * 4) % 2 == 0:
		_tiles_layer.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if owned and tool_mode != "":
				_dragging = true
				_last_tile = Vector2i(-99, -99)
				_emit_tile(get_global_mouse_position())
			else:
				tapped.emit(get_global_mouse_position())
			get_viewport().set_input_as_handled()
		else:
			_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		_emit_tile(get_global_mouse_position())
		get_viewport().set_input_as_handled()


func _emit_tile(p: Vector2) -> void:
	var t := to_tile(p)
	if t != _last_tile and in_grid(t):
		_last_tile = t
		tile_pressed.emit(t)


# ---------- Koordinatlar ----------

static func corner(a: float, b: float) -> Vector2:
	return Vector2((a - b) * TW / 2.0, (a + b) * TH / 2.0)


static func tile_center(t: Vector2i) -> Vector2:
	return corner(t.x + 0.5, t.y + 0.5)


static func to_tile(p: Vector2) -> Vector2i:
	var a := p.x / (TW / 2.0)
	var b := p.y / (TH / 2.0)
	return Vector2i(floori((a + b) / 2.0), floori((b - a) / 2.0))


func in_grid(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < cols and t.y < rows


func in_bounds(p: Vector2) -> bool:
	return in_grid(to_tile(p))


func is_blocked(p: Vector2) -> bool:
	var t := to_tile(p)
	return not in_grid(t) or _occupied.has(t)


func gate_tile() -> Vector2i:
	var g: Array = farm.get("gate", [cols - 1, rows / 2])
	return Vector2i(int(g[0]), int(g[1]))


func spawn_position() -> Vector2:
	return tile_center(gate_tile() - Vector2i(1, 0))


func work_rect() -> Rect2i:
	if owned:
		var a := int(GameState.player.farms.get(farm_id, {}).get("area", 4))
		return Rect2i(1, 1, a, a)
	var w: Array = farm.get("work_area", [1, 1, 4, 4])
	return Rect2i(int(w[0]), int(w[1]), int(w[2]), int(w[3]))


## main.gd ile uyumlu: etkileşim noktası
func place_at(p: Vector2) -> Dictionary:
	var t := to_tile(p)
	if Vector2(t - gate_tile()).length() <= 1.6:
		return {"id": "exit", "type": "exit", "name": "Köye dön"}
	if not owned and work_rect().grow(1).has_point(t):
		return {"id": farm_id, "type": "workplace", "name": farm["name"]}
	return {}


# ---------- Nesneler ----------

func _build_objects() -> void:
	for o in farm.get("objects", []):
		var type := str(o["type"])
		var at: Array = o["at"]
		var fp: Array = o.get("size", FOOTPRINT.get(type, [1, 1]))
		var i := int(at[0])
		var j := int(at[1])
		var w := int(fp[0])
		var d := int(fp[1])
		for a in range(i, i + w):
			for b in range(j, j + d):
				_occupied[Vector2i(a, b)] = true
		var bottom := corner(i + w, j + d)
		match type:
			"house":
				_box_node(i, j, w, d, 74, Color("#f3e5c8"), Color(str(farm.get("roof", "#c62828"))), false)
			"barn":
				_box_node(i, j, w, d, 92, Color("#b71c1c"), Color("#5d4037"), true)
			"greenhouse":
				var gw := (w + d) * TW / 2.0
				_sprite("res://assets/buildings/sera.png", Vector2((corner(i, j + d).x + corner(i + w, j).x) / 2.0, bottom.y + 6), gw * 1.05)
			"apple":
				_sprite("res://assets/nature/elma_agaci.png", tile_center(Vector2i(i, j)) + Vector2(0, 18), 130)
			"tree":
				var n := Node2D.new()
				n.position = tile_center(Vector2i(i, j)) + Vector2(0, 14)
				n.draw.connect(func(): load("res://scenes/world/world.gd")._draw_tree_on(n, Vector2.ZERO, 36.0))
				objects.add_child(n)
			"rock":
				_sprite("res://assets/nature/kaya.png", tile_center(Vector2i(i, j)) + Vector2(0, 20), 100)
			"hay":
				var h := Node2D.new()
				h.position = tile_center(Vector2i(i, j)) + Vector2(0, 12)
				h.draw.connect(func(): _draw_hay(h))
				objects.add_child(h)


func _sprite(path: String, pos: Vector2, width: float) -> Sprite2D:
	var tex: Texture2D = load(path)
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.centered = false
	sp.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height())
	sp.scale = Vector2.ONE * (width / tex.get_width())
	sp.position = pos
	objects.add_child(sp)
	return sp


func _draw_hay(n: CanvasItem) -> void:
	n.draw_set_transform(Vector2(0, -4), 0, Vector2(1, 0.45))
	n.draw_circle(Vector2.ZERO, 40, Color(0, 0, 0, 0.2))
	n.draw_set_transform(Vector2.ZERO)
	n.draw_rect(Rect2(-36, -46, 72, 40), Color("#e6b84a"))
	n.draw_set_transform(Vector2(0, -46), 0, Vector2(1, 0.4))
	n.draw_circle(Vector2.ZERO, 36, Color("#f3d27a"))
	n.draw_set_transform(Vector2.ZERO)
	for k in 3:
		n.draw_line(Vector2(-36, -38 + k * 12), Vector2(36, -38 + k * 12), Color("#c99a2e"), 2)
	n.draw_line(Vector2(-12, -46), Vector2(-12, -6), Color("#8d6e63"), 3)
	n.draw_line(Vector2(12, -46), Vector2(12, -6), Color("#8d6e63"), 3)


## İzometrik bina (FarmVille tarzı kutu + beşik çatı)
func _box_node(i: int, j: int, w: int, d: int, h: float, wall: Color, roof: Color, barn: bool) -> void:
	var node := Node2D.new()
	var S := corner(i + w, j + d)
	node.position = S
	var N := corner(i, j) - S
	var E := corner(i + w, j) - S
	var W := corner(i, j + d) - S
	var So := Vector2.ZERO
	var up := Vector2(0, -h)
	var rh := h * 0.75
	var r1 := (N + W) / 2.0 + up + Vector2(0, -rh)
	var r2 := (E + So) / 2.0 + up + Vector2(0, -rh)
	node.draw.connect(func():
		# gölge
		node.draw_colored_polygon(PackedVector2Array([N + Vector2(20, 8), E + Vector2(30, 10), So + Vector2(20, 12), W + Vector2(10, 8)]), Color(0, 0, 0, 0.22))
		# arka çatı
		node.draw_colored_polygon(PackedVector2Array([N + up, E + up, r2, r1]), roof.darkened(0.25))
		# duvarlar
		node.draw_colored_polygon(PackedVector2Array([W, So, So + up, W + up]), wall.darkened(0.12))
		node.draw_colored_polygon(PackedVector2Array([So, E, E + up, So + up]), wall)
		node.draw_colored_polygon(PackedVector2Array([So + up, E + up, r2]), wall.lightened(0.05))
		if barn:
			for k in range(1, 6):
				var t := k / 6.0
				node.draw_line(W.lerp(So, t), (W + up).lerp(So + up, t), wall.darkened(0.3), 2)
		# kapı (sağ duvar)
		var dc := So.lerp(E, 0.5)
		var dw := (E - So).normalized() * (34.0 if barn else 18.0)
		var dh := Vector2(0, -h * (0.8 if barn else 0.62))
		var door := PackedVector2Array([dc - dw, dc + dw, dc + dw + dh, dc - dw + dh])
		node.draw_colored_polygon(door, Color("#5d4037"))
		if barn:
			node.draw_line(dc - dw, dc + dw + dh, Color.WHITE, 4)
			node.draw_line(dc + dw, dc - dw + dh, Color.WHITE, 4)
			node.draw_polyline(PackedVector2Array([dc - dw, dc + dw, dc + dw + dh, dc - dw + dh, dc - dw]), Color.WHITE, 4)
		else:
			# pencereler (sol duvar)
			for t in [0.3, 0.7]:
				var wc := W.lerp(So, t) + Vector2(0, -h * 0.55)
				var ww := (So - W).normalized() * 16.0
				var wh := Vector2(0, -24)
				node.draw_colored_polygon(PackedVector2Array([wc - ww, wc + ww, wc + ww + wh, wc - ww + wh]), Color("#81d4fa"))
				node.draw_polyline(PackedVector2Array([wc - ww, wc + ww, wc + ww + wh, wc - ww + wh, wc - ww]), Color("#5d4037"), 3)
		# ön çatı
		node.draw_colored_polygon(PackedVector2Array([W + up + Vector2(-6, 4), So + up + Vector2(0, 6), r2, r1]), roof)
		for k in range(1, 5):
			var t2 := k / 5.0
			node.draw_line((W + up).lerp(r1, t2), (So + up).lerp(r2, t2), roof.darkened(0.15), 2)
		node.draw_line(r1, r2, roof.lightened(0.2), 4)
		node.draw_polyline(PackedVector2Array([W + up + Vector2(-6, 4), So + up + Vector2(0, 6), r2, r1, W + up + Vector2(-6, 4)]), roof.darkened(0.4), 2))
	objects.add_child(node)


# ---------- Kendi arazin: karolar ve efektler ----------

func _draw_owned_tiles() -> void:
	if not owned or not GameState.player.farms.has(farm_id):
		return
	var ci := _tiles_layer
	for i in cols:
		for j in rows:
			var t := Vector2i(i, j)
			if not Farming.is_unlocked(GameState.player, farm_id, t):
				if t.x > 0 and t.y > 0 and t.x < cols - 1 and t.y < rows - 1:
					ci.draw_colored_polygon(_diamond(t, 1), Color(0.2, 0.3, 0.1, 0.45))
					var c := tile_center(t)
					ci.draw_line(c + Vector2(-18, -6), c + Vector2(-6, 6), Color(0.1, 0.15, 0.05, 0.4), 3)
					ci.draw_line(c + Vector2(6, -6), c + Vector2(18, 6), Color(0.1, 0.15, 0.05, 0.4), 3)
				continue
			draw_tile_state(ci, t, Farming.tile(GameState.player, farm_id, t))
	# açık alan çerçevesi
	var wr := work_rect()
	ci.draw_polyline(PackedVector2Array([corner(wr.position.x, wr.position.y), corner(wr.end.x, wr.position.y),
		corner(wr.end.x, wr.end.y), corner(wr.position.x, wr.end.y), corner(wr.position.x, wr.position.y)]), Color(1, 1, 1, 0.35), 3)


func draw_tile_state(ci: CanvasItem, t: Vector2i, tl: Dictionary) -> void:
	var c := tile_center(t)
	var st := str(tl.get("s", "weeds"))
	match st:
		"weeds":
			ci.draw_colored_polygon(_diamond(t, 1), Color("#6c9c35"))
			for k in 4:
				var p := c + Vector2(-26 + k * 17, ((k * 7 + t.x + t.y) % 3) * 6 - 8)
				ci.draw_line(p + Vector2(0, 6), p + Vector2(-6, -12), Color("#3f6b1e"), 3)
				ci.draw_line(p + Vector2(0, 6), p + Vector2(5, -14), Color("#4f8126"), 3)
			ci.draw_circle(c + Vector2(14, 10), 5, Color("#9e9e9e"))
		"grass":
			ci.draw_colored_polygon(_diamond(t, 2), Color("#8fd056"))
		"plowed", "planted", "withered":
			var wet := st == "planted" and bool(tl.get("w", false))
			ci.draw_colored_polygon(_diamond(t, 3), Color("#4e3423") if wet else Color("#7a5236"))
			var iv := Vector2(TW / 2.0, TH / 2.0)
			var jv := Vector2(-TW / 2.0, TH / 2.0)
			for k in [-0.25, 0.0, 0.25]:
				var a: Vector2 = c + jv * k
				ci.draw_line(a - iv * 0.3, a + iv * 0.3, Color("#3b281a") if wet else Color("#5d3f2c"), 3)
			if st == "withered":
				for off in [Vector2(-18, -2), Vector2(18, -2), Vector2(0, 8)]:
					ci.draw_line(c + off + Vector2(0, 6), c + off + Vector2(-8, -6), Color("#6d4c41"), 3)
					ci.draw_line(c + off + Vector2(0, 6), c + off + Vector2(7, -4), Color("#8d6e63"), 3)
			elif st == "planted":
				_draw_crop(ci, c, str(tl["c"]), Farming.stage(Database, tl))


func _draw_crop(ci: CanvasItem, c: Vector2, crop: String, stage: int) -> void:
	var spots := [Vector2(-20, -2), Vector2(20, -2), Vector2(0, 9)]
	if stage == 0:
		for off in spots:
			ci.draw_circle(c + off, 3, Color("#d7ccc8"))
		return
	if stage == 1:
		for off in spots:
			ci.draw_line(c + off + Vector2(0, 3), c + off + Vector2(-4, -7), Color("#7cb342"), 3)
			ci.draw_line(c + off + Vector2(0, 3), c + off + Vector2(4, -7), Color("#9ccc65"), 3)
		return
	var ripe := stage == 3
	var sc := 1.0 if ripe else 0.7
	for off in spots:
		var p: Vector2 = c + off
		match crop:
			"marul":
				ci.draw_circle(p + Vector2(0, -4), 12 * sc, Color("#7cb342"))
				ci.draw_circle(p + Vector2(0, -6), 8 * sc, Color("#c5e1a5") if ripe else Color("#9ccc65"))
			"maydanoz":
				for k in 4:
					ci.draw_circle(p + Vector2(-7 + k * 5, -8 - (k % 2) * 5) * Vector2(1, sc), 5 * sc, Color("#2e7d32"))
			"roka":
				for k in 3:
					ci.draw_line(p + Vector2(0, 4), p + Vector2(-10 + k * 10, -14) * sc, Color("#558b2f"), 5)
			"sogan":
				for k in 3:
					ci.draw_line(p + Vector2(-4 + k * 4, 2), p + Vector2(-6 + k * 6, -22 * sc), Color("#689f38"), 3)
				if ripe:
					ci.draw_circle(p + Vector2(0, 4), 7, Color("#efebe9"))
			"domates":
				ci.draw_line(p + Vector2(0, 6), p + Vector2(0, -22 * sc), Color("#6d4c41"), 3)
				ci.draw_circle(p + Vector2(0, -10 * sc), 12 * sc, Color("#43a047"))
				if ripe:
					ci.draw_circle(p + Vector2(-5, -8), 5, Color("#e53935"))
					ci.draw_circle(p + Vector2(6, -13), 5, Color("#e53935"))
			"patates":
				ci.draw_circle(p + Vector2(0, -6), 12 * sc, Color("#558b2f"))
				if ripe:
					ci.draw_circle(p + Vector2(-4, -12), 3, Color("#f3e5f5"))
					ci.draw_circle(p + Vector2(5, -9), 3, Color("#ce93d8"))
			_:
				ci.draw_circle(p + Vector2(0, -6), 10 * sc, Color("#66bb6a"))
	if ripe:
		var a := 0.5 + 0.5 * sin(_time * 5.0 + c.x)
		ci.draw_circle(c + Vector2(26, -26), 4, Color(1, 1, 0.6, a))


## Görsel efekt: parçacık + uçan yazı
func fx(t: Vector2i, kind: String, text: String = "", col: Color = Color.WHITE) -> void:
	var c := tile_center(t)
	if kind != "":
		var p := CPUParticles2D.new()
		p.position = c
		p.one_shot = true
		p.emitting = true
		p.amount = 14
		p.lifetime = 0.6
		p.explosiveness = 0.9
		p.direction = Vector2(0, -1)
		p.spread = 70
		p.initial_velocity_min = 80
		p.initial_velocity_max = 170
		p.gravity = Vector2(0, 380)
		p.scale_amount_min = 3
		p.scale_amount_max = 6
		p.color = {"dirt": Color("#8d6e63"), "water": Color("#4fc3f7"), "harvest": Color("#ffd54f")}.get(kind, Color.WHITE)
		_fx_layer.add_child(p)
		get_tree().create_timer(1.0).timeout.connect(p.queue_free)
	if text != "":
		var l := Label.new()
		l.text = text
		l.add_theme_font_size_override("font_size", 30)
		l.add_theme_color_override("font_color", col)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("outline_size", 8)
		l.position = c + Vector2(-60, -60)
		l.size = Vector2(120, 40)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_fx_layer.add_child(l)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(l, "position:y", l.position.y - 70, 1.0).set_ease(Tween.EASE_OUT)
		tw.tween_property(l, "modulate:a", 0.0, 1.0).set_delay(0.4)
		tw.chain().tween_callback(l.queue_free)
	_tiles_layer.queue_redraw()


func center_position() -> Vector2:
	return corner(cols / 2.0, rows / 2.0)


func _spawn_cats() -> void:
	var Animal := load("res://scenes/world/animal.gd")
	for id in GameState.player.cat_homes:
		if GameState.player.cat_homes[id] != farm_id or animals.has(id):
			continue
		var a: Node2D = Animal.new()
		a.pet_id = id
		a.data = Database.pets[id]
		a.world = self
		var wr := work_rect()
		a.position = tile_center(wr.position + wr.size / 2)
		objects.add_child(a)
		var c1 := corner(wr.position.x, wr.position.y)
		var c2 := corner(wr.end.x, wr.end.y)
		var c3 := corner(wr.end.x, wr.position.y)
		var c4 := corner(wr.position.x, wr.end.y)
		var r := Rect2(c4.x, c1.y, c3.x - c4.x, c2.y - c1.y)
		a.set_territory(r)
		animals[id] = a


# ---------- Statik çizim ----------

func _diamond(t: Vector2i, shrink: float = 0.0) -> PackedVector2Array:
	var c := tile_center(t)
	var hx := TW / 2.0 - shrink * 2
	var hy := TH / 2.0 - shrink
	return PackedVector2Array([c + Vector2(0, -hy), c + Vector2(hx, 0), c + Vector2(0, hy), c + Vector2(-hx, 0)])


func _draw() -> void:
	# dış alan
	draw_rect(bounds.grow(600), Color("#4f8a2b"))
	var outer := PackedVector2Array([corner(-1, -1), corner(cols + 1, -1), corner(cols + 1, rows + 1), corner(-1, rows + 1)])
	draw_colored_polygon(outer, Color("#a1887f"))
	for i in cols:
		for j in rows:
			var t := Vector2i(i, j)
			var shade := 0.04 * float((i + j) % 2) + 0.03 * sin(i * 1.7 + j * 2.3)
			var g := Color("#7cc242").darkened(shade)
			if _path.has(t):
				draw_colored_polygon(_diamond(t), Color("#d2b48c").darkened(shade * 0.5))
				draw_circle(tile_center(t) + Vector2(14, 4), 3, Color("#a1887f"))
				continue
			draw_colored_polygon(_diamond(t), g)
			if _plot_crop.has(t):
				_draw_plot(t, _plot_crop[t])
			elif (i * 7 + j * 3) % 5 == 0:
				var c := tile_center(t)
				for k in 3:
					draw_line(c + Vector2(-8 + k * 6, 6), c + Vector2(-10 + k * 7, -6), g.darkened(0.25), 2)
	_draw_fence()


func _draw_plot(t: Vector2i, crop: String) -> void:
	var c := tile_center(t)
	if crop == "tallgrass":
		draw_colored_polygon(_diamond(t, 2), Color("#6aa83a"))
		for k in 7:
			var p := c + Vector2(-34 + k * 11, (k % 3) * 6 - 8)
			draw_line(p + Vector2(0, 8), p + Vector2(-6, -18), Color("#3f7a22"), 3)
			draw_line(p + Vector2(0, 8), p + Vector2(4, -22), Color("#57a031"), 3)
		return
	draw_colored_polygon(_diamond(t, 3), Color("#7a5236"))
	# sürülmüş çizgiler
	var iv := Vector2(TW / 2.0, TH / 2.0)
	var jv := Vector2(-TW / 2.0, TH / 2.0)
	for k in [-0.25, 0.0, 0.25]:
		var a: Vector2 = c + jv * k
		draw_line(a - iv * 0.3, a + iv * 0.3, Color("#5d3f2c"), 3)
	match crop:
		"wheat":
			for k in 5:
				var p := c + Vector2(-30 + k * 15, (k % 2) * 8 - 6)
				draw_line(p + Vector2(0, 10), p + Vector2(-2, -18), Color("#c49a2c"), 3)
				draw_line(p + Vector2(0, 10), p + Vector2(5, -14), Color("#d4aa3c"), 3)
				draw_circle(p + Vector2(-2, -20), 4, Color("#f2c94c"))
				draw_circle(p + Vector2(5, -16), 4, Color("#e8bd3f"))
		"tallgrass":
			for k in 6:
				var p := c + Vector2(-30 + k * 12, (k % 3) * 6 - 6)
				draw_line(p + Vector2(0, 8), p + Vector2(-5, -16), Color("#4c8c2b"), 3)
				draw_line(p + Vector2(0, 8), p + Vector2(4, -20), Color("#5fa83a"), 3)
		"cabbage":
			for off in [Vector2(-18, -2), Vector2(18, -2), Vector2(0, 8)]:
				draw_circle(c + off, 11, Color("#558b2f"))
				draw_circle(c + off + Vector2(0, -2), 7, Color("#8bc34a"))
		"tomato":
			for off in [Vector2(-18, 0), Vector2(18, 0)]:
				draw_line(c + off + Vector2(0, 8), c + off + Vector2(0, -22), Color("#6d4c41"), 3)
				draw_circle(c + off + Vector2(0, -10), 13, Color("#43a047"))
				draw_circle(c + off + Vector2(-5, -8), 4, Color("#e53935"))
				draw_circle(c + off + Vector2(5, -14), 4, Color("#e53935"))
		_:
			for off in [Vector2(-20, -4), Vector2(0, 4), Vector2(20, -4)]:
				draw_line(c + off + Vector2(0, 4), c + off + Vector2(-4, -8), Color("#66bb6a"), 3)
				draw_line(c + off + Vector2(0, 4), c + off + Vector2(4, -8), Color("#81c784"), 3)


func _fence_line(a: Vector2, b: Vector2) -> void:
	var col := Color("#8d6e63")
	draw_line(a + Vector2(0, -10), b + Vector2(0, -10), col, 4)
	draw_line(a + Vector2(0, -22), b + Vector2(0, -22), col, 4)
	var n := maxi(1, int(a.distance_to(b) / 48.0))
	for k in n + 1:
		var p := a.lerp(b, k / float(n))
		draw_rect(Rect2(p.x - 4, p.y - 30, 8, 30), Color("#5d4037"))


func _draw_fence() -> void:
	var g := gate_tile()
	_fence_line(corner(0, 0), corner(cols, 0))
	_fence_line(corner(0, 0), corner(0, rows))
	_fence_line(corner(0, rows), corner(cols, rows))
	# kapılı kenar (i = cols)
	_fence_line(corner(cols, 0), corner(cols, g.y - 1))
	_fence_line(corner(cols, g.y + 2), corner(cols, rows))
	for side in [g.y - 1, g.y + 2]:
		var p := corner(cols, side)
		draw_rect(Rect2(p.x - 7, p.y - 48, 14, 48), Color("#4e342e"))
		draw_circle(p + Vector2(0, -52), 7, Color("#ffd54f"))


# ---------- Vurgu ----------

func _draw_highlight() -> void:
	var s := GameState.player
	if s == null or s.active_job == "":
		return
	if str(Database.jobs.get(s.active_job, {}).get("farm", "")) != farm_id:
		return
	var wr := work_rect()
	var poly := PackedVector2Array([corner(wr.position.x, wr.position.y), corner(wr.end.x, wr.position.y),
		corner(wr.end.x, wr.end.y), corner(wr.position.x, wr.end.y), corner(wr.position.x, wr.position.y)])
	var a := 0.55 + 0.45 * sin(_time * 4.0)
	_highlight.draw_polyline(poly, Color(1, 0.92, 0.23, a), 8)
	var center := tile_center(wr.position + wr.size / 2)
	var d := center - player_pos
	if not wr.grow(1).has_point(to_tile(player_pos)) and d.length() > 160:
		var dir := d.normalized()
		var tip := player_pos + dir * (95 + 8 * sin(_time * 6.0))
		var side := dir.orthogonal() * 18
		_highlight.draw_colored_polygon(PackedVector2Array([tip + dir * 26, tip + side, tip - side]), Color("#ffeb3b"))
