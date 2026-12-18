extends Node2D
## Ana sahne: dünya + oyuncu + arayüz bağlantıları.

const World := preload("res://scenes/world/world.gd")
const Player := preload("res://scenes/world/player.gd")
const Hud := preload("res://ui/hud.gd")

var world: Node2D
var player: Node2D
var camera: Camera2D
var hud: CanvasLayer
var current_place: Dictionary = {}


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("#558b2f"))
	world = World.new()
	add_child(world)

	player = Player.new()
	player.bounds = Rect2(Vector2.ZERO, world.map_size)
	player.position = _safe_pos(GameState.player.pos)
	player.world = world
	world.objects.add_child(player)

	camera = Camera2D.new()
	camera.limit_left = 0
	camera.limit_top = -140
	camera.limit_right = int(world.map_size.x)
	camera.limit_bottom = int(world.map_size.y) + 120
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	player.add_child(camera)

	hud = Hud.new()
	add_child(hud)

	world.tapped.connect(_on_tap)
	hud.action_pressed.connect(_on_action)
	EventBus.state_changed.connect(_update_action)
	EventBus.state_reset.connect(_on_reset)
	UpdateChecker.update_available.connect(hud.show_update)
	UpdateChecker.check_finished.connect(func(found: bool, msg: String):
		if not found and hud.modal != null:
			hud.show_toast(msg))
	UpdateChecker.check()
	_update_action()


## Eski kayıtlardaki konum yeni haritada geçersizse başlangıca al
func _safe_pos(p: Vector2) -> Vector2:
	if not Rect2(Vector2.ZERO, world.map_size).has_point(p) or world.is_blocked(p):
		var sp: Array = Database.economy.get("start_position", [1200, 850])
		return Vector2(float(sp[0]), float(sp[1]))
	return p


func _on_tap(p: Vector2) -> void:
	if GameState.player.is_working():
		return
	player.move_to(p)


func _on_reset() -> void:
	if player:
		player.position = _safe_pos(GameState.player.pos)
		player.stop()
		camera.reset_smoothing()


func _process(_delta: float) -> void:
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
		"workplace":
			if s.active_job != "" and Database.jobs[s.active_job]["place"] == p["id"]:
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
		"workplace":
			if s.active_job != "":
				player.stop()
				GameState.player.pos = player.position
				GameState.apply(Actions.start_work(s, Database, s.active_job))
