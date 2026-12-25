class_name Subject006Reveal
extends CanvasLayer

signal reveal_completed()

const PROTAGONIST_GLB := preload("res://Assets/Models/Protagonist/survivor_protagonist.glb")

var _continue_btn: Button
var _portrait_vp: SubViewport


func _ready() -> void:
	layer = 22
	visible = false
	_build_ui()


func _build_ui() -> void:
	var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_STOP; add_child(root)
	var bg := ColorRect.new(); bg.set_anchors_preset(Control.PRESET_FULL_RECT); bg.color = Color(0.02, 0.03, 0.05, 0.96); root.add_child(bg)

	var card := PanelContainer.new(); card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -330; card.offset_right = 330; card.offset_top = -195; card.offset_bottom = 195
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.06, 0.08, 0.11, 0.98); sb.border_color = Color(0.98, 0.24, 0.22)
	sb.set_border_width_all(3); sb.set_corner_radius_all(8); sb.set_content_margin_all(22)
	card.add_theme_stylebox_override("panel", sb); root.add_child(card)

	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 22); card.add_child(hb)

	# Left: Real 3D-rendered Biometric Portrait of Survivor Protagonist
	var frame := PanelContainer.new(); frame.custom_minimum_size = Vector2(200, 250)
	var fsb := StyleBoxFlat.new(); fsb.bg_color = Color(0.04, 0.06, 0.09); fsb.border_color = Color(0.45, 0.82, 0.96); fsb.set_border_width_all(2)
	frame.add_theme_stylebox_override("panel", fsb); hb.add_child(frame)

	var svc := SubViewportContainer.new(); svc.stretch = true; svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(svc)
	_portrait_vp = SubViewport.new(); _portrait_vp.size = Vector2i(200, 250); _portrait_vp.own_world_3d = true; _portrait_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	svc.add_child(_portrait_vp)

	var env := WorldEnvironment.new(); var we := Environment.new(); we.background_mode = Environment.BG_COLOR; we.background_color = Color(0.06, 0.09, 0.13)
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; we.ambient_light_color = Color(0.7, 0.8, 0.9); we.ambient_light_energy = 1.1
	env.environment = we; _portrait_vp.add_child(env)
	var kl := DirectionalLight3D.new(); kl.rotation_degrees = Vector3(-20, 30, 0); kl.light_energy = 1.8; _portrait_vp.add_child(kl)
	var pcam := Camera3D.new(); pcam.fov = 34.0; _portrait_vp.add_child(pcam)
	pcam.look_at_from_position(Vector3(0.0, 1.62, 0.72), Vector3(0.0, 1.56, 0.0))
	var model := PROTAGONIST_GLB.instantiate() as Node3D
	model.rotation_degrees.y = 0.0
	_portrait_vp.add_child(model)

	# Right: Dossier Text
	var vb := VBoxContainer.new(); vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; vb.add_theme_constant_override("separation", 10); hb.add_child(vb)
	var tag := Label.new(); tag.text = "CLASSIFIED CONTAINMENT FILE"; tag.add_theme_font_size_override("font_size", 13); tag.add_theme_color_override("font_color", Color(0.60, 0.72, 0.84)); vb.add_child(tag)
	var sid := Label.new(); sid.text = "SUBJECT: 006"; sid.add_theme_font_size_override("font_size", 26); sid.add_theme_color_override("font_color", Color(0.98, 0.82, 0.34)); vb.add_child(sid)
	var stamp := Label.new(); stamp.text = "SUBJECT 006 — CONTAINMENT APPROVED"; stamp.add_theme_font_size_override("font_size", 19); stamp.add_theme_color_override("font_color", Color(1.0, 0.26, 0.24)); vb.add_child(stamp)
	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.text = "BIOMETRIC FACIAL MATCH: 100.0% (YOU)\nCHAMBER ASSIGNMENT: UNIT 06\n\nThe containment chamber you just escaped was never built for a monster.\nIt was approved for you."
	body.add_theme_font_size_override("font_size", 15); vb.add_child(body)

	_continue_btn = Button.new(); _continue_btn.text = "CONTINUE"; _continue_btn.custom_minimum_size = Vector2(200, 44); _continue_btn.focus_mode = Control.FOCUS_NONE
	_continue_btn.pressed.connect(func() -> void:
		visible = false
		reveal_completed.emit()
	)
	vb.add_child(_continue_btn)


func show_reveal() -> void:
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _exit_tree() -> void:
	if _portrait_vp and is_instance_valid(_portrait_vp):
		_portrait_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		for ch in _portrait_vp.get_children():
			ch.queue_free()
