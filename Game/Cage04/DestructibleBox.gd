extends Node3D

signal box_struck(strikes: int)
signal box_destroyed

const ProceduralMaterials = preload("res://Scripts/ProceduralMaterials.gd")
const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

var strikes: int = 0
var is_destroyed: bool = false

@onready var box_body: StaticBody3D = $BoxBody
@onready var box_col: CollisionShape3D = $BoxBody/CollisionShape3D
@onready var intact_group: Node3D = $IntactGroup
@onready var crack_stage1: Node3D = $IntactGroup/CrackStage1
@onready var crack_stage2: Node3D = $IntactGroup/CrackStage2
@onready var broken_debris: Node3D = $BrokenDebris
@onready var password_paper: StaticBody3D = $PasswordPaper
@onready var paper_col: CollisionShape3D = $PasswordPaper/CollisionShape3D
@onready var splinter_particles: GPUParticles3D = $SplinterParticles
@onready var hit_sfx: AudioStreamPlayer3D = $HitSFX


func _ready() -> void:
	_apply_materials()
	sync_state(0, false)


func _apply_materials() -> void:
	var crate_mat := ProceduralMaterials.create_cardboard_material(Color("#6A4226"), 0.05, 0.78)
	var trim_mat := ProceduralMaterials.create_brushed_metal(Color("#2D252B"), 0.45, 0.62)
	var crack_mat := StandardMaterial3D.new()
	crack_mat.albedo_color = Color(0.08, 0.04, 0.03, 1.0)
	crack_mat.roughness = 0.92

	for node in intact_group.get_children():
		if node is MeshInstance3D:
			node.material_override = trim_mat if "Strap" in node.name else crate_mat

	for c in crack_stage1.get_children():
		if c is MeshInstance3D:
			c.material_override = crack_mat
	for c in crack_stage2.get_children():
		if c is MeshInstance3D:
			c.material_override = crack_mat

	for d in broken_debris.get_children():
		if d is MeshInstance3D:
			d.material_override = crate_mat

	var paper_mat := ProceduralMaterials.create_paper_surface(Color(0.92, 0.86, 0.78))
	paper_mat.emission_enabled = true
	paper_mat.emission = Color(0.75, 0.14, 0.22)
	paper_mat.emission_energy_multiplier = 0.35
	$PasswordPaper/Mesh.material_override = paper_mat


func sync_state(saved_strikes: int, destroyed: bool) -> void:
	strikes = clampi(saved_strikes, 0, 3)
	is_destroyed = destroyed or strikes >= 3

	if is_destroyed:
		intact_group.visible = false
		box_col.disabled = true
		broken_debris.visible = true
		password_paper.visible = true
		paper_col.disabled = false
	else:
		intact_group.visible = true
		intact_group.rotation = Vector3.ZERO
		intact_group.scale = Vector3.ONE
		box_col.disabled = false
		broken_debris.visible = false
		password_paper.visible = false
		paper_col.disabled = true
		crack_stage1.visible = strikes >= 1
		crack_stage2.visible = strikes >= 2
		if strikes == 2:
			intact_group.rotation.z = 0.045


func apply_hammer_strike() -> bool:
	if is_destroyed:
		return false

	strikes = mini(3, strikes + 1)
	hit_sfx.stream = ProceduralAudio.create_wood_hit(strikes >= 3)
	hit_sfx.play()
	splinter_particles.restart()
	splinter_particles.emitting = true

	if strikes == 1:
		crack_stage1.visible = true
		_play_impact_jolt(0.06, 0.03)
	elif strikes == 2:
		crack_stage1.visible = true
		crack_stage2.visible = true
		intact_group.rotation.z = 0.045
		_play_impact_jolt(0.10, 0.06)
	else:
		is_destroyed = true
		intact_group.visible = false
		box_col.disabled = true
		broken_debris.visible = true
		password_paper.visible = true
		paper_col.disabled = false
		box_destroyed.emit()

	box_struck.emit(strikes)
	return true


func _play_impact_jolt(squash: float, tilt: float) -> void:
	var tw := create_tween()
	tw.tween_property(intact_group, "scale", Vector3(1.0 + squash * 0.5, 1.0 - squash, 1.0 + squash * 0.5), 0.07)
	tw.parallel().tween_property(intact_group, "rotation:x", tilt, 0.07)
	tw.tween_property(intact_group, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BOUNCE)
	tw.parallel().tween_property(intact_group, "rotation:x", 0.0, 0.12)
