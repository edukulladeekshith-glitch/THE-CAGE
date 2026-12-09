extends Node3D

@export var panel_letter: String = "A"
@export_range(0, 9) var lit_count: int = 2

@onready var title_label: Label3D = $PanelLabel
@onready var lights_root: Node3D = $LightsGrid
@onready var glow_light: OmniLight3D = $PanelGlow

var _lit_mat: StandardMaterial3D
var _unlit_mat: StandardMaterial3D


func _ready() -> void:
	_lit_mat = StandardMaterial3D.new()
	_lit_mat.albedo_color = Color(0.95, 0.85, 0.62)
	_lit_mat.roughness = 0.25
	_lit_mat.emission_enabled = true
	_lit_mat.emission = Color(0.95, 0.78, 0.45)
	_lit_mat.emission_energy_multiplier = 2.4

	_unlit_mat = StandardMaterial3D.new()
	_unlit_mat.albedo_color = Color(0.08, 0.09, 0.11)
	_unlit_mat.metallic = 0.2
	_unlit_mat.roughness = 0.75

	configure(panel_letter, lit_count)


func configure(letter: String, count: int) -> void:
	panel_letter = letter
	lit_count = clampi(count, 0, 9)
	if title_label:
		title_label.text = panel_letter
	if lights_root:
		var cells := lights_root.get_children()
		for i in range(cells.size()):
			var cell := cells[i] as MeshInstance3D
			if cell:
				cell.material_override = _lit_mat if i < lit_count else _unlit_mat
	if glow_light:
		glow_light.light_energy = 0.12 + float(lit_count) * 0.015


func get_lit_count() -> int:
	return lit_count
