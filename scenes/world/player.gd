extends Node2D
## Oyuncu karakteri: dokunulan yere yürür.

const SPEED := 280.0

var target: Vector2
var moving := false
var bounds := Rect2(0, 0, 1400, 2100)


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


func _process(delta: float) -> void:
	if not moving:
		return
	position = position.move_toward(target, SPEED * delta)
	queue_redraw()
	if position.distance_to(target) < 1.0:
		moving = false
		GameState.player.pos = position


func _draw() -> void:
	draw_circle(Vector2(0, 26), 18, Color(0, 0, 0, 0.25))
	draw_rect(Rect2(-14, -6, 28, 32), Color("#1e88e5"))
	draw_circle(Vector2(0, -18), 14, Color("#ffcc80"))
	draw_rect(Rect2(-20, -32, 40, 6), Color("#f9a825"))
	draw_rect(Rect2(-12, -42, 24, 12), Color("#f9a825"))
	if moving:
		draw_circle(target - position, 10, Color(1, 1, 1, 0.6))
