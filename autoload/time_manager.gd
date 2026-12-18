extends Node
## Gerçek zamanı oyun zamanına çevirir.
## Oyun kapalıyken veya menü açıkken zaman durur.

var paused: bool = false
var _acc: float = 0.0


func _process(delta: float) -> void:
	if paused or GameState.player == null:
		return
	var eco: Dictionary = Database.economy
	var spm := float(eco.get("real_seconds_per_game_minute", 0.5))
	var mult := 1.0
	if GameState.player.is_working():
		mult = float(eco.get("work_time_multiplier", 30))
	_acc += delta * mult
	var n := floori(_acc / spm)
	if n > 0:
		_acc -= n * spm
		GameState.advance(mini(n, 120))
