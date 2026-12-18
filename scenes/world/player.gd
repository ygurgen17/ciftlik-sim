extends Node2D
## Oyuncu karakteri: dokunulan yere yürür, binalara çarpar, yürüme animasyonu.

const SPEED := 300.0

var target: Vector2
var moving := false
var bounds := Rect2(0, 0, 2400, 1500)
var world: Node = null

var _walk_t := 0.0
var _facing := 1.0


func _ready() -> void:
	target = position
	z_index = 10


func move_to(p: Vector2) -> void:
	target = Vector2(clampf(p.x, bounds.position.x + 20, bounds.end.x - 20),
		clampf(p.y, bounds.position.y + 20, bounds.end.y - 20))
	moving = true


func stop() -> void:
	moving = false
	target = position
	queue_redraw()


func _blocked(p: Vector2) -> bool:
	return world != null and world.is_blocked(p)


func _process(delta: float) -> void:
	if not moving:
		return
	var step := position.move_toward(target, SPEED * delta) - position
	if absf(step.x) > 0.5:
		_facing = signf(step.x)
	var next := position + step
	if _blocked(next):
		if not _blocked(position + Vector2(step.x, 0)):
			next = position + Vector2(step.x, 0)
		elif not _blocked(position + Vector2(0, step.y)):
			next = position + Vector2(0, step.y)
		else:
			_arrive()
			return
	position = next
	_walk_t += delta * 12.0
	queue_redraw()
	if position.distance_to(target) < 1.0:
		_arrive()


func _arrive() -> void:
	moving = false
	_walk_t = 0.0
	GameState.player.pos = position
	queue_redraw()


func _draw() -> void:
	var swing := sin(_walk_t) * 6.0 if moving else 0.0
	var bob := absf(sin(_walk_t)) * 3.0 if moving else 0.0
	# Gölge
	draw_set_transform(Vector2(0, 30), 0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 20, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2(0, -bob))
	# Bacaklar
	draw_rect(Rect2(-10 + swing * 0.5, 14, 8, 16 + bob), Color("#3e2723"))
	draw_rect(Rect2(2 - swing * 0.5, 14, 8, 16 + bob), Color("#3e2723"))
	# Gövde (gömlek + tulum)
	draw_rect(Rect2(-14, -8, 28, 26), Color("#e53935"))
	draw_rect(Rect2(-12, 2, 24, 16), Color("#1e88e5"))
	draw_rect(Rect2(-10, -8, 5, 12), Color("#1e88e5"))
	draw_rect(Rect2(5, -8, 5, 12), Color("#1e88e5"))
	# Kollar
	draw_rect(Rect2(-19, -6 - swing * 0.4, 6, 18), Color("#ffcc80"))
	draw_rect(Rect2(13, -6 + swing * 0.4, 6, 18), Color("#ffcc80"))
	# Kafa
	draw_circle(Vector2(0, -20), 13, Color("#ffcc80"))
	draw_circle(Vector2(6 * _facing, -21), 2.2, Color("#3e2723"))
	# Şapka
	draw_rect(Rect2(-20, -30, 40, 6), Color("#f9a825"))
	draw_rect(Rect2(-12, -40, 24, 12), Color("#fbc02d"))
	draw_rect(Rect2(-12, -31, 24, 3), Color("#8d6e63"))
	draw_set_transform(Vector2.ZERO)
	if moving:
		var t := target - position
		draw_arc(t, 12, 0, TAU, 20, Color(1, 1, 1, 0.8), 3)
