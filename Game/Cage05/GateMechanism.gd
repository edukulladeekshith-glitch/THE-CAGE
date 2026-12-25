extends Node3D
class_name Cage05ExitDoor

signal door_opened

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")
const ProceduralMaterials = preload("res://Scripts/ProceduralMaterials.gd")

const OPEN_OFFSET: float = 3.0
const OPEN_DURATION: float = 1.65

var _is_open: bool = false
var _gate_left: MeshInstance3D
var _gate_right: MeshInstance3D
var _lock_bar: MeshInstance3D
var _closed_x_left: float = -1.75
var _closed_x_right: float = 1.75
var _door_audio: AudioStreamPlayer3D
var _unlock_audio: AudioStreamPlayer3D
var _indicator_light: OmniLight3D


func _ready() -> void:
	_gate_left = get_node_or_null("../../Gate/LeftGate") as MeshInstance3D
	_gate_right = get_node_or_null("../../Gate/RightGate") as MeshInstance3D
	_lock_bar = get_node_or_null("../../Gate/Gate_Lock_Bar") as MeshInstance3D
	_indicator_light = get_node_or_null("../../Gate/GateStatusLight") as OmniLight3D

	var gate_mat = ProceduralMaterials.create_brushed_metal(Color("#2B262B"), 0.72, 0.38)
	if _gate_left:
		_gate_left.material_override = gate_mat
		_closed_x_left = _gate_left.position.x
	if _gate_right:
		_gate_right.material_override = gate_mat
		_closed_x_right = _gate_right.position.x
	if _lock_bar:
		var lock_mat := StandardMaterial3D.new()
		lock_mat.albedo_color = Color(0.55, 0.16, 0.16)
		lock_mat.emission_enabled = true
		lock_mat.emission = Color(0.85, 0.18, 0.18)
		lock_mat.emission_energy_multiplier = 0.75
		_lock_bar.material_override = lock_mat

	_door_audio = AudioStreamPlayer3D.new()
	_door_audio.stream = ProceduralAudio.create_door_mechanism()
	_door_audio.volume_db = -3.0
	add_child(_door_audio)

	_unlock_audio = AudioStreamPlayer3D.new()
	_unlock_audio.stream = ProceduralAudio.create_power_restore()
	_unlock_audio.volume_db = -5.0
	add_child(_unlock_audio)

	set_closed_locked()


func set_closed_locked() -> void:
	_is_open = false
	if _gate_left:
		_gate_left.position.x = _closed_x_left
	if _gate_right:
		_gate_right.position.x = _closed_x_right
	if _lock_bar:
		_lock_bar.visible = true
		_lock_bar.position.y = 2.75
	if _indicator_light:
		_indicator_light.light_color = Color(0.95, 0.22, 0.24)
		_indicator_light.light_energy = 1.6


func open_exit_door(instant: bool = false) -> void:
	if _is_open:
		return
	_is_open = true
	if _indicator_light:
		_indicator_light.light_color = Color(0.28, 0.96, 0.54)
		_indicator_light.light_energy = 2.4

	if instant:
		if _gate_left:
			_gate_left.position.x = _closed_x_left - OPEN_OFFSET
		if _gate_right:
			_gate_right.position.x = _closed_x_right + OPEN_OFFSET
		if _lock_bar:
			_lock_bar.visible = false
		door_opened.emit()
		return

	if _unlock_audio and is_inside_tree():
		_unlock_audio.play()
	if _door_audio and is_inside_tree():
		_door_audio.play()

	var tw := create_tween()
	tw.set_parallel(true)
	if _lock_bar:
		tw.tween_property(_lock_bar, "position:y", 5.2, 0.45).set_trans(Tween.TRANS_SINE)
	if _gate_left:
		tw.tween_property(_gate_left, "position:x", _closed_x_left - OPEN_OFFSET, OPEN_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _gate_right:
		tw.tween_property(_gate_right, "position:x", _closed_x_right + OPEN_OFFSET, OPEN_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func():
		if _lock_bar:
			_lock_bar.visible = false
		door_opened.emit()
	)


func is_door_open() -> bool:
	return _is_open
