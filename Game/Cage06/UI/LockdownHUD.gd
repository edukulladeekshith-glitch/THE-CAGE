class_name LockdownHUD
extends CanvasLayer

signal retry_requested()
signal graphics_preset_requested(preset_name: String)

var header_panel: PanelContainer
var objective_label: Label
var next_step_label: Label
var stats_label: Label
var inv_panel: PanelContainer
var inv_fuse_lbl: Label
var inv_card_lbl: Label
var prompt_label: Label
var notice_panel: PanelContainer
var notice_title: Label
var notice_body: Label
var suspicion_box: PanelContainer
var suspicion_bar: ProgressBar
var hiding_banner: Label
var doc_panel: PanelContainer
var doc_title: Label
var doc_body: Label
var death_panel: PanelContainer
var gfx_panel: PanelContainer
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


func _style(border_col: Color, bg_col: Color = Color(0.05, 0.07, 0.10, 0.86)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new(); sb.bg_color = bg_col; sb.border_color = border_col
	sb.set_border_width_all(2); sb.set_corner_radius_all(8)
	sb.content_margin_left = 14; sb.content_margin_right = 14; sb.content_margin_top = 10; sb.content_margin_bottom = 10
	return sb


func _build_ui() -> void:
	header_panel = PanelContainer.new(); header_panel.position = Vector2(18, 16); header_panel.custom_minimum_size = Vector2(430, 0)
	header_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; header_panel.add_theme_stylebox_override("panel", _style(Color(0.86, 0.28, 0.22, 0.84))); add_child(header_panel)
	var hb := VBoxContainer.new(); hb.add_theme_constant_override("separation", 4); header_panel.add_child(hb)
	var ep := Label.new(); ep.text = "CAGE 06 // THE LOCKDOWN"; ep.add_theme_font_size_override("font_size", 12); ep.add_theme_color_override("font_color", Color(0.95, 0.45, 0.36)); hb.add_child(ep)
	objective_label = Label.new(); objective_label.text = "OBJECTIVE: Escape Lockdown"; objective_label.add_theme_font_size_override("font_size", 16); hb.add_child(objective_label)
	next_step_label = Label.new(); next_step_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; next_step_label.add_theme_font_size_override("font_size", 13); next_step_label.add_theme_color_override("font_color", Color(0.98, 0.80, 0.36)); hb.add_child(next_step_label)
	stats_label = Label.new(); stats_label.add_theme_font_size_override("font_size", 12); stats_label.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92)); hb.add_child(stats_label)

	# Bottom-left Inventory Bar (Empty / Fuse / Security Access Card)
	inv_panel = PanelContainer.new(); inv_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	inv_panel.offset_left = 18; inv_panel.offset_right = 360; inv_panel.offset_top = -86; inv_panel.offset_bottom = -16
	inv_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; inv_panel.add_theme_stylebox_override("panel", _style(Color(0.32, 0.78, 0.96, 0.82))); add_child(inv_panel)
	var iv := VBoxContainer.new(); iv.add_theme_constant_override("separation", 3); inv_panel.add_child(iv)
	var it := Label.new(); it.text = "INVENTORY"; it.add_theme_font_size_override("font_size", 11); it.add_theme_color_override("font_color", Color(0.55, 0.86, 1.0)); iv.add_child(it)
	inv_fuse_lbl = Label.new(); inv_fuse_lbl.text = "SLOT 1: [ EMPTY — FUSE ]"; inv_fuse_lbl.add_theme_font_size_override("font_size", 13); iv.add_child(inv_fuse_lbl)
	inv_card_lbl = Label.new(); inv_card_lbl.text = "SLOT 2: [ EMPTY — ACCESS CARD ]"; inv_card_lbl.add_theme_font_size_override("font_size", 13); iv.add_child(inv_card_lbl)

	notice_panel = PanelContainer.new(); notice_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	notice_panel.offset_left = 485; notice_panel.offset_right = -210; notice_panel.offset_top = 16; notice_panel.offset_bottom = 96
	notice_panel.visible = false; notice_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE; notice_panel.add_theme_stylebox_override("panel", _style(Color(0.98, 0.72, 0.28, 0.88))); add_child(notice_panel)
	var nb := VBoxContainer.new(); notice_panel.add_child(nb)
	notice_title = Label.new(); notice_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; notice_title.add_theme_font_size_override("font_size", 15); notice_title.add_theme_color_override("font_color", Color(0.98, 0.78, 0.32)); nb.add_child(notice_title)
	notice_body = Label.new(); notice_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; notice_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; notice_body.add_theme_font_size_override("font_size", 13); nb.add_child(notice_body)

	reticle = ColorRect.new(); reticle.set_anchors_preset(Control.PRESET_CENTER); reticle.offset_left = -2; reticle.offset_top = -2; reticle.offset_right = 2; reticle.offset_bottom = 2
	reticle.color = Color(1, 1, 1, 0.72); reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(reticle)

	prompt_label = Label.new(); prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); prompt_label.offset_left = -260; prompt_label.offset_right = 260; prompt_label.offset_top = -110; prompt_label.offset_bottom = -72
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; prompt_label.add_theme_font_size_override("font_size", 18); prompt_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.44))
	prompt_label.add_theme_constant_override("outline_size", 5); prompt_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.95))
	prompt_label.visible = false; prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(prompt_label)

	suspicion_box = PanelContainer.new(); suspicion_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	suspicion_box.offset_left = -190; suspicion_box.offset_right = 190; suspicion_box.offset_top = 110; suspicion_box.offset_bottom = 172
	suspicion_box.visible = false; suspicion_box.mouse_filter = Control.MOUSE_FILTER_IGNORE; suspicion_box.add_theme_stylebox_override("panel", _style(Color(0.95, 0.34, 0.24, 0.90))); add_child(suspicion_box)
	var sbv := VBoxContainer.new(); suspicion_box.add_child(sbv)
	hiding_banner = Label.new(); hiding_banner.text = "HIDING IN LOCKER — [E] EXIT"; hiding_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; sbv.add_child(hiding_banner)
	suspicion_bar = ProgressBar.new(); suspicion_bar.min_value = 0; suspicion_bar.max_value = 100; suspicion_bar.custom_minimum_size = Vector2(320, 14); sbv.add_child(suspicion_bar)

	doc_panel = PanelContainer.new(); doc_panel.set_anchors_preset(Control.PRESET_CENTER)
	doc_panel.offset_left = -280; doc_panel.offset_right = 280; doc_panel.offset_top = -170; doc_panel.offset_bottom = 170
	doc_panel.visible = false; doc_panel.add_theme_stylebox_override("panel", _style(Color(0.42, 0.84, 1.0, 0.94))); add_child(doc_panel)
	var dv := VBoxContainer.new(); dv.add_theme_constant_override("separation", 10); doc_panel.add_child(dv)
	doc_title = Label.new(); doc_title.add_theme_font_size_override("font_size", 18); doc_title.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0)); dv.add_child(doc_title)
	doc_body = Label.new(); doc_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; doc_body.custom_minimum_size = Vector2(500, 190); doc_body.add_theme_font_size_override("font_size", 15); dv.add_child(doc_body)
	var dcls := Button.new(); dcls.text = "CLOSE [E / ESC]"; dcls.custom_minimum_size = Vector2(180, 40); dcls.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; dcls.focus_mode = Control.FOCUS_NONE
	dcls.pressed.connect(close_doc); dv.add_child(dcls)

	death_panel = PanelContainer.new(); death_panel.set_anchors_preset(Control.PRESET_CENTER)
	death_panel.offset_left = -220; death_panel.offset_right = 220; death_panel.offset_top = -120; death_panel.offset_bottom = 120
	death_panel.visible = false; death_panel.add_theme_stylebox_override("panel", _style(Color(0.96, 0.22, 0.22, 0.95), Color(0.06, 0.03, 0.04, 0.96))); add_child(death_panel)
	var dtv := VBoxContainer.new(); dtv.add_theme_constant_override("separation", 12); death_panel.add_child(dtv)
	var dti := Label.new(); dti.text = "CONTAINMENT BREACH — YOU DIED"; dti.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; dti.add_theme_font_size_override("font_size", 20); dti.add_theme_color_override("font_color", Color(1.0, 0.30, 0.28)); dtv.add_child(dti)
	var dsb := Label.new(); dsb.text = "The escaped creature caught you. Retry from your last checkpoint."; dsb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; dsb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; dtv.add_child(dsb)
	var rbtn := Button.new(); rbtn.text = "RETRY CHECKPOINT"; rbtn.custom_minimum_size = Vector2(200, 44); rbtn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; rbtn.focus_mode = Control.FOCUS_NONE
	rbtn.pressed.connect(func() -> void: retry_requested.emit()); dtv.add_child(rbtn)

	gfx_panel = PanelContainer.new(); gfx_panel.set_anchors_preset(Control.PRESET_CENTER)
	gfx_panel.offset_left = -200; gfx_panel.offset_right = 200; gfx_panel.offset_top = -120; gfx_panel.offset_bottom = 120
	gfx_panel.visible = false; gfx_panel.add_theme_stylebox_override("panel", _style(Color(0.32, 0.78, 0.96, 0.92))); add_child(gfx_panel)
	var gv := VBoxContainer.new(); gv.add_theme_constant_override("separation", 8); gfx_panel.add_child(gv)
	var gt := Label.new(); gt.text = "GRAPHICS PRESET [F10]"; gt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; gv.add_child(gt)
	for pname in ["LOW", "MEDIUM", "HIGH"]:
		var gb := Button.new(); gb.text = "PRESET: " + pname; gb.focus_mode = Control.FOCUS_NONE
		gb.pressed.connect(func() -> void: graphics_preset_requested.emit(pname); gfx_panel.visible = false); gv.add_child(gb)


func show_notice(t: String, b: String, dur: float = 3.5) -> void:
	notice_title.text = t; notice_body.text = b; notice_panel.visible = true; _notice_timer = dur


func set_prompt(txt: String) -> void:
	prompt_label.visible = not txt.is_empty()
	if not txt.is_empty(): prompt_label.text = txt


func update_inventory(inv: LockdownInventory) -> void:
	if inv.has_fuse:
		inv_fuse_lbl.text = "SLOT 1: [ HIGH-VOLTAGE FUSE ]"
		inv_fuse_lbl.add_theme_color_override("font_color", Color(0.98, 0.82, 0.28))
	elif inv.fuse_used:
		inv_fuse_lbl.text = "SLOT 1: [ FUSE INSTALLED ]"
		inv_fuse_lbl.add_theme_color_override("font_color", Color(0.45, 0.94, 0.62))
	else:
		inv_fuse_lbl.text = "SLOT 1: [ EMPTY — FUSE ]"
		inv_fuse_lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.75))

	if inv.has_card and not inv.card_used:
		inv_card_lbl.text = "SLOT 2: [ SECURITY ACCESS CARD ]"
		inv_card_lbl.add_theme_color_override("font_color", Color(0.32, 0.92, 1.0))
	elif inv.card_used:
		inv_card_lbl.text = "SLOT 2: [ CARD SWIPED ]"
		inv_card_lbl.add_theme_color_override("font_color", Color(0.45, 0.94, 0.62))
	else:
		inv_card_lbl.text = "SLOT 2: [ EMPTY — ACCESS CARD ]"
		inv_card_lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.75))


func update_objective(obj: String, nxt: String, power_count: int, clue_used: bool) -> void:
	objective_label.text = "OBJECTIVE: " + obj
	next_step_label.text = "NEXT: " + nxt
	stats_label.text = "POWER %d/3  ·  REWARD: %d COINS  ·  [H] CLUES  ·  [F10] GFX" % [power_count, 150 if clue_used else 300]


func update_hiding(is_hiding: bool, suspicion: float) -> void:
	suspicion_box.visible = is_hiding
	suspicion_bar.value = suspicion * 100.0
	hiding_banner.text = "UNSAFE! CREATURE SUSPECTS LOCKER — EXIT [E]" if suspicion >= 0.72 else "HIDING IN LOCKER — [E] EXIT"


func open_doc(t: String, b: String) -> void:
	doc_title.text = t; doc_body.text = b; doc_panel.visible = true; Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_doc() -> void:
	doc_panel.visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)
