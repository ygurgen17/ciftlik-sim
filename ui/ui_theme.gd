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
	t.set_stylebox("panel", "PanelContainer", _box(Color(0.13, 0.16, 0.13, 0.96), 20, 20))
	t.set_stylebox("panel", "Panel", _box(Color(0.12, 0.14, 0.12, 0.92)))
	t.set_stylebox("normal", "Button", button_box(Color("#43a047")))
	t.set_stylebox("hover", "Button", button_box(Color("#4caf50")))
	t.set_stylebox("pressed", "Button", button_box(Color("#2e7d32")))
	t.set_stylebox("disabled", "Button", button_box(Color("#555a55")))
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


static func chip(bg: Color) -> StyleBoxFlat:
	var sb := _box(bg, 16, 10)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.shadow_color = Color(0, 0, 0, 0.25)
	sb.shadow_size = 4
	return sb


static func button_box(c: Color) -> StyleBoxFlat:
	var sb := _box(c, 18, 14)
	sb.border_width_bottom = 6
	sb.border_color = c.darkened(0.35)
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	return sb


static func bar_fill(c: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(8)
	return sb
