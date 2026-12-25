extends RefCounted
class_name HorrorVisualLibrary

static var _mat_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}


static func _get_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var t := load(path) as Texture2D
		if t:
			_tex_cache[path] = t
			return t
	return null


static func make_damp_concrete(tint: Color = Color(0.28, 0.31, 0.35), uv_scale: Vector2 = Vector2(2.5, 2.5), triplanar: bool = false) -> StandardMaterial3D:
	var key := "conc_%s_%s_%s" % [tint.to_html(), str(uv_scale), str(triplanar)]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = 0.04
	m.roughness = 0.86
	_bind_pbr(m, "concrete", uv_scale, 0.9, triplanar)
	_mat_cache[key] = m
	return m


static func make_oxidized_steel(tint: Color = Color(0.20, 0.23, 0.27), uv_scale: Vector2 = Vector2(2.0, 2.0), triplanar: bool = false) -> StandardMaterial3D:
	var key := "steel_%s_%s_%s" % [tint.to_html(), str(uv_scale), str(triplanar)]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = 0.78
	m.roughness = 0.42
	_bind_pbr(m, "metal", uv_scale, 0.75, triplanar)
	_mat_cache[key] = m
	return m


static func make_warning_emissive(col: Color = Color(0.82, 0.22, 0.16), energy: float = 1.35) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = clampf(energy, 0.4, 2.2)
	return m


static func _bind_pbr(m: StandardMaterial3D, prefix: String, uv_scale: Vector2, nrm_scale: float, triplanar: bool) -> void:
	var alb := _get_tex("res://Assets/Textures/%s_albedo.png" % prefix)
	var nrm := _get_tex("res://Assets/Textures/%s_normal.png" % prefix)
	var rgh := _get_tex("res://Assets/Textures/%s_roughness.png" % prefix)
	if alb: m.albedo_texture = alb
	if nrm: m.normal_enabled = true; m.normal_scale = nrm_scale; m.normal_texture = nrm
	if rgh: m.roughness_texture = rgh
	m.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	m.uv1_triplanar = triplanar
	m.uv1_world_triplanar = triplanar


static func configure_horror_environment(env: Environment, is_mobile: bool) -> void:
	if not env:
		return
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_density = 0.024 if is_mobile else 0.032
	env.fog_light_color = Color(0.04, 0.06, 0.09)
	env.glow_enabled = not is_mobile
	if not is_mobile:
		env.glow_intensity = 0.35
		env.glow_bloom = 0.08
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.ssr_enabled = false


static func create_dust_particles(extents: Vector3 = Vector3(3.0, 1.4, 2.5), is_mobile: bool = false) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 12 if is_mobile else 24
	p.lifetime = 4.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.gravity = Vector3(0.0, 0.02, 0.0)
	p.initial_velocity_min = 0.03
	p.initial_velocity_max = 0.12
	var bm := BoxMesh.new()
	bm.size = Vector3(0.016, 0.016, 0.016)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.55, 0.72, 0.85, 0.35)
	bm.material = mat
	p.mesh = bm
	return p
