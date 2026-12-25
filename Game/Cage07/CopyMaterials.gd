class_name CopyMaterials
extends RefCounted

static var _cache: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()


static func _tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path] as Texture2D
	var t := load(path) as Texture2D
	_cache[path] = t
	return t


static func make_concrete(tint: Color = Color(0.76, 0.80, 0.85), tile: float = 0.42) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = _tex("res://Assets/Textures/concrete_albedo.png")
	m.normal_enabled = true
	m.normal_texture = _tex("res://Assets/Textures/concrete_normal.png")
	m.normal_scale = 1.05
	m.roughness_texture = _tex("res://Assets/Textures/concrete_roughness.png")
	m.roughness = 0.86
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(tile, tile, tile)
	return m


static func make_floor(tint: Color = Color(0.68, 0.73, 0.78), tile: float = 0.50) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = _tex("res://Assets/Textures/floor_albedo.png")
	m.normal_enabled = true
	m.normal_texture = _tex("res://Assets/Textures/floor_normal.png")
	m.roughness_texture = _tex("res://Assets/Textures/floor_roughness.png")
	m.roughness = 0.38
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(tile, tile, tile)
	return m


static func make_metal(tint: Color = Color(0.32, 0.37, 0.42), met: float = 0.88, rgh: float = 0.28) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = _tex("res://Assets/Textures/metal_albedo.png")
	m.normal_enabled = true
	m.normal_texture = _tex("res://Assets/Textures/metal_normal.png")
	m.roughness_texture = _tex("res://Assets/Textures/metal_roughness.png")
	m.metallic = met
	m.roughness = rgh
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(0.65, 0.65, 0.65)
	return m


static func make_glass(tint: Color = Color(0.55, 0.85, 0.95, 0.26)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.08
	m.metallic = 0.18
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func make_mirror(tint: Color = Color(0.76, 0.84, 0.90)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = 0.98
	m.roughness = 0.04
	return m


static func make_emissive(col: Color, energy: float = 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.roughness = 0.25
	return m


static func make_paper(tint: Color = Color(0.92, 0.94, 0.98)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = _tex("res://Assets/Textures/paper_albedo.png")
	m.normal_enabled = true
	m.normal_texture = _tex("res://Assets/Textures/paper_normal.png")
	m.roughness = 0.86
	return m
