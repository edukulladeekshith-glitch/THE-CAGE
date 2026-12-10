extends Area3D

signal marker_activated(marker_id: String)

@export var marker_id: String = "zombie_arena"
@export var marker_title: String = "ZOMBIE ARENA"
@export var is_locked: bool = false
@export var completed_mode: bool = false

var _cyl_mat: ShaderMaterial
var _ring_mat: StandardMaterial3D

@onready var cylinder_mesh: MeshInstance3D = $CylinderGlow
@onready var base_ring: MeshInstance3D = $BaseRing
@onready var particles: GPUParticles3D = $EnergyParticles
@onready var ground_light: OmniLight3D = $GroundLight


func _ready() -> void:
	_setup_materials()
	set_locked(is_locked)


func _setup_materials() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add;

uniform vec4 u_color : source_color = vec4(0.12, 0.92, 0.42, 1.0);
uniform float u_strength : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	float v_fade = (1.0 - UV.y) * smoothstep(0.0, 0.12, UV.y);
	float bands = 0.65 + 0.35 * sin(UV.y * 28.0 - TIME * 4.5);
	float fres = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.2);
	float alpha = clamp((0.22 + 0.42 * fres) * v_fade * bands * u_strength, 0.0, 0.85);
	ALBEDO = u_color.rgb;
	EMISSION = u_color.rgb * (1.2 + 0.8 * bands) * u_strength;
	ALPHA = alpha;
}
"""
	_cyl_mat = ShaderMaterial.new()
	_cyl_mat.shader = shader
	cylinder_mesh.material_override = _cyl_mat

	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(0.1, 0.55, 0.25)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(0.15, 0.95, 0.45)
	_ring_mat.emission_energy_multiplier = 2.0
	base_ring.material_override = _ring_mat


func set_locked(locked: bool, is_completed: bool = false) -> void:
	is_locked = locked
	completed_mode = is_completed
	var active := not is_locked

	if cylinder_mesh:
		cylinder_mesh.visible = active
	if _cyl_mat and active:
		_cyl_mat.set_shader_parameter("u_color", Color(0.12, 0.95, 0.42, 1.0))
		_cyl_mat.set_shader_parameter("u_strength", 1.05)

	if _ring_mat:
		if active:
			_ring_mat.albedo_color = Color(0.12, 0.68, 0.32)
			_ring_mat.emission_enabled = true
			_ring_mat.emission = Color(0.15, 0.95, 0.45)
			_ring_mat.emission_energy_multiplier = 2.0
		else:
			_ring_mat.albedo_color = Color(0.14, 0.12, 0.16)
			_ring_mat.emission_enabled = false
			_ring_mat.emission_energy_multiplier = 0.0

	if ground_light:
		ground_light.visible = active
		ground_light.light_color = Color(0.18, 0.95, 0.45)
		ground_light.light_energy = 1.15 if active else 0.0

	if particles:
		particles.visible = active
		particles.emitting = active


func is_glowing_active() -> bool:
	return (not is_locked) and cylinder_mesh.visible and ground_light.visible


func _process(delta: float) -> void:
	if base_ring and not is_locked:
		base_ring.rotate_y(delta * 1.25)


func get_prompt_text() -> String:
	if is_locked:
		if completed_mode:
			return "%s COMPLETED" % marker_title
		return "LOCKED  ·  COMPLETE ZOMBIE CHALLENGE FIRST"
	return "PRESS E TO ENTER  (%s)" % marker_title


func trigger_enter() -> bool:
	if is_locked:
		return false
	marker_activated.emit(marker_id)
	return true
