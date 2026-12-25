class_name CopyHUD
extends CanvasLayer

signal graphics_preset_requested(preset_name: String)
signal retry_requested()
signal log_closed()

var header_panel: PanelContainer
var objective_label: Label
var next_step_label: Label
var stats_label: Label
var prompt_label: Label
var notice_panel: PanelContainer
var notice_title: Label
var notice_body: Label
var hiding_banner: Label
var record_panel: PanelContainer
var record_title: Label
var record_body: Label
var log_panel: PanelContainer
var _log_buttons: Dictionary = {}
var _log_body: Label
var gfx_panel: PanelContainer
var caught_panel: PanelContainer
var reticle: ColorRect

var _notice_timer: float = 0.0


func _ready() -> void:
	layer = 10
	_build_ui()


func _process(delta: float) -> void:
	if _notice_timer > 0.0:
		_notice_timer -= delta
		if _notice_timer <= 0.0 and notice_panel:
			notice_panel.visible = false


func _styled_panel(border_col: Color, bg_col: Color = Color(0.05, 0.08, 0.12, 0.88)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


func _build_ui() -> void:
	header_panel = PanelContainer.new()
	header_panel.position = Vector2(18, 16)
	header_panel.custom_minimum_size = Vector2(400, 0)
	header_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_panel.add_theme_stylebox_override("panel", _styled_panel(Color(0.32, 0.84, 0.96, 0.84)))
	add_child(header_panel)

	var hbox := VBoxContainer.new()
	hbox.add_theme_constant_override("separation", 4)
	header_panel.add_child(hbox)

	var ep := Label.new()
	ep.text = "CAGE 07 // THE COPY"
	ep.add_theme_font_size_override("font_size", 12)
	ep.add_theme_color_override("font_color", Color(0.45, 0.90, 1.0))
	hbox.add_child(ep)

	objective_label = Label.new()
	objective_label.text = "OBJECTIVE: Recover 3 Experiment Records (0/3)"
	objective_label.add_theme_font_size_override("font_size", 16)
	objective_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	hbox.add_child(objective_label)

	next_step_label = Label.new()
	next_step_label.text = "NEXT: Search East Lab, NW Archive, and NE Duplication Chamber."
	next_step_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	next_step_label.add_theme_font_size_override("font_size", 13)
	next_step_label.add_theme_color_override("font_color", Color(0.98, 0.82, 0.36))
	hbox.add_child(next_step_label)

	stats_label = Label.new()
	stats_label.text = "RECORDS 0/3  ·  SHUTDOWN: PENDING  ·  REWARD: 400 COINS  ·  [H] CLUES  ·  [J] LOG"
	stats_label.add_theme_font_size_override("font_size", 12)
	stats_label.add_theme_color_override("font_color", Color(0.76, 0.86, 0.94))
	hbox.add_child(stats_label)

	notice_panel = PanelContainer.new()
	notice_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	notice_panel.offset_left = 540
	notice_panel.offset_right = -200
	notice_panel.offset_top = 16
	notice_panel.offset_bottom = 96
	notice_panel.visible = false
	notice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notice_panel.add_theme_stylebox_override("panel", _styled_panel(Color(0.36, 0.88, 1.0, 0.88)))
	add_child(notice_panel)
	var nb := VBoxContainer.new()
	notice_panel.add_child(nb)
	notice_title = Label.new()
	notice_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_title.add_theme_font_size_override("font_size", 15)
	notice_title.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0))
	nb.add_child(notice_title)
	notice_body = Label.new()
	notice_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice_body.add_theme_font_size_override("font_size", 13)
	nb.add_child(notice_body)

	reticle = ColorRect.new()
	reticle.set_anchors_preset(Control.PRESET_CENTER)
	reticle.offset_left = -2; reticle.offset_top = -2; reticle.offset_right = 2; reticle.offset_bottom = 2
	reticle.color = Color(1.0, 1.0, 1.0, 0.72)
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(reticle)

	prompt_label = Label.new()
	prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_label.offset_left = -260; prompt_label.offset_right = 260; prompt_label.offset_top = -110; prompt_label.offset_bottom = -72
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 18)
	prompt_label.add_theme_color_override("font_color", Color(0.45, 0.94, 1.0))
	prompt_label.add_theme_constant_override("outline_size", 5)
	prompt_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.95))
	prompt_label.visible = false
	prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prompt_label)

	hiding_banner = Label.new()
	hiding_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hiding_banner.offset_left = -190; hiding_banner.offset_right = 190; hiding_banner.offset_top = 112; hiding_banner.offset_bottom = 144
	hiding_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hiding_banner.text = "HIDING IN LOCKER — [E] EXIT"
	hiding_banner.visible = false
	hiding_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hiding_banner)

	record_panel = PanelContainer.new()
	record_panel.set_anchors_preset(Control.PRESET_CENTER)
	record_panel.offset_left = -310; record_panel.offset_right = 310; record_panel.offset_top = -205; record_panel.offset_bottom = 205
	record_panel.visible = false
	record_panel.add_theme_stylebox_override("panel", _styled_panel(Color(0.38, 0.88, 1.0, 0.95), Color(0.05, 0.08, 0.12, 0.96)))
	add_child(record_panel)
	var rv := VBoxContainer.new(); rv.add_theme_constant_override("separation", 10); record_panel.add_child(rv)
	record_title = Label.new()
	record_title.add_theme_font_size_override("font_size", 20)
	record_title.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0))
	rv.add_child(record_title)
	record_body = Label.new()
	record_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	record_body.custom_minimum_size = Vector2(560, 230)
	record_body.add_theme_font_size_override("font_size", 15)
	rv.add_child(record_body)
	var rclose := Button.new()
	rclose.text = "CLOSE RECORD [E / ESC]"
	rclose.custom_minimum_size = Vector2(210, 40)
	rclose.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rclose.focus_mode = Control.FOCUS_NONE
	rclose.pressed.connect(close_record)
	rv.add_child(rclose)

	gfx_panel = PanelContainer.new()
	gfx_panel.set_anchors_preset(Control.PRESET_CENTER)
	gfx_panel.offset_left = -200; gfx_panel.offset_right = 200; gfx_panel.offset_top = -120; gfx_panel.offset_bottom = 120
	gfx_panel.visible = false
	gfx_panel.add_theme_stylebox_override("panel", _styled_panel(Color(0.32, 0.78, 0.96, 0.92)))
	add_child(gfx_panel)
	var gv := VBoxContainer.new(); gv.add_theme_constant_override("separation", 8); gfx_panel.add_child(gv)
	var gt := Label.new(); gt.text = "GRAPHICS PRESET [F10]"; gt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; gv.add_child(gt)
	for pname in ["LOW", "MEDIUM", "HIGH"]:
		var gb := Button.new(); gb.text = "PRESET: " + pname; gb.focus_mode = Control.FOCUS_NONE
		gb.pressed.connect(func() -> void: graphics_preset_requested.emit(pname); gfx_panel.visible = false)
		gv.add_child(gb)

	caught_panel = PanelContainer.new()
	caught_panel.set_anchors_preset(Control.PRESET_CENTER)
	caught_panel.offset_left = -250; caught_panel.offset_right = 250; caught_panel.offset_top = -125; caught_panel.offset_bottom = 125
	caught_panel.visible = false
	caught_panel.add_theme_stylebox_override("panel", _styled_panel(Color(0.96, 0.28, 0.28, 0.96), Color(0.05, 0.06, 0.09, 0.96)))
	add_child(caught_panel)
	var cv := VBoxContainer.new(); cv.add_theme_constant_override("separation", 12); caught_panel.add_child(cv)
	var ct := Label.new(); ct.text = "IDENTITY OVERRIDDEN"; ct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ct.add_theme_font_size_override("font_size", 22); ct.add_theme_color_override("font_color", Color(0.98, 0.34, 0.34)); cv.add_child(ct)
	var cb := Label.new(); cb.text = "Your copy reached you first.\nOnly one of you can leave this sector."; cb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; cv.add_child(cb)
	var rbtn := Button.new(); rbtn.text = "RETRY FROM CHECKPOINT"; rbtn.custom_minimum_size = Vector2(220, 42)
	rbtn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; rbtn.focus_mode = Control.FOCUS_NONE
	rbtn.pressed.connect(func() -> void: retry_requested.emit())
	cv.add_child(rbtn)

	log_panel = PanelContainer.new()
	log_panel.set_anchors_preset(Control.PRESET_CENTER)
	log_panel.offset_left = -310; log_panel.offset_right = 310; log_panel.offset_top = -205; log_panel.offset_bottom = 205
	log_panel.visible = false
	log_panel.add_theme_stylebox_override("panel", _styled_panel(Color(0.38, 0.88, 1.0, 0.95), Color(0.05, 0.08, 0.12, 0.96)))
	add_child(log_panel)
	var lv := VBoxContainer.new(); lv.add_theme_constant_override("separation", 10); log_panel.add_child(lv)
	var lt := Label.new(); lt.text = "EXPERIMENT RECORDS LOG [J]"; lt.add_theme_font_size_override("font_size", 20); lt.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0)); lv.add_child(lt)
	var lrow := HBoxContainer.new(); lrow.add_theme_constant_override("separation", 8); lv.add_child(lrow)
	for rid in ["record_1", "record_2", "record_3"]:
		var lb := Button.new(); lb.text = rid.to_upper().replace("_", " "); lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lb.custom_minimum_size = Vector2(0, 38); lb.focus_mode = Control.FOCUS_NONE
		lrow.add_child(lb); _log_buttons[rid] = lb
	_log_body = Label.new(); _log_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _log_body.custom_minimum_size = Vector2(560, 200); _log_body.add_theme_font_size_override("font_size", 15)
	_log_body.text = "Select a collected Experiment Record above to review."
	lv.add_child(_log_body)
	var lcls := Button.new(); lcls.text = "CLOSE LOG [J / ESC]"; lcls.custom_minimum_size = Vector2(200, 40); lcls.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; lcls.focus_mode = Control.FOCUS_NONE
	lcls.pressed.connect(func() -> void: log_panel.visible = false; log_closed.emit())
	lv.add_child(lcls)


func show_notice(t: String, b: String, dur: float = 3.5) -> void:
	notice_title.text = t
	notice_body.text = b
	notice_panel.visible = true
	_notice_timer = dur


func set_prompt(txt: String) -> void:
	if txt.is_empty():
		prompt_label.visible = false
	else:
		prompt_label.text = txt
		prompt_label.visible = true


func update_objective(obj: String, nxt: String, rec_count: int, shutdown_done: bool, clue_used: bool) -> void:
	objective_label.text = "OBJECTIVE: " + obj
	next_step_label.text = "NEXT: " + nxt
	var sd_txt := "ACTIVE" if shutdown_done else "PENDING"
	var rew := 200 if clue_used else 400
	stats_label.text = "RECORDS %d/3 · SHUTDOWN: %s · %d COINS · [H] CLUE · [J] LOG" % [rec_count, sd_txt, rew]


func open_record(t: String, b: String) -> void:
	record_title.text = t
	record_body.text = b
	record_panel.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_record() -> void:
	record_panel.visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)


func open_record_log(collected: Dictionary, entries: Dictionary) -> void:
	for rid in ["record_1", "record_2", "record_3"]:
		var b: Button = _log_buttons.get(rid) as Button
		if not b: continue
		var ok := bool(collected.get(rid, false))
		b.disabled = not ok
		b.text = ("%s" % rid.to_upper().replace("_", " ")) if ok else "[LOCKED]"
		for c in b.pressed.get_connections():
			b.pressed.disconnect(c["callable"])
		if ok:
			var info: Dictionary = entries.get(rid, {}) as Dictionary
			b.pressed.connect(func() -> void: _log_body.text = "%s\n\n%s" % [str(info.get("title", "")), str(info.get("body", ""))])
	_log_body.text = "Select a collected Experiment Record above to review."
	log_panel.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
