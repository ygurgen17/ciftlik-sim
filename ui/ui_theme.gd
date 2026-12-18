class_name UiTheme
extends RefCounted
## Mobil için büyük ve okunaklı arayüz teması.


static func _box(bg: Color, radius: int = 14, pad: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


static func make() -> Theme:
	var t := Theme.new()
	t.default_font_size = 26
	t.set_stylebox("panel", "PanelContainer", _box(Color(0.12, 0.14, 0.12, 0.92)))
	t.set_stylebox("panel", "Panel", _box(Color(0.12, 0.14, 0.12, 0.92)))
	t.set_stylebox("normal", "Button", _box(Color("#43a047"), 12, 14))
	t.set_stylebox("hover", "Button", _box(Color("#4caf50"), 12, 14))
	t.set_stylebox("pressed", "Button", _box(Color("#2e7d32"), 12, 14))
	t.set_stylebox("disabled", "Button", _box(Color("#555a55"), 12, 14))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.5))
	t.set_color("font_color", "Label", Color.WHITE)
	t.set_stylebox("background", "ProgressBar", _box(Color(0, 0, 0, 0.5), 8, 0))
	t.set_stylebox("fill", "ProgressBar", _box(Color("#66bb6a"), 8, 0))
	t.set_font_size("font_size", "ProgressBar", 18)
	return t


static func card_box() -> StyleBoxFlat:
	return _box(Color(1, 1, 1, 0.08), 12, 14)
