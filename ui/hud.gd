extends CanvasLayer
## Arayüz: üst bilgi çubuğu, alt butonlar, paneller, bildirimler.

signal action_pressed

var root: Control
var money_label: Label
var time_label: Label
var hunger_bar: ProgressBar
var energy_bar: ProgressBar
var job_label: Label
var action_button: Button
var toast_panel: PanelContainer
var toast_label: Label
var toast_time := 0.0
var work_overlay: Control
var work_label: Label
var work_bar: ProgressBar
var modal: Control = null
var _reopen: Callable = Callable()
var _new_game_armed := false


func _ready() -> void:
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiTheme.make()
	add_child(root)
	_build_top()
	_build_bottom()
	_build_toast()
	_build_work_overlay()
	EventBus.state_changed.connect(refresh)
	EventBus.notify.connect(show_toast)
	refresh()


# ---------- Yapı ----------

func _build_top() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	root.add_child(panel)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", 28)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)

	var row1 := HBoxContainer.new()
	v.add_child(row1)
	money_label = Label.new()
	money_label.add_theme_font_size_override("font_size", 32)
	money_label.add_theme_color_override("font_color", Color("#ffd54f"))
	money_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(money_label)
	time_label = Label.new()
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row1.add_child(time_label)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 16)
	v.add_child(row2)
	hunger_bar = _bar(row2, "Tokluk", Color("#ffa726"))
	energy_bar = _bar(row2, "Enerji", Color("#42a5f5"))

	job_label = Label.new()
	job_label.add_theme_font_size_override("font_size", 22)
	job_label.add_theme_color_override("font_color", Color("#fff59d"))
	v.add_child(job_label)


func _bar(parent: Control, title: String, col: Color) -> ProgressBar:
	var h := HBoxContainer.new()
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(h)
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 22)
	h.add_child(l)
	var b := ProgressBar.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.custom_minimum_size = Vector2(0, 26)
	b.max_value = 100
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(8)
	b.add_theme_stylebox_override("fill", fill)
	h.add_child(b)
	return b


func _build_bottom() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(panel)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	m.add_child(h)
	h.add_child(_button("Çanta", open_bag, Vector2(130, 90)))
	action_button = _button("", func(): action_pressed.emit(), Vector2(0, 90))
	action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_button.add_theme_font_size_override("font_size", 28)
	action_button.add_theme_stylebox_override("normal", _flat(Color("#fb8c00")))
	action_button.add_theme_stylebox_override("hover", _flat(Color("#ff9800")))
	action_button.add_theme_stylebox_override("pressed", _flat(Color("#e65100")))
	h.add_child(action_button)
	h.add_child(_button("Menü", open_menu, Vector2(130, 90)))


func _build_toast() -> void:
	toast_panel = PanelContainer.new()
	toast_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast_panel.offset_bottom = -170
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.visible = false
	root.add_child(toast_panel)
	toast_label = Label.new()
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.custom_minimum_size = Vector2(560, 0)
	toast_panel.add_child(toast_label)


func _build_work_overlay() -> void:
	work_overlay = ColorRect.new()
	(work_overlay as ColorRect).color = Color(0, 0, 0, 0.35)
	work_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	work_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	work_overlay.visible = false
	root.add_child(work_overlay)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	work_overlay.add_child(c)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(560, 0)
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	work_label = Label.new()
	work_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(work_label)
	work_bar = ProgressBar.new()
	work_bar.custom_minimum_size = Vector2(0, 34)
	work_bar.max_value = 100
	v.add_child(work_bar)


func _button(text: String, cb: Callable, min_size: Vector2 = Vector2(0, 76)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.pressed.connect(cb)
	return b


func _flat(c: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	return sb


func _label(text: String, size: int = 24, col: Color = Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


# ---------- Güncelleme ----------

func _process(delta: float) -> void:
	if toast_time > 0.0:
		toast_time -= delta
		if toast_time <= 0.0:
			toast_panel.visible = false


func refresh() -> void:
	var s := GameState.player
	if s == null or money_label == null:
		return
	money_label.text = "%d TL" % s.money
	time_label.text = "Gün %d · %s · %s" % [s.day, Database.season_name(s.day), s.clock_text()]
	hunger_bar.value = s.hunger
	energy_bar.value = s.energy
	if s.active_job != "":
		var job: Dictionary = Database.jobs[s.active_job]
		var place: Dictionary = Database.places[job["place"]]
		job_label.text = "Aktif iş: %s → %s" % [job["name"], place["name"]]
	else:
		job_label.text = "Aktif iş: yok · İş Panosu'na git"
	work_overlay.visible = s.is_working()
	if s.is_working():
		var job2: Dictionary = Database.jobs[s.work["job_id"]]
		var total := float(s.work["total"])
		work_bar.value = (total - float(s.work["remaining"])) / total * 100.0
		work_label.text = "%s yapılıyor...\nKazanç: %d TL" % [job2["name"], int(s.work["pay"])]


func set_action(text: String) -> void:
	action_button.text = text
	action_button.visible = text != ""


func show_toast(text: String, ok: bool = true) -> void:
	toast_label.text = text
	toast_label.add_theme_color_override("font_color", Color.WHITE if ok else Color("#ff8a80"))
	toast_panel.visible = true
	toast_time = 2.8


# ---------- Panel altyapısı ----------

func open_modal(title: String, reopen: Callable = Callable()) -> VBoxContainer:
	_clear_modal()
	_reopen = reopen
	var overlay := ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.55)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(overlay)
	modal = overlay
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(c)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(660, 0)
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	var t := _label(title, 32, Color("#ffd54f"))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 760)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)
	v.add_child(_button("Kapat", close_modal))
	TimeManager.paused = true
	return content


func _clear_modal() -> void:
	if modal != null:
		modal.queue_free()
		modal = null


func close_modal() -> void:
	_clear_modal()
	_reopen = Callable()
	_new_game_armed = false
	TimeManager.paused = false


func _card(parent: Control) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.card_box())
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	return v


## Eylemi çalıştır, sonra açık paneli yenile
func _do(result: Dictionary) -> void:
	GameState.apply(result)
	if _reopen.is_valid():
		_reopen.call()


# ---------- Paneller ----------

func open_jobs() -> void:
	var s := GameState.player
	var c := open_modal("İş Panosu", open_jobs)
	c.add_child(_label("Her iş günde bir kez yapılır. Kabul et, iş yerine git, Çalış'a bas.", 22, Color("#cfd8dc")))
	for id in Database.jobs:
		var job: Dictionary = Database.jobs[id]
		var place: Dictionary = Database.places[job["place"]]
		var card := _card(c)
		card.add_child(_label("%s — %s" % [job["name"], place["name"]], 26, Color("#ffffff")))
		card.add_child(_label("Ücret: %d TL · Süre: %s · Enerji: %d · Saat %02d-%02d" % [
			int(job["pay"]), _duration(int(job["minutes"])), int(job["energy"]),
			int(job["start_hour"]), int(job["end_hour"])], 21, Color("#c5e1a5")))
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 64)
		if id in s.jobs_done_today:
			b.text = "Bugün yapıldı"
			b.disabled = true
		elif s.active_job == id:
			b.text = "Vazgeç"
			b.pressed.connect(func(): _do(Actions.cancel_job(GameState.player)))
		elif s.active_job != "":
			b.text = "Önce mevcut işi bitir"
			b.disabled = true
		else:
			b.text = "Kabul et"
			b.pressed.connect(func(): _do(Actions.accept_job(GameState.player, Database, id)))
		card.add_child(b)


func open_market() -> void:
	var s := GameState.player
	var c := open_modal("Köy Marketi", open_market)
	c.add_child(_label("Paran: %d TL" % s.money, 26, Color("#ffd54f")))
	for id in Database.items:
		var item: Dictionary = Database.items[id]
		var card := _card(c)
		var row := HBoxContainer.new()
		card.add_child(row)
		var info := _label("%s — %d TL\nTokluk +%d%s · Çantada: %d" % [
			item["name"], int(item["price"]), int(item["hunger"]),
			(" · Enerji +%d" % int(item["energy"])) if int(item.get("energy", 0)) > 0 else "",
			s.item_count(id)], 23)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var b := _button("Satın al", func(): _do(Actions.buy(GameState.player, Database, id)), Vector2(170, 70))
		b.disabled = s.money < int(item["price"])
		row.add_child(b)


func open_bag() -> void:
	var s := GameState.player
	var c := open_modal("Çanta", open_bag)
	if s.inventory.is_empty():
		c.add_child(_label("Çantan boş. Marketten yiyecek alabilirsin.", 24, Color("#cfd8dc")))
		return
	for id in s.inventory:
		var item: Dictionary = Database.items.get(id, {"name": id, "category": ""})
		var card := _card(c)
		var row := HBoxContainer.new()
		card.add_child(row)
		var info := _label("%s × %d" % [item["name"], s.item_count(id)], 26)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		if item.get("category", "") == "food":
			row.add_child(_button("Ye", func(): _do(Actions.eat(GameState.player, Database, id)), Vector2(140, 70)))


func open_menu() -> void:
	var s := GameState.player
	var c := open_modal("Menü", open_menu)
	c.add_child(_label("Sürüm: v%s" % UpdateChecker.current_version(), 24))
	c.add_child(_label("Toplam kazanç: %d TL · Gün: %d" % [s.total_earned, s.day], 24))
	c.add_child(_button("Güncellemeleri kontrol et", func():
		show_toast("Kontrol ediliyor...")
		UpdateChecker.check()))
	var ng := _button("Yeni oyun" if not _new_game_armed else "Emin misin? Tekrar bas", func():
		if _new_game_armed:
			close_modal()
			GameState.new_game()
			show_toast("Yeni oyun başladı.")
		else:
			_new_game_armed = true
			open_menu())
	ng.add_theme_stylebox_override("normal", _flat(Color("#c62828")))
	c.add_child(ng)
	c.add_child(_label("Nasıl oynanır:\n• Haritaya dokun, karakter oraya yürür.\n• İş Panosu'ndan iş al, iş yerine git, Çalış'a bas.\n• Tokluğun düşerse enerjin hızlı biter: marketten yiyecek al ya da Aşevi'ne git.\n• Gece pansiyonda (40 TL) ya da bankta (ücretsiz) uyu.", 22, Color("#cfd8dc")))


func show_update(version: String, url: String, notes: String) -> void:
	var c := open_modal("Yeni sürüm var!")
	c.add_child(_label("v%s yayınlandı. Şu an: v%s" % [version, UpdateChecker.current_version()], 26))
	if notes.strip_edges() != "":
		c.add_child(_label(notes.left(600), 22, Color("#cfd8dc")))
	c.add_child(_label("Yükle'ye bas, APK inince açıp kur. Kayıtların silinmez.", 22, Color("#c5e1a5")))
	var b := _button("Yükle", func(): OS.shell_open(url), Vector2(0, 90))
	b.add_theme_stylebox_override("normal", _flat(Color("#fb8c00")))
	c.add_child(b)


func _duration(m: int) -> String:
	if m % 60 == 0:
		return "%d saat" % (m / 60)
	return "%d sa %d dk" % [floori(m / 60.0), m % 60]
