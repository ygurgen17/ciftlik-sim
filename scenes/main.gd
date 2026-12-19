extends Node2D
## Ana sahne: aktif haritayı (köy veya çiftlik) yükler, oyuncu ve arayüzü bağlar.

const Town := preload("res://scenes/world/world.gd")
const FarmMap := preload("res://scenes/world/farm_map.gd")
const Player := preload("res://scenes/world/player.gd")
const Hud := preload("res://ui/hud.gd")

var world: Node2D
var player: Node2D
var camera: Camera2D
var hud: CanvasLayer
var current_place: Dictionary = {}
var _framed_area := 0


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("#4f8a2b"))
	player = Player.new()
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	player.add_child(camera)

	hud = Hud.new()
	add_child(hud)
	hud.action_pressed.connect(_on_action)
	hud.travel_requested.connect(_on_travel)
	hud.tool_changed.connect(func(t: String):
		if world is FarmMap:
			world.tool_mode = t)
	EventBus.state_changed.connect(_update_action)
	EventBus.state_reset.connect(_load_location)
	EventBus.state_changed.connect(func():
		if world is FarmMap and world.owned and camera.top_level:
			var wr: Rect2i = world.work_rect()
			if wr.size.x != _framed_area:
				_framed_area = wr.size.x
				_frame_own_farm())
	UpdateChecker.update_available.connect(hud.show_update)
	UpdateChecker.check_finished.connect(func(found: bool, msg: String):
		if not found and hud.modal != null:
			hud.show_toast(msg))
	_load_location()
	UpdateChecker.check()


## Oyuncunun bulunduğu yeri yükler (köy veya çiftlik)
func _load_location() -> void:
	var loc := GameState.player.location
	if loc != "town" and not Database.farms.has(loc) and not Database.lands.has(loc):
		loc = "town"
		GameState.player.location = loc
	if world != null:
		if player.get_parent():
			player.get_parent().remove_child(player)
		world.queue_free()
		world = null
	if loc == "town":
		world = Town.new()
	else:
		world = FarmMap.new()
		world.setup(loc)
	add_child(world)
	move_child(world, 0)
	world.tapped.connect(_on_tap)
	var own_farm := Database.lands.has(loc)
	if world is FarmMap:
		world.tile_pressed.connect(_on_tile)

	world.objects.add_child(player)
	player.world = world
	if loc == "town":
		player.bounds = Rect2(Vector2.ZERO, world.map_size)
	else:
		player.bounds = world.bounds
	player.position = _safe_pos(GameState.player.pos)
	player.stop()
	GameState.player.pos = player.position

	var lim: Rect2 = player.bounds if loc != "town" else Rect2(Vector2(0, -140), world.map_size + Vector2(0, 260))
	camera.limit_left = int(lim.position.x)
	camera.limit_top = int(lim.position.y)
	camera.limit_right = int(lim.end.x)
	camera.limit_bottom = int(lim.end.y)
	camera.zoom = Vector2.ONE if loc == "town" else Vector2(0.8, 0.8)
	# Kendi çiftliğinde kamera sabit: tüm tarla görünür, sürükleyerek işlem yapılır
	camera.top_level = own_farm
	if own_farm:
		_frame_own_farm()
	else:
		camera.position = Vector2.ZERO
	hud.set_farm_mode(own_farm)
	camera.reset_smoothing()
	current_place = {}
	_update_action()
	hud.refresh()


## Kamerayı ekilebilir alana ortala; alan büyüdükçe uzaklaş
func _frame_own_farm() -> void:
	var wr: Rect2i = world.work_rect()
	camera.global_position = FarmMap.corner(wr.position.x + wr.size.x / 2.0, wr.position.y + wr.size.y / 2.0) + Vector2(60, 10)
	var z := clampf(1.25 - wr.size.x * 0.06, 0.72, 1.05)
	camera.zoom = Vector2(z, z)


func _safe_pos(p: Vector2) -> Vector2:
	if p.x < -0.5 and p.y < -0.5:
		return world.spawn_position()
	if not world.in_bounds(p) or world.is_blocked(p):
		return world.spawn_position()
	return p


func _on_tap(p: Vector2) -> void:
	if GameState.player.is_working():
		return
	player.move_to(p)


func _on_travel(dest: String) -> void:
	player.stop()
	GameState.player.pos = player.position
	var r := GameState.apply(Actions.travel(GameState.player, Database, dest))
	if r["ok"]:
		_load_location()


var _last_err := ""
var _last_err_time := 0.0


## Kendi tarlanda bir karoya alet uygulandı (dokunma veya sürükleme)
func _on_tile(t: Vector2i) -> void:
	if not (world is FarmMap):
		return
	var s := GameState.player
	var tool: String = hud.current_tool
	var r := Farming.act(s, Database, world.farm_id, t, tool, hud.current_seed)
	if not r["ok"]:
		var now := Time.get_ticks_msec() / 1000.0
		if r["msg"] != "" and (r["msg"] != _last_err or now - _last_err_time > 2.0):
			hud.show_toast(r["msg"], false)
			_last_err = r["msg"]
			_last_err_time = now
		return
	var text := ""
	var col := Color.WHITE
	if r["msg"] != "":
		text = r["msg"]
		col = Color("#ffeb3b")
	elif int(r["xp"]) > 0:
		text = "+%d XP" % int(r["xp"])
		col = Color("#b3e5fc")
	elif int(r["money"]) < 0:
		text = "%d TL" % int(r["money"])
		col = Color("#ffcc80")
	world.fx(t, r["fx"], text, col)
	r["msg"] = ""
	GameState.apply(r)


func _process(_delta: float) -> void:
	if world == null:
		return
	world.player_pos = player.position
	var place: Dictionary = world.place_at(player.position)
	if place.get("id", "") != current_place.get("id", ""):
		current_place = place
		_update_action()


func _update_action() -> void:
	if hud == null:
		return
	var s := GameState.player
	var p := current_place
	if p.is_empty() or s.is_working():
		hud.set_action("")
		return
	match str(p["type"]):
		"job_board":
			hud.set_action("İş Panosu")
		"market":
			hud.set_action("Markete gir")
		"lodging":
			hud.set_action("Pansiyonda uyu (%d TL)" % int(Database.economy["lodging_price"]))
		"bench":
			hud.set_action("Bankta uyu (ücretsiz)")
		"soup_kitchen":
			hud.set_action("Aşevi: çorba iç")
		"travel":
			hud.set_action("Çiftliklere git")
		"realestate":
			hud.set_action("Emlakçı")
		"exit":
			hud.set_action("Köye dön")
		"workplace":
			if s.active_job != "" and str(Database.jobs[s.active_job]["farm"]) == str(p["id"]):
				hud.set_action("Çalış: %s" % Database.jobs[s.active_job]["name"])
			else:
				hud.set_action("")
		_:
			hud.set_action("")


func _on_action() -> void:
	var p := current_place
	if p.is_empty():
		return
	var s := GameState.player
	match str(p["type"]):
		"job_board":
			hud.open_jobs()
		"market":
			hud.open_market()
		"lodging":
			GameState.apply(Actions.sleep(s, Database, true))
		"bench":
			GameState.apply(Actions.sleep(s, Database, false))
		"soup_kitchen":
			GameState.apply(Actions.soup_kitchen(s, Database))
		"travel":
			hud.open_map()
		"realestate":
			hud.open_realestate()
		"exit":
			_on_travel("town")
		"workplace":
			if s.active_job != "":
				player.stop()
				GameState.player.pos = player.position
				GameState.apply(Actions.start_work(s, Database, s.active_job))
