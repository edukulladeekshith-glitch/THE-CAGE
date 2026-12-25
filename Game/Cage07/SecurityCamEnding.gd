class_name SecurityCamEnding
extends CanvasLayer

signal finished()

const CopyAudio = preload("res://Game/Cage07/CopyAudio.gd")
const CopyMaterials = preload("res://Game/Cage07/CopyMaterials.gd")
const PROTAGONIST_GLB := preload("res://Assets/Models/Protagonist/survivor_protagonist.glb")
const GLB_DOOR := preload("res://Game/Cage06/Assets/Models/security_door_frame.glb")

var _active: bool = false
var _timer: float = 0.0
var _root_ctrl: Control
var _cctv_vp: SubViewport
var _fig_a: Node3D
var _fig_b: Node3D
var _caption: Label
var _sub: Label
var _static_audio: AudioStreamPlayer


func _ready() -> void:
	layer = 20
	visible = false

	_root_ctrl = Control.new()
	_root_ctrl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root_ctrl.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root_ctrl)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.03, 0.04, 1.0)
	_root_ctrl.add_child(bg)

	var frame := PanelContainer.new()
	frame.set_anchors_preset(Control.PRESET_CENTER)
	frame.offset_left = -360; frame.offset_right = 360; frame.offset_top = -205; frame.offset_bottom = 115
	var fsb := StyleBoxFlat.new(); fsb.bg_color = Color(0.04, 0.06, 0.09); fsb.border_color = Color(0.38, 0.82, 0.96); fsb.set_border_width_all(2)
	frame.add_theme_stylebox_override("panel", fsb)
	_root_ctrl.add_child(frame)

	var svc := SubViewportContainer.new()
	svc.stretch = true; svc.size_flags_horizontal = Control.SIZE_EXPAND_FILL; svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_child(svc)

	_cctv_vp = SubViewport.new()
	_cctv_vp.size = Vector2i(720, 320); _cctv_vp.own_world_3d = true; _cctv_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	svc.add_child(_cctv_vp)
	_build_3d_cctv_scene()

	var rec_lbl := Label.new()
	rec_lbl.text = "● REC   CAM-07 // FACILITY EXIT CORRIDOR"
	rec_lbl.set_anchors_preset(Control.PRESET_CENTER)
	rec_lbl.offset_left = -340; rec_lbl.offset_top = -192; rec_lbl.offset_right = 180; rec_lbl.offset_bottom = -164
	rec_lbl.add_theme_font_size_override("font_size", 15)
	rec_lbl.add_theme_color_override("font_color", Color(0.96, 0.28, 0.26))
	_root_ctrl.add_child(rec_lbl)

	_caption = Label.new()
	_caption.set_anchors_preset(Control.PRESET_CENTER)
	_caption.offset_left = -460; _caption.offset_right = 460; _caption.offset_top = 135; _caption.offset_bottom = 205
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_size_override("font_size", 22)
	_caption.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	_caption.text = "TWO IDENTICAL PEOPLE ENTERED THE FACILITY."
	_root_ctrl.add_child(_caption)

	_sub = Label.new()
	_sub.set_anchors_preset(Control.PRESET_CENTER)
	_sub.offset_left = -420; _sub.offset_right = 420; _sub.offset_top = 210; _sub.offset_bottom = 250
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.add_theme_font_size_override("font_size", 16)
	_sub.add_theme_color_override("font_color", Color(0.45, 0.88, 1.0))
	_sub.text = ""
	_root_ctrl.add_child(_sub)

	_static_audio = AudioStreamPlayer.new()
	_static_audio.stream = CopyAudio.create_cctv_static()
	_static_audio.volume_db = -14.0
	add_child(_static_audio)


func _build_3d_cctv_scene() -> void:
	var env := WorldEnvironment.new(); var we := Environment.new()
	we.background_mode = Environment.BG_COLOR; we.background_color = Color(0.05, 0.08, 0.11)
	we.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; we.ambient_light_color = Color(0.52, 0.65, 0.74); we.ambient_light_energy = 1.0
	env.environment = we; _cctv_vp.add_child(env)

	var kl := OmniLight3D.new(); kl.position = Vector3(0.0, 3.2, 0.0); kl.omni_range = 16.0; kl.light_energy = 2.4; kl.light_color = Color(0.75, 0.92, 1.0); _cctv_vp.add_child(kl)

	var fl_m := CopyMaterials.make_floor(Color(0.54, 0.60, 0.66), 0.5)
	var floor_mi := MeshInstance3D.new(); var fb := BoxMesh.new(); fb.size = Vector3(5.0, 0.2, 16.0); floor_mi.mesh = fb; floor_mi.material_override = fl_m; floor_mi.position = Vector3(0, -0.1, -1.0); _cctv_vp.add_child(floor_mi)

	var wl_m := CopyMaterials.make_concrete(Color(0.62, 0.68, 0.74), 0.45)
	for sx in [-2.4, 2.4]:
		var wm := MeshInstance3D.new(); var wb := BoxMesh.new(); wb.size = Vector3(0.2, 3.6, 16.0); wm.mesh = wb; wm.material_override = wl_m; wm.position = Vector3(sx, 1.8, -1.0); _cctv_vp.add_child(wm)

	var back_mi := MeshInstance3D.new(); var bb := BoxMesh.new(); bb.size = Vector3(5.0, 3.6, 0.2); back_mi.mesh = bb; back_mi.material_override = wl_m; back_mi.position = Vector3(0, 1.8, -8.8); _cctv_vp.add_child(back_mi)
	var door_frame := GLB_DOOR.instantiate() as Node3D
	door_frame.position = Vector3(0.0, 0.0, -5.8); door_frame.scale = Vector3(1.1, 1.0, 1.0); _cctv_vp.add_child(door_frame)
	var strip_m := StandardMaterial3D.new(); strip_m.albedo_color = Color(0.22, 0.96, 0.56); strip_m.emission_enabled = true; strip_m.emission = Color(0.22, 0.96, 0.56); strip_m.emission_energy_multiplier = 2.4
	var strip_mi := MeshInstance3D.new(); var sb := BoxMesh.new(); sb.size = Vector3(1.8, 0.08, 0.08); strip_mi.mesh = sb; strip_mi.material_override = strip_m; strip_mi.position = Vector3(0, 2.9, -5.65); _cctv_vp.add_child(strip_mi)

	_fig_a = PROTAGONIST_GLB.instantiate() as Node3D; _fig_a.position = Vector3(-0.65, 0.0, 3.5); _fig_a.rotation_degrees.y = 180.0; _cctv_vp.add_child(_fig_a)
	_fig_b = PROTAGONIST_GLB.instantiate() as Node3D; _fig_b.position = Vector3(0.65, 0.0, 4.2); _fig_b.rotation_degrees.y = 180.0; _cctv_vp.add_child(_fig_b)

	var cam := Camera3D.new(); cam.fov = 52.0; _cctv_vp.add_child(cam)
	cam.look_at_from_position(Vector3(1.8, 2.9, 6.0), Vector3(0.0, 1.1, -2.5))


func play_ending() -> void:
	_active = true
	_timer = 0.0
	if _fig_a: _fig_a.position = Vector3(-0.65, 0.0, 3.5); _fig_a.visible = true
	if _fig_b: _fig_b.position = Vector3(0.65, 0.0, 4.2); _fig_b.visible = true
	if _cctv_vp: _cctv_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_caption.text = "TWO IDENTICAL PEOPLE ENTERED THE FACILITY."
	_sub.text = ""
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if _static_audio:
		_static_audio.play()


func _process(delta: float) -> void:
	if not _active:
		return
	_timer += delta
	if _timer < 2.2:
		if _fig_a: _fig_a.position.z = lerpf(3.5, -1.2, _timer / 2.2)
		if _fig_b: _fig_b.position.z = lerpf(4.2, -0.5, _timer / 2.2)
	elif _timer < 4.0:
		if _fig_b: _fig_b.visible = false
		if _fig_a: _fig_a.position.z = lerpf(-1.2, -5.2, (_timer - 2.2) / 1.8)
		_caption.text = "TWO IDENTICAL PEOPLE ENTERED THE FACILITY.\nONLY ONE CAME OUT."
		_sub.text = "SURVIVOR IDENTITY: UNKNOWN"
	elif _timer >= 4.5:
		_active = false
		visible = false
		if _cctv_vp: _cctv_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if _static_audio:
			_static_audio.stop()
		finished.emit()


func _exit_tree() -> void:
	if _cctv_vp and is_instance_valid(_cctv_vp):
		_cctv_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		for ch in _cctv_vp.get_children():
			ch.queue_free()
