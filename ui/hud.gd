extends CanvasLayer
## Yatay (landscape) arayüz: üst bilgi şeridi, sol alt menü, sağ alt eylem butonu, paneller.

signal action_pressed
signal travel_requested(dest: String)
signal tool_changed(tool: String)

var level_label: Label
var xp_bar: ProgressBar
var toolbar: VBoxContainer
var tool_buttons: Dictionary = {}
var current_tool := ""
var current_seed := "marul"

const SIDE_MARGIN := 44 ## Çentik/kamera deliği için yan boşluk

var root: Control
var money_label: Label
var time_label: Label
var season_label: Label
var hunger_bar: ProgressBar
var energy_bar: ProgressBar
var hunger_val: Label
var energy_val: Label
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
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	m.add_theme_constant_override("margin_left", SIDE_MARGIN)
	m.add_theme_constant_override("margin_right", SIDE_MARGIN)
	m.add_theme_constant_override("margin_top", 10)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(m)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(row)

	var money_box := _chip(row, Color("#3e2723"))
	money_label = Label.new()
	money_label.add_theme_font_size_override("font_size", 30)
	money_label.add_theme_color_override("font_color", Color("#ffd54f"))
	money_label.custom_minimum_size = Vector2(150, 0)
	money_box.add_child(_icon_coin())
	money_box.add_child(money_label)

	var lv_box := _chip(row, Color("#1a237e"))
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 0)
	lv_box.add_child(lv)
	level_label = Label.new()
	level_label.add_theme_font_size_override("font_size", 22)
	level_label.add_theme_color_override("font_color", Color("#ffeb3b"))
	level_label.custom_minimum_size = Vector2(110, 0)
	lv.add_child(level_label)
	xp_bar = ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(110, 10)
	xp_bar.show_percentage = false
	xp_bar.add_theme_stylebox_override("fill", UiTheme.bar_fill(Color("#ffeb3b")))
	lv.add_child(xp_bar)

	var needs := _chip(row, Color(0.1, 0.12, 0.1, 0.85))
	needs.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hb := _need(needs, "Tokluk", Color("#ffa726"))
	hunger_bar = hb[0]
	hunger_val = hb[1]
	var eb := _need(needs, "Enerji", Color("#42a5f5"))
	energy_bar = eb[0]
	energy_val = eb[1]

	var tbox := _chip(row, Color(0.1, 0.12, 0.1, 0.85))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", -4)
	tbox.add_child(tv)
	time_label = Label.new()
	time_label.add_theme_font_size_override("font_size", 30)
	time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_label.custom_minimum_size = Vector2(170, 0)
	tv.add_child(time_label)
	season_label = Label.new()
	season_label.add_theme_font_size_override("font_size", 18)
	season_label.add_theme_color_override("font_color", Color("#c5e1a5"))
	season_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tv.add_child(season_label)

	var jbox := PanelContainer.new()
	jbox.add_theme_stylebox_override("panel", UiTheme.chip(Color(0, 0, 0, 0.55)))
	jbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jbox.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	jbox.position = Vector2(SIDE_MARGIN, 84)
	root.add_child(jbox)
	job_label = Label.new()
	job_label.add_theme_font_size_override("font_size", 21)
	job_label.add_theme_color_override("font_color", Color("#fff59d"))
	jbox.add_child(job_label)


func _chip(parent: Control, bg: Color) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiTheme.chip(bg))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	p.add_child(h)
	return h


func _icon_coin() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(30, 30)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.draw.connect(func():
		c.draw_circle(Vector2(15, 15), 14, Color("#f9a825"))
		c.draw_circle(Vector2(15, 15), 10, Color("#ffd54f"))
		c.draw_string(ThemeDB.fallback_font, Vector2(8, 23), "₺", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("#e65100")))
	return c


func _need(parent: Control, title: String, col: Color) -> Array:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	parent.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 18)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(l)
	var val := Label.new()
	val.add_theme_font_size_override("font_size", 18)
	top.add_child(val)
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, 16)
	b.max_value = 100
	b.show_percentage = false
	b.add_theme_stylebox_override("fill", UiTheme.bar_fill(col))
	v.add_child(b)
	return [b, val]


func _build_bottom() -> void:
	var left := HBoxContainer.new()
	left.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	left.grow_vertical = Control.GROW_DIRECTION_BEGIN
	left.offset_left = SIDE_MARGIN
	left.offset_bottom = -18
	left.add_theme_constant_override("separation", 12)
	root.add_child(left)
	left.add_child(_colored_button("Çanta", open_bag, Color("#6d4c41")))
	left.add_child(_colored_button("Harita", open_map, Color("#2e7d32")))
	left.add_child(_colored_button("Menü", open_menu, Color("#455a64")))

	action_button = Button.new()
	action_button.custom_minimum_size = Vector2(340, 96)
	action_button.add_theme_font_size_override("font_size", 28)
	action_button.add_theme_stylebox_override("normal", UiTheme.button_box(Color("#fb8c00")))
	action_button.add_theme_stylebox_override("hover", UiTheme.button_box(Color("#ff9800")))
	action_button.add_theme_stylebox_override("pressed", UiTheme.button_box(Color("#e65100")))
	action_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	action_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	action_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	action_button.offset_right = -SIDE_MARGIN
	action_button.offset_bottom = -18
	action_button.pressed.connect(func(): action_pressed.emit())
	root.add_child(action_button)

	# Çiftlik araç çubuğu (sağ, dikey)
	toolbar = VBoxContainer.new()
	toolbar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	toolbar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	toolbar.grow_vertical = Control.GROW_DIRECTION_BOTH
	toolbar.offset_right = -SIDE_MARGIN
	toolbar.offset_top = -40
	toolbar.add_theme_constant_override("separation", 8)
	toolbar.visible = false
	root.add_child(toolbar)
	for t in [["walk", "Yürü", Color("#546e7a")], ["hoe", "Çapa", Color("#8d6e63")], ["seed", "Tohum", Color("#558b2f")],
			["water", "Sula", Color("#0288d1")], ["sickle", "Hasat", Color("#f9a825")]]:
		var b := _colored_button(t[1], func(): _select_tool(t[0]), t[2])
		b.custom_minimum_size = Vector2(150, 62)
		b.add_theme_font_size_override("font_size", 22)
		toolbar.add_child(b)
		tool_buttons[t[0]] = b
	var ex := _colored_button("Genişlet", func(): open_realestate(), Color("#6a1b9a"))
	ex.custom_minimum_size = Vector2(150, 52)
	ex.add_theme_font_size_override("font_size", 20)
	toolbar.add_child(ex)


func set_farm_mode(on: bool) -> void:
	toolbar.visible = on
	_select_tool("walk")


func _select_tool(t: String) -> void:
	if t == "seed" and current_tool == "seed":
		open_seeds()
		return
	current_tool = t
	for k in tool_buttons:
		var b: Button = tool_buttons[k]
		b.modulate = Color(1, 1, 1) if k == t else Color(0.75, 0.75, 0.75)
		b.scale = Vector2.ONE
	if tool_buttons.has(t):
		var sel: Button = tool_buttons[t]
		sel.add_theme_color_override("font_color", Color("#ffeb3b"))
		for k in tool_buttons:
			if k != t:
				tool_buttons[k].remove_theme_color_override("font_color")
	_update_seed_label()
	tool_changed.emit("" if t == "walk" else t)
	if t == "seed" and toolbar.visible:
		show_toast("Tohum: %s · Değiştirmek için Tohum'a tekrar bas" % Database.crops[current_seed]["name"])


func _update_seed_label() -> void:
	if tool_buttons.has("seed"):
		tool_buttons["seed"].text = "Tohum\n%s" % Database.crops[current_seed]["name"]
		tool_buttons["seed"].custom_minimum_size = Vector2(150, 76)


func _colored_button(text: String, cb: Callable, col: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(130, 84)
	b.add_theme_stylebox_override("normal", UiTheme.button_box(col))
	b.add_theme_stylebox_override("hover", UiTheme.button_box(col.lightened(0.1)))
	b.add_theme_stylebox_override("pressed", UiTheme.button_box(col.darkened(0.2)))
	b.pressed.connect(cb)
	return b


func _build_toast() -> void:
	toast_panel = PanelContainer.new()
	toast_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_panel.offset_top = 130
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.add_theme_stylebox_override("panel", UiTheme.chip(Color(0.1, 0.1, 0.1, 0.88)))
	toast_panel.visible = false
	root.add_child(toast_panel)
	toast_label = Label.new()
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	toast_label.custom_minimum_size = Vector2(620, 0)
	toast_panel.add_child(toast_label)


func _build_work_overlay() -> void:
	work_overlay = ColorRect.new()
	(work_overlay as ColorRect).color = Color(0, 0, 0, 0.3)
	work_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	work_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	work_overlay.visible = false
	root.add_child(work_overlay)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	work_overlay.add_child(c)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(620, 0)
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
	work_bar.add_theme_stylebox_override("fill", UiTheme.bar_fill(Color("#66bb6a")))
	v.add_child(work_bar)


func _button(text: String, cb: Callable, min_size: Vector2 = Vector2(0, 70)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.pressed.connect(cb)
	return b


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
	level_label.text = "Seviye %d" % s.level
	var cur := Farming.next_level_xp(Database, s.level - 1)
	var nxt := Farming.next_level_xp(Database, s.level)
	xp_bar.max_value = maxi(1, nxt - cur)
	xp_bar.value = clampi(s.xp - cur, 0, nxt - cur)
	time_label.text = s.clock_text()
	season_label.text = "Gün %d · %s" % [s.day, Database.season_name(s.day)]
	hunger_bar.value = s.hunger
	energy_bar.value = s.energy
	hunger_val.text = "%d" % roundi(s.hunger)
	energy_val.text = "%d" % roundi(s.energy)
	hunger_bar.modulate = Color(1, 0.5, 0.5) if s.hunger < 20 else Color.WHITE
	energy_bar.modulate = Color(1, 0.5, 0.5) if s.energy < 20 else Color.WHITE
	var here := Database.location_name(s.location)
	if s.active_job != "":
		var job: Dictionary = Database.jobs[s.active_job]
		var farm_id := str(job["farm"])
		if s.location == farm_id:
			job_label.text = "%s  ·  İş: %s (sarı alana git, Çalış'a bas)" % [here, job["name"]]
		else:
			job_label.text = "%s  ·  İş: %s → Harita'dan %s" % [here, job["name"], Database.location_name(farm_id)]
	else:
		job_label.text = "%s  ·  Aktif iş yok, İş Panosu'na bak" % here
	work_overlay.visible = s.is_working()
	if s.is_working():
		var job2: Dictionary = Database.jobs[s.work["job_id"]]
		var total := float(s.work["total"])
		work_bar.value = (total - float(s.work["remaining"])) / total * 100.0
		work_label.text = "%s yapılıyor...   Kazanç: %d TL" % [job2["name"], int(s.work["pay"])]


func set_action(text: String) -> void:
	action_button.text = text
	action_button.visible = text != ""


func show_toast(text: String, ok: bool = true) -> void:
	toast_label.text = text
	toast_label.add_theme_color_override("font_color", Color.WHITE if ok else Color("#ff8a80"))
	toast_panel.visible = true
	toast_time = 2.8


# ---------- Panel altyapısı ----------

func open_modal(title: String, reopen: Callable = Callable(), columns: int = 2) -> Container:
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
	p.custom_minimum_size = Vector2(1000, 0)
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := _label(title, 30, Color("#ffd54f"))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var close := _button("Kapat", close_modal, Vector2(150, 60))
	close.add_theme_stylebox_override("normal", UiTheme.button_box(Color("#c62828")))
	head.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 500)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var content: Container
	if columns > 1:
		var g := GridContainer.new()
		g.columns = columns
		g.add_theme_constant_override("h_separation", 12)
		g.add_theme_constant_override("v_separation", 12)
		content = g
	else:
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 12)
		content = vb
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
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
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	return v


func _do(result: Dictionary) -> void:
	GameState.apply(result)
	if _reopen.is_valid():
		_reopen.call()


# ---------- Paneller ----------

func open_jobs() -> void:
	var s := GameState.player
	var c := open_modal("İş Panosu  ·  Her iş günde bir kez", open_jobs)
	for id in Database.jobs:
		var job: Dictionary = Database.jobs[id]
		var card := _card(c)
		card.add_child(_label(str(job["name"]), 27, Color.WHITE))
		card.add_child(_label(Database.location_name(job["farm"]), 20, Color("#b0bec5")))
		card.add_child(_label("%d TL  ·  %s  ·  Enerji %d  ·  %02d-%02d" % [
			int(job["pay"]), _duration(int(job["minutes"])), int(job["energy"]),
			int(job["start_hour"]), int(job["end_hour"])], 20, Color("#c5e1a5")))
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 60)
		if id in s.jobs_done_today:
			b.text = "Bugün yapıldı"
			b.disabled = true
		elif s.active_job == id:
			b.text = "Vazgeç"
			b.add_theme_stylebox_override("normal", UiTheme.button_box(Color("#c62828")))
			b.pressed.connect(func(): _do(Actions.cancel_job(GameState.player)))
		elif s.active_job != "":
			b.text = "Önce mevcut işi bitir"
			b.disabled = true
		else:
			b.text = "Kabul et"
			b.pressed.connect(func(): _do(Actions.accept_job(GameState.player, Database, id)))
		card.add_child(b)


func open_map() -> void:
	var s := GameState.player
	var c := open_modal("Harita  ·  Şu an: %s" % Database.location_name(s.location), open_map)
	var dests: Array = ["town"]
	dests.append_array(s.farms.keys())
	dests.append_array(Database.farms.keys())
	for id in dests:
		var card := _card(c)
		var title := Database.location_name(id)
		var info := "Pazar, iş ilanları, konaklama"
		if Database.lands.has(id):
			info = ("Kira: Gün %d sonuna kadar" % int(s.farms[id]["rent_until"])) if Farming.rent_active(s, id) else "Kira süresi doldu, Emlakçı'dan yenile"
		elif id != "town":
			info = "Sahibi: %s" % Database.farms[id]["owner"]
		var job_here: bool = s.active_job != "" and str(Database.jobs[s.active_job]["farm"]) == id
		var cat_here := ""
		for cat in s.cat_homes:
			if s.cat_homes[cat] == id:
				cat_here = "  ·  %s burada yaşıyor" % Database.pets[cat]["name"]
		card.add_child(_label(title, 26, Color("#fff59d") if job_here else Color.WHITE))
		card.add_child(_label(info + cat_here, 19, Color("#b0bec5")))
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 58)
		if id == s.location:
			b.text = "Buradasın"
			b.disabled = true
		elif Database.lands.has(id) and not Farming.rent_active(s, id):
			b.text = "Kira gerekli"
			b.disabled = true
		else:
			var mins := Actions.travel_minutes(Database, s.location, id)
			b.text = ("Git (%d dk)" % mins) + ("  ·  İŞİN BURADA" if job_here else "")
			if job_here:
				b.add_theme_stylebox_override("normal", UiTheme.button_box(Color("#fb8c00")))
			b.pressed.connect(func():
				close_modal()
				travel_requested.emit(id))
		card.add_child(b)


func open_seeds() -> void:
	var s := GameState.player
	var c := open_modal("Tohum Seç", open_seeds)
	var season := Simulation.season_index(s.day, int(Database.economy.get("days_per_season", 10)))
	for id in Database.crops:
		var cr: Dictionary = Database.crops[id]
		var card := _card(c)
		var item: Dictionary = Database.items.get(id, {})
		card.add_child(_label("%s  ·  Tohum %d TL" % [cr["name"], int(cr["seed_price"])], 25, Color.WHITE))
		var seasons_txt := []
		for x in cr.get("seasons", []):
			seasons_txt.append(str(Database.economy["seasons"][int(x)]))
		card.add_child(_label("Büyüme %s (sulanırsa)  ·  Hasat %d adet  ·  Satış %d TL  ·  +%d XP\nMevsim: %s" % [
			_duration(int(cr["grow_minutes"])), int(cr["yield"]), int(item.get("sell", 0)), int(cr["xp"]), ", ".join(seasons_txt)], 19, Color("#c5e1a5")))
		var why := Farming.crop_available(s, Database, id)
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 56)
		if why != "":
			b.text = why
			b.disabled = true
		else:
			b.text = "Seçili" if id == current_seed else "Seç"
			b.pressed.connect(func():
				current_seed = id
				close_modal()
				_select_tool("seed"))
		card.add_child(b)


func open_realestate() -> void:
	var s := GameState.player
	var c := open_modal("Emlakçı  ·  Kiralık Araziler", open_realestate, 1)
	for id in Database.lands:
		var l: Dictionary = Database.lands[id]
		var card := _card(c)
		var sz := int(s.farms[id]["area"]) if s.farms.has(id) else int(l["start_area"])
		card.add_child(_label("%s  ·  Ekilebilir alan %dx%d" % [l["name"], sz, sz], 26, Color.WHITE))
		var status := "Kiralanmadı"
		if s.farms.has(id):
			status = ("Senin · Kira: Gün %d sonuna kadar" % int(s.farms[id]["rent_until"])) if Farming.rent_active(s, id) else "Kira süresi doldu (ürünlerin duruyor)"
		card.add_child(_label(status, 20, Color("#c5e1a5")))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)
		var verb := "Uzat" if s.farms.has(id) else "Kirala"
		var b1 := _button("1 gün %s (%d TL)" % [verb, int(l["rent_daily"])], func(): _do(Farming.rent(GameState.player, Database, id, false)))
		var b2 := _button("1 hafta %s (%d TL)" % [verb, int(l["rent_weekly"])], func(): _do(Farming.rent(GameState.player, Database, id, true)))
		b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b1)
		row.add_child(b2)
		if s.farms.has(id):
			var e := Farming.next_expansion(s, Database, id)
			if e.is_empty():
				card.add_child(_label("Arazi en büyük boyutunda.", 20, Color("#b0bec5")))
			else:
				var be := _button("Genişlet → %dx%d  (%d TL, Seviye %d)" % [int(e["area"]), int(e["area"]), int(e["cost"]), int(e["level"])],
					func(): _do(Farming.expand(GameState.player, Database, id)))
				be.add_theme_stylebox_override("normal", UiTheme.button_box(Color("#6a1b9a")))
				be.disabled = s.level < int(e["level"]) or s.money < int(e["cost"])
				card.add_child(be)
	c.add_child(_label("Kira bitince çiftliğe giremezsin ama ekinlerin kaybolmaz; kirayı yenileyince devam edersin.", 20, Color("#b0bec5")))


func open_sell() -> void:
	var s := GameState.player
	var c := open_modal("Ürün Sat  ·  Ambar %d/%d" % [Farming.barn_used(s, Database), Farming.barn_capacity(Database)], open_sell)
	var any := false
	for id in s.inventory:
		var item: Dictionary = Database.items.get(id, {})
		if not item.has("sell"):
			continue
		any = true
		var card := _card(c)
		var row := HBoxContainer.new()
		card.add_child(row)
		var n := s.item_count(id)
		var info := _label("%s × %d\nTanesi %d TL" % [item["name"], n, int(item["sell"])], 22)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		row.add_child(_button("1 sat", func(): _do(Actions.sell(GameState.player, Database, id, 1)), Vector2(110, 64)))
		row.add_child(_button("Hepsi (%d TL)" % (n * int(item["sell"])), func(): _do(Actions.sell(GameState.player, Database, id, GameState.player.item_count(id))), Vector2(190, 64)))
	if not any:
		c.add_child(_label("Satacak ürünün yok. Çiftliğinde hasat yap.", 24, Color("#cfd8dc")))


func open_market() -> void:
	var s := GameState.player
	var c := open_modal("Köy Marketi  ·  Paran: %d TL" % s.money, open_market)
	var sellb := _button("Ürün sat  (Ambar %d/%d)" % [Farming.barn_used(s, Database), Farming.barn_capacity(Database)], open_sell, Vector2(0, 70))
	sellb.add_theme_stylebox_override("normal", UiTheme.button_box(Color("#f9a825")))
	c.add_child(sellb)
	c.add_child(_label("", 4))
	for id in Database.items:
		var item: Dictionary = Database.items[id]
		var card := _card(c)
		var row := HBoxContainer.new()
		card.add_child(row)
		var info := _label("%s  ·  %d TL\nTokluk +%d%s  ·  Çantada: %d" % [
			item["name"], int(item["price"]), int(item["hunger"]),
			("  ·  Enerji +%d" % int(item["energy"])) if int(item.get("energy", 0)) > 0 else "",
			s.item_count(id)], 22)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var b := _button("Al", func(): _do(Actions.buy(GameState.player, Database, id)), Vector2(110, 64))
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
			row.add_child(_button("Ye", func(): _do(Actions.eat(GameState.player, Database, id)), Vector2(110, 64)))


func open_menu() -> void:
	var s := GameState.player
	var c := open_modal("Menü", open_menu, 1)
	c.add_child(_label("Sürüm: v%s   ·   Toplam kazanç: %d TL   ·   Gün: %d" % [UpdateChecker.current_version(), s.total_earned, s.day], 24))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	c.add_child(row)
	var upd := _button("Güncellemeleri kontrol et", func():
		show_toast("Kontrol ediliyor...")
		UpdateChecker.check())
	upd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(upd)
	var ng := _button("Yeni oyun" if not _new_game_armed else "Emin misin? Tekrar bas", func():
		if _new_game_armed:
			close_modal()
			GameState.new_game()
			show_toast("Yeni oyun başladı.")
		else:
			_new_game_armed = true
			open_menu())
	ng.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ng.add_theme_stylebox_override("normal", UiTheme.button_box(Color("#c62828")))
	row.add_child(ng)
	c.add_child(_label("Nasıl oynanır:\n• Haritaya dokun, karakter oraya yürür.\n• İş Panosu'ndan iş al, Harita'dan o çiftliğe git, sarı alanda Çalış'a bas.\n• Tokluk düşerse enerji hızlı biter: marketten yiyecek al ya da Aşevi'ne git.\n• Gece pansiyonda (40 TL) ya da bankta (ücretsiz) uyu.", 22, Color("#cfd8dc")))


func show_update(version: String, url: String, notes: String) -> void:
	var c := open_modal("Yeni sürüm var!", Callable(), 1)
	c.add_child(_label("v%s yayınlandı. Şu an: v%s" % [version, UpdateChecker.current_version()], 26))
	if notes.strip_edges() != "":
		c.add_child(_label(notes.left(500), 22, Color("#cfd8dc")))
	c.add_child(_label("Yükle'ye bas, APK inince açıp kur. Kayıtların silinmez.", 22, Color("#c5e1a5")))
	var b := _button("Yükle", func(): OS.shell_open(url), Vector2(0, 90))
	b.add_theme_stylebox_override("normal", UiTheme.button_box(Color("#fb8c00")))
	c.add_child(b)


func _duration(m: int) -> String:
	if m % 60 == 0:
		return "%d saat" % floori(m / 60.0)
	return "%d sa %d dk" % [floori(m / 60.0), m % 60]
