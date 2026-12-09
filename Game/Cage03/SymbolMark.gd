extends Node3D

@export_enum("TRIANGLE", "DIAMOND", "SQUARE", "CIRCLE") var symbol_kind: int = 0
@export var prefix_text: String = ""
@export var suffix_text: String = ""
@export var glow_color: Color = Color(0.36, 0.85, 1.0, 1.0)
@export var is_hidden_blackout_marking: bool = true
@export var glow_energy: float = 2.8
@export var omni_energy: float = 0.3

@onready var triangle_mesh: MeshInstance3D = $SymbolAnchor/TriangleMesh
@onready var diamond_mesh: MeshInstance3D = $SymbolAnchor/DiamondMesh
@onready var square_mesh: MeshInstance3D = $SymbolAnchor/SquareMesh
@onready var circle_mesh: MeshInstance3D = $SymbolAnchor/CircleMesh
@onready var prefix_label: Label3D = $PrefixLabel
@onready var suffix_label: Label3D = $SuffixLabel
@onready var mark_light: OmniLight3D = $MarkGlow

var _symbol_mat: StandardMaterial3D


func _ready() -> void:
	_symbol_mat = StandardMaterial3D.new()
	_symbol_mat.albedo_color = glow_color * 0.45
	_symbol_mat.roughness = 0.25
	_symbol_mat.emission_enabled = true
	_symbol_mat.emission = glow_color
	_symbol_mat.emission_energy_multiplier = glow_energy

	for m in [triangle_mesh, diamond_mesh, square_mesh, circle_mesh]:
		if m:
			m.material_override = _symbol_mat

	configure(symbol_kind, prefix_text, suffix_text)
	set_mark_visible(not is_hidden_blackout_marking)


func configure(kind: int, prefix: String, suffix: String) -> void:
	symbol_kind = kind
	prefix_text = prefix
	suffix_text = suffix

	if triangle_mesh:
		triangle_mesh.visible = (symbol_kind == 0)
	if diamond_mesh:
		diamond_mesh.visible = (symbol_kind == 1)
	if square_mesh:
		square_mesh.visible = (symbol_kind == 2)
	if circle_mesh:
		circle_mesh.visible = (symbol_kind == 3)

	if prefix_label:
		prefix_label.visible = not prefix_text.is_empty()
		prefix_label.text = prefix_text
		prefix_label.modulate = glow_color
		prefix_label.outline_size = 0 if not is_hidden_blackout_marking else 8

	if suffix_label:
		suffix_label.visible = not suffix_text.is_empty()
		suffix_label.text = suffix_text
		suffix_label.modulate = glow_color.lightened(0.15)
		suffix_label.outline_size = 8


func set_mark_visible(active: bool) -> void:
	visible = active
	if _symbol_mat:
		_symbol_mat.emission_energy_multiplier = glow_energy if active else 0.0
	if mark_light:
		mark_light.light_color = glow_color
		mark_light.light_energy = omni_energy if active else 0.0
