extends Node2D
## Dolaşan hayvan (kedi/köpek).
## Tek görselden hareket: yürürken zıplama + sallanma, dururken nefes alma.
## Kedi: sahiplendiği tarlada yaşar, köpekleri kovalar. Köpek: kovalanınca kaçar.

enum State { IDLE, WALK, CHASE, FLEE }

var pet_id := ""
var data: Dictionary = {}
var world: Node = null
var territory := Rect2() ## Kedinin sahiplendiği tarla (yoksa boş)

var state := State.IDLE
var _sprite: Sprite2D
var _base_scale := 1.0
var _target := Vector2.ZERO
var _home := Vector2.ZERO
var _wait := 0.0
var _t := 0.0
var _chase_t := 0.0
var _chase_cd := 0.0
var _other: Node2D = null
var _stuck := 0.0
var _rng := RandomNumberGenerator.new()


func is_cat() -> bool:
	return data.get("kind", "") == "cat"


func speed() -> float:
	return float(data.get("speed", 80))


func _ready() -> void:
	_rng.randomize()
	add_to_group("animals")
	var tex: Texture2D = load(str(data["sprite"]))
	_sprite = Sprite2D.new()
	_sprite.texture = tex
	_sprite.centered = false
	_sprite.offset = Vector2(-tex.get_width() / 2.0, -tex.get_height())
	_base_scale = float(data.get("height", 70)) / tex.get_height()
	_sprite.scale = Vector2.ONE * _base_scale
	add_child(_sprite)
	var h: Array = data.get("home", [1200, 900])
	_home = Vector2(float(h[0]), float(h[1]))
	_wait = _rng.randf_range(0.3, 2.5)
	_chase_cd = _rng.randf_range(8, 25)


func set_territory(r: Rect2) -> void:
	territory = r
	_home = r.get_center()
	_go(_home, State.WALK)


func _draw() -> void:
	var w := float(data.get("height", 70)) * 0.55
	draw_set_transform(Vector2(0, -2), 0, Vector2(1.0, 0.32))
	draw_circle(Vector2.ZERO, w, Color(0, 0, 0, 0.25))


func _go(p: Vector2, s: State) -> void:
	_target = p
	state = s


func _random_target() -> Vector2:
	for i in 12:
		var p: Vector2
		if territory.has_area():
			var r := territory.grow(-25)
			p = Vector2(_rng.randf_range(r.position.x, r.end.x), _rng.randf_range(r.position.y, r.end.y))
		else:
			p = _home + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(40, 240)
		if world == null or (not world.is_blocked(p) and Rect2(Vector2.ZERO, world.map_size).grow(-30).has_point(p)):
			return p
	return _home


## Köpek: kovalayandan kaç
func flee_from(chaser: Node2D, seconds: float) -> void:
	_other = chaser
	_chase_t = seconds
	state = State.FLEE


func _nearest_dog(max_dist: float) -> Node2D:
	var best: Node2D = null
	var bd := max_dist
	for a in get_tree().get_nodes_in_group("animals"):
		if a == self or a.is_cat():
			continue
		var d := position.distance_to(a.position)
		if d < bd:
			bd = d
			best = a
	return best


func _process(delta: float) -> void:
	_t += delta
	_chase_cd -= delta
	match state:
		State.IDLE:
			_animate(false, delta)
			if is_cat():
				_try_chase()
			_wait -= delta
			if _wait <= 0.0 and state == State.IDLE:
				_go(_random_target(), State.WALK)
		State.WALK:
			if _move_toward(_target, speed(), delta):
				state = State.IDLE
				_wait = _rng.randf_range(2.0, 6.0)
			if is_cat():
				_try_chase()
		State.CHASE:
			_chase_t -= delta
			if _other == null or not is_instance_valid(_other) or _chase_t <= 0.0:
				state = State.IDLE
				_wait = 1.5
			else:
				_move_toward(_other.position, speed() * 2.2, delta)
		State.FLEE:
			_chase_t -= delta
			if _other == null or not is_instance_valid(_other) or _chase_t <= 0.0:
				state = State.IDLE
				_wait = 2.0
			else:
				var away := (position - _other.position).normalized()
				if away == Vector2.ZERO:
					away = Vector2.RIGHT
				_move_toward(position + away * 120, speed() * 2.0, delta)


func _try_chase() -> void:
	# Bölgesine giren köpeği hemen kovalar, dışarıda arada bir
	var dog: Node2D = null
	if territory.has_area():
		for a in get_tree().get_nodes_in_group("animals"):
			if not a.is_cat() and territory.grow(40).has_point(a.position):
				dog = a
				break
	if dog == null and _chase_cd <= 0.0:
		_chase_cd = _rng.randf_range(20, 45)
		if _rng.randf() < 0.5:
			dog = _nearest_dog(500)
	if dog != null and dog.state != State.FLEE:
		_other = dog
		_chase_t = 4.0
		state = State.CHASE
		dog.flee_from(self, 4.5)


## Hedefe yürür; vardıysa true
func _move_toward(goal: Vector2, spd: float, delta: float) -> bool:
	var step := position.move_toward(goal, spd * delta) - position
	if step.length() < 0.01:
		_animate(false, delta)
		return true
	var next := position + step
	if world != null and (world.is_blocked(next) or not Rect2(Vector2.ZERO, world.map_size).has_point(next)):
		if not world.is_blocked(position + Vector2(step.x, 0)):
			next = position + Vector2(step.x, 0)
		elif not world.is_blocked(position + Vector2(0, step.y)):
			next = position + Vector2(0, step.y)
		else:
			_stuck += delta
			if _stuck > 1.0:
				_stuck = 0.0
				_target = _random_target()
			_animate(false, delta)
			return false
	_stuck = 0.0
	position = next
	if absf(step.x) > 0.05:
		_sprite.flip_h = step.x > 0 ## Görseller sola bakıyor
	_animate(true, delta, spd)
	return position.distance_to(goal) < 2.0


func _animate(moving: bool, _delta: float, spd: float = 0.0) -> void:
	if moving:
		var f := _t * (8.0 + spd / 25.0)
		_sprite.position.y = -absf(sin(f)) * float(data.get("height", 70)) * 0.07
		_sprite.rotation = sin(f) * 0.05
		_sprite.scale = Vector2.ONE * _base_scale
	else:
		_sprite.position.y = 0.0
		_sprite.rotation = 0.0
		_sprite.scale = Vector2(_base_scale, _base_scale * (1.0 + 0.018 * sin(_t * 2.5)))
