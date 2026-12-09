extends Node3D

@export var poster_title: String = "CAGE 01 — MISSION OBJECTIVE"
@export_multiline var poster_body: String = "1. Locate the control console."
@export var poster_footer: String = ""
@export var accent_color: Color = Color(0.203922, 0.596078, 0.858824, 1.0)
@export var backing_color: Color = Color(0.055, 0.075, 0.1, 1.0)
@export var frame_color: Color = Color(0.14, 0.17, 0.21, 1.0)
@export var light_energy: float = 0.28
@export var custom_text_colors: bool = false
@export var title_color: Color = Color(0.55, 0.85, 1.0, 1.0)
@export var body_color: Color = Color(0.9, 0.94, 0.98, 1.0)
@export var footer_color: Color = Color(0.5, 0.8, 0.98, 1.0)

@onready var frame_mesh: MeshInstance3D = $Frame
@onready var backing_mesh: MeshInstance3D = $Backing
@onready var header_bar: MeshInstance3D = $HeaderBar
@onready var title_label: Label3D = $TitleLabel
@onready var body_label: Label3D = $BodyLabel
@onready var footer_label: Label3D = $FooterLabel
@onready var poster_light: OmniLight3D = $PosterLight

var _accent_mat: StandardMaterial3D
var _back_mat: StandardMaterial3D


func _ready() -> void:
	apply_poster_content()


func apply_poster_content() -> void:
	if title_label:
		title_label.text = poster_title
		title_label.modulate = title_color if custom_text_colors else accent_color.lightened(0.35)
		title_label.outline_size = 0 if custom_text_colors else 4
	if body_label:
		body_label.text = poster_body
		body_label.modulate = body_color
		body_label.outline_size = 0 if custom_text_colors else 3
	if footer_label:
		footer_label.visible = not poster_footer.is_empty()
		footer_label.text = poster_footer
		footer_label.modulate = footer_color if custom_text_colors else accent_color.lightened(0.2)
		footer_label.outline_size = 0 if custom_text_colors else 3

	if frame_mesh:
		var frame_mat := StandardMaterial3D.new()
		frame_mat.albedo_color = frame_color
		frame_mat.metallic = 0.72
		frame_mat.roughness = 0.42
		frame_mesh.material_override = frame_mat

	if backing_mesh:
		_back_mat = StandardMaterial3D.new()
		_back_mat.albedo_color = backing_color
		_back_mat.metallic = 0.08
		_back_mat.roughness = 0.85
		_back_mat.emission_enabled = false
		backing_mesh.material_override = _back_mat

	if header_bar:
		_accent_mat = StandardMaterial3D.new()
		_accent_mat.albedo_color = accent_color * 0.4
		_accent_mat.emission_enabled = true
		_accent_mat.emission = accent_color
		_accent_mat.emission_energy_multiplier = 1.4
		header_bar.material_override = _accent_mat

	if poster_light:
		poster_light.light_color = accent_color.lightened(0.4)
		poster_light.light_energy = light_energy


func set_illuminated(is_lit: bool) -> void:
	if poster_light:
		poster_light.visible = is_lit
		poster_light.light_energy = light_energy if is_lit else 0.0
	if _accent_mat:
		_accent_mat.emission_energy_multiplier = 1.4 if is_lit else 0.0
	if _back_mat:
		_back_mat.emission_energy_multiplier = 0.35 if is_lit else 0.0
	if title_label:
		title_label.visible = is_lit
	if body_label:
		body_label.visible = is_lit
	if footer_label and not poster_footer.is_empty():
		footer_label.visible = is_lit
