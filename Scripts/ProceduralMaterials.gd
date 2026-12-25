class_name ProceduralMaterials
extends RefCounted

const TEX_CONCRETE_ALBEDO := "res://Assets/Textures/concrete_albedo.png"
const TEX_CONCRETE_NORMAL := "res://Assets/Textures/concrete_normal.png"
const TEX_CONCRETE_ROUGH := "res://Assets/Textures/concrete_roughness.png"

const TEX_FLOOR_ALBEDO := "res://Assets/Textures/floor_albedo.png"
const TEX_FLOOR_NORMAL := "res://Assets/Textures/floor_normal.png"
const TEX_FLOOR_ROUGH := "res://Assets/Textures/floor_roughness.png"

const TEX_METAL_ALBEDO := "res://Assets/Textures/metal_albedo.png"
const TEX_METAL_NORMAL := "res://Assets/Textures/metal_normal.png"
const TEX_METAL_ROUGH := "res://Assets/Textures/metal_roughness.png"

const TEX_PAPER_ALBEDO := "res://Assets/Textures/paper_albedo.png"
const TEX_PAPER_NORMAL := "res://Assets/Textures/paper_normal.png"
const TEX_PAPER_ROUGH := "res://Assets/Textures/paper_roughness.png"

static var _tex_cache: Dictionary = {}


static func clear_cache() -> void:
	_tex_cache.clear()


static func _get_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex:
			_tex_cache[path] = tex
			return tex
	return null


static func _apply_pbr_maps(
	mat: StandardMaterial3D,
	albedo_path: String,
	normal_path: String,
	rough_path: String,
	uv_scale: Vector3,
	normal_strength: float,
	use_triplanar: bool = true
) -> void:
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = use_triplanar
	mat.uv1_world_triplanar = use_triplanar
	if use_triplanar:
		mat.uv1_triplanar_sharpness = 4.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var alb := _get_tex(albedo_path)
	if alb:
		mat.albedo_texture = alb

	var nrm := _get_tex(normal_path)
	if nrm:
		mat.normal_enabled = true
		mat.normal_scale = normal_strength
		mat.normal_texture = nrm

	var rgh := _get_tex(rough_path)
	if rgh:
		mat.roughness_texture = rgh
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED


static func create_brushed_metal(
	albedo: Color,
	metallic: float = 0.82,
	roughness: float = 0.34,
	uv_scale: Vector3 = Vector3(0.75, 0.75, 0.75),
	bump_strength: float = 0.25
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	# metal_roughness.png has mean ~0.34; scale mat.roughness so target roughness stays accurate
	mat.roughness = clampf(roughness / 0.34, 0.5, 1.0)
	var tri_scale := Vector3(0.75, 0.75, 0.75) if uv_scale.x >= 1.4 else uv_scale
	_apply_pbr_maps(
		mat,
		TEX_METAL_ALBEDO,
		TEX_METAL_NORMAL,
		TEX_METAL_ROUGH,
		tri_scale,
		clampf(bump_strength * 2.2, 0.35, 0.75),
		true
	)
	return mat


static func create_panel_armor(
	albedo: Color = Color("#1F2A36"),
	metallic: float = 0.2,
	roughness: float = 0.72
) -> StandardMaterial3D:
	return create_concrete_wall(albedo, metallic, roughness, Vector3(0.45, 0.45, 0.45), 0.65)


static func create_concrete_wall(
	albedo: Color,
	metallic: float = 0.06,
	roughness: float = 0.82,
	uv_scale: Vector3 = Vector3(0.42, 0.42, 0.42),
	normal_strength: float = 0.72
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	# concrete_roughness.png has mean ~0.80
	mat.roughness = clampf(roughness / 0.80, 0.65, 1.0)
	_apply_pbr_maps(
		mat,
		TEX_CONCRETE_ALBEDO,
		TEX_CONCRETE_NORMAL,
		TEX_CONCRETE_ROUGH,
		uv_scale,
		normal_strength,
		true
	)
	return mat


static func create_floor_surface(
	albedo: Color,
	metallic: float = 0.18,
	roughness: float = 0.68,
	uv_scale: Vector3 = Vector3(0.48, 0.48, 0.48),
	normal_strength: float = 0.62
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	# floor_roughness.png has mean ~0.64
	mat.roughness = clampf(roughness / 0.64, 0.6, 1.0)
	_apply_pbr_maps(
		mat,
		TEX_FLOOR_ALBEDO,
		TEX_FLOOR_NORMAL,
		TEX_FLOOR_ROUGH,
		uv_scale,
		normal_strength,
		true
	)
	return mat


static func create_paper_surface(
	albedo: Color,
	roughness: float = 0.88,
	uv_scale: Vector3 = Vector3(1.6, 2.0, 1.0)
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = 0.0
	mat.roughness = clampf(roughness / 0.84, 0.75, 1.0)
	_apply_pbr_maps(
		mat,
		TEX_PAPER_ALBEDO,
		TEX_PAPER_NORMAL,
		TEX_PAPER_ROUGH,
		uv_scale,
		0.45,
		false
	)
	return mat


static func create_dark_surface(
	albedo: Color,
	metallic: float = 0.28,
	roughness: float = 0.72,
	_uv_scale: Vector3 = Vector3(1.8, 1.8, 1.8),
	bump_strength: float = 0.2,
	_noise_seed: int = 4409
) -> StandardMaterial3D:
	if metallic >= 0.35:
		return create_brushed_metal(albedo, metallic, roughness, Vector3(0.75, 0.75, 0.75), bump_strength)
	return create_concrete_wall(albedo, metallic, roughness, Vector3(0.45, 0.45, 0.45), clampf(bump_strength * 3.0, 0.45, 0.78))


static func create_emissive_trim(color: Color, energy: float = 1.6) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color * 0.35
	mat.metallic = 0.2
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat


static func create_holo_screen_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded;

uniform float u_active : hint_range(0.0, 1.0) = 0.0;
uniform vec4 u_standby_color : source_color = vec4(0.95, 0.62, 0.12, 1.0);
uniform vec4 u_active_color : source_color = vec4(0.20, 0.60, 0.86, 1.0);

void fragment() {
	vec2 uv = UV;
	vec3 base_col = mix(u_standby_color.rgb, u_active_color.rgb, u_active);

	float scan = 0.82 + 0.18 * sin(uv.y * 140.0 + TIME * mix(2.0, 8.0, u_active));
	float sweep_pos = fract(TIME * mix(0.22, 0.75, u_active));
	float sweep = exp(-abs(uv.y - sweep_pos) * 28.0) * 0.55;

	float border_x = smoothstep(0.03, 0.05, uv.x) * smoothstep(0.03, 0.05, 1.0 - uv.x);
	float border_y = smoothstep(0.04, 0.07, uv.y) * smoothstep(0.04, 0.07, 1.0 - uv.y);
	float frame_mask = 1.0 - (border_x * border_y);

	float wave_y = 0.5 + 0.14 * sin(uv.x * 18.0 - TIME * mix(2.0, 9.0, u_active)) * cos(uv.x * 7.0 + TIME * 2.5);
	float wave = exp(-abs(uv.y - wave_y) * 55.0);

	float grid_x = smoothstep(0.95, 0.99, abs(sin(uv.x * 3.14159 * 8.0)));
	float grid_y = smoothstep(0.95, 0.99, abs(sin(uv.y * 3.14159 * 5.0)));
	float grid = max(grid_x, grid_y) * 0.25;

	float bar_region = step(0.14, uv.y) * step(uv.y, 0.22) * step(0.15, uv.x) * step(uv.x, 0.85);
	float fill_limit = mix(0.32 + 0.06 * sin(TIME * 2.0), 0.85, u_active);
	float bar_fill = bar_region * step(uv.x, fill_limit);

	float intensity = (0.14 + grid + sweep * 0.5 + wave * 0.9 + bar_fill * 0.8 + frame_mask * 0.85) * scan;
	vec3 final_col = base_col * intensity * mix(1.4, 2.8, u_active);

	ALBEDO = final_col * 0.2;
	EMISSION = final_col;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


static func create_holo_ring_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add;

uniform float u_active : hint_range(0.0, 1.0) = 0.0;
uniform vec4 u_standby_color : source_color = vec4(0.95, 0.62, 0.12, 1.0);
uniform vec4 u_active_color : source_color = vec4(0.22, 0.72, 0.98, 1.0);

void fragment() {
	vec3 col = mix(u_standby_color.rgb, u_active_color.rgb, u_active);
	float pulse = 0.65 + 0.35 * sin(TIME * mix(2.5, 7.0, u_active) + UV.x * 12.566);
	float dash = smoothstep(-0.2, 0.2, sin(UV.x * 25.132 + TIME * mix(1.0, 4.5, u_active)));
	float alpha = (0.28 + 0.45 * dash) * pulse * mix(0.55, 1.0, u_active);
	ALBEDO = col;
	EMISSION = col * mix(1.1, 2.6, u_active);
	ALPHA = alpha;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


static func create_conduit_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded;

uniform float u_active : hint_range(0.0, 1.0) = 0.0;
uniform float u_flow_progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 idle_col = vec3(0.08, 0.14, 0.20);
	vec3 active_col = vec3(0.20, 0.65, 0.95);
	float pulse = 0.65 + 0.35 * sin(UV.y * 24.0 - TIME * 7.0);
	float reveal = smoothstep(u_flow_progress + 0.05, u_flow_progress - 0.05, UV.y);
	vec3 col = mix(idle_col, active_col * (1.5 + pulse * 0.9), u_active * reveal);
	ALBEDO = col * 0.25;
	EMISSION = col;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat


static func create_rusted_pipe_material(albedo: Color = Color("#5C4A3E"), metallic: float = 0.45, roughness: float = 0.62, uv_scale: Vector3 = Vector3(1.0, 1.0, 1.0)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var alb := _get_tex(TEX_METAL_ALBEDO)
	if alb:
		mat.albedo_texture = alb
	var nrm := _get_tex(TEX_METAL_NORMAL)
	if nrm:
		mat.normal_enabled = true
		mat.normal_scale = 0.55
		mat.normal_texture = nrm
	var rgh := _get_tex(TEX_METAL_ROUGH)
	if rgh:
		mat.roughness_texture = rgh
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	return mat


static func create_wet_concrete_material(albedo: Color = Color("#2A3B4A"), metallic: float = 0.08, roughness: float = 0.42, uv_scale: Vector3 = Vector3(0.6, 0.6, 0.6)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.uv1_scale = uv_scale
	mat.albedo_texture = _get_or_create_wet_patch_tex()
	var nrm := _get_tex(TEX_CONCRETE_NORMAL)
	if nrm:
		mat.normal_enabled = true
		mat.normal_scale = 0.5
		mat.normal_texture = nrm
	return mat


static func _get_or_create_wet_patch_tex() -> Texture2D:
	var key := "__wet_patch_mask__"
	if _tex_cache.has(key):
		return _tex_cache[key] as Texture2D
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 3191
	noise.frequency = 0.04
	for y in range(sz):
		for x in range(sz):
			var nx := (float(x) / float(sz)) * 2.0 - 1.0
			var ny := (float(y) / float(sz)) * 2.0 - 1.0
			var dist := sqrt(nx * nx + ny * ny)
			var warp := noise.get_noise_2d(float(x), float(y)) * 0.25
			var edge := 1.0 - smoothstep_f(0.40, 0.94, dist + warp)
			img.set_pixel(x, y, Color(0.75, 0.80, 0.85, clampf(edge * 0.72, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func create_cardboard_material(albedo: Color = Color("#8B6F4F"), metallic: float = 0.02, roughness: float = 0.85, uv_scale: Vector3 = Vector3(1.2, 1.2, 1.2)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var alb := _get_tex(TEX_PAPER_ALBEDO)
	if alb:
		mat.albedo_texture = alb
	var nrm := _get_tex(TEX_PAPER_NORMAL)
	if nrm:
		mat.normal_enabled = true
		mat.normal_scale = 0.35
		mat.normal_texture = nrm
	var rgh := _get_tex(TEX_PAPER_ROUGH)
	if rgh:
		mat.roughness_texture = rgh
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	return mat


static func create_puddle_material(color: Color = Color("#182530"), emissive: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.72
	mat.roughness = 0.08
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _get_or_create_puddle_tex()
	mat.uv1_scale = Vector3(1.0, 1.0, 1.0)
	if emissive:
		mat.emission_enabled = true
		mat.emission = Color("#2C5876")
		mat.emission_energy_multiplier = 0.35
	return mat


static func create_stain_material(color: Color = Color("#2A353F"), emissive: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.0
	mat.roughness = 0.90
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _get_or_create_stain_tex()
	mat.uv1_scale = Vector3(1.0, 1.0, 1.0)
	if emissive:
		mat.emission_enabled = true
		mat.emission = Color("#1A2D3E")
		mat.emission_energy_multiplier = 0.3
	return mat


static func _get_or_create_puddle_tex() -> Texture2D:
	var key := "__puddle_mask__"
	if _tex_cache.has(key):
		return _tex_cache[key] as Texture2D
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 4219
	noise.frequency = 0.045
	for y in range(sz):
		for x in range(sz):
			var nx := (float(x) / float(sz)) * 2.0 - 1.0
			var ny := (float(y) / float(sz)) * 2.0 - 1.0
			var dist := sqrt(nx * nx + ny * ny)
			var warp := noise.get_noise_2d(float(x), float(y)) * 0.28
			var edge := 1.0 - smoothstep_f(0.55, 0.92, dist + warp)
			var oil_ring := 0.72 + 0.28 * sin((dist + warp) * 18.0)
			img.set_pixel(x, y, Color(0.75 * oil_ring, 0.85 * oil_ring, 0.95, clampf(edge * 0.86, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _get_or_create_stain_tex() -> Texture2D:
	var key := "__stain_mask__"
	if _tex_cache.has(key):
		return _tex_cache[key] as Texture2D
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 7311
	noise.frequency = 0.08
	for y in range(sz):
		for x in range(sz):
			var u := float(x) / float(sz)
			var v := float(y) / float(sz)
			var dx := absf(u - 0.5) * 2.0
			var streak := noise.get_noise_2d(float(x) * 2.2, float(y) * 0.35)
			var v_fade := smoothstep_f(0.0, 0.16, v) * (1.0 - smoothstep_f(0.72, 1.0, v))
			var h_fade := 1.0 - smoothstep_f(0.32, 0.92, dx + streak * 0.35)
			var grime := clampf(0.45 + streak * 0.55, 0.25, 0.95)
			var alpha := clampf(v_fade * h_fade * (0.65 + 0.35 * grime), 0.0, 0.92)
			img.set_pixel(x, y, Color(grime * 0.72, grime * 0.76, grime * 0.70, alpha))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func smoothstep_f(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func create_abandoned_cage03_wall(tint: Color = Color(0.95, 0.98, 1.0)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = 0.04
	mat.roughness = 0.96
	_apply_pbr_maps(
		mat,
		"res://Assets/Textures/cage03_wall_abandoned_albedo.png",
		"res://Assets/Textures/cage03_wall_abandoned_normal.png",
		"res://Assets/Textures/cage03_wall_abandoned_rough.png",
		Vector3(0.28, 0.28, 0.28),
		1.45,
		true
	)
	return mat


static func create_abandoned_cage03_floor(tint: Color = Color(0.95, 0.98, 1.0)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = 0.08
	mat.roughness = 0.92
	_apply_pbr_maps(
		mat,
		"res://Assets/Textures/cage03_floor_abandoned_albedo.png",
		"res://Assets/Textures/cage03_floor_abandoned_normal.png",
		"res://Assets/Textures/cage03_floor_abandoned_rough.png",
		Vector3(0.32, 0.32, 0.32),
		1.35,
		true
	)
	return mat


static func create_grease_decal_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _get_tex("res://Assets/Textures/cage03_grease_decal.png")
	mat.albedo_color = Color(0.85, 0.88, 0.90, 0.95)
	mat.roughness = 0.16
	mat.metallic = 0.12
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func create_cobweb_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _get_tex("res://Assets/Textures/cage03_cobweb.png")
	mat.albedo_color = Color(0.82, 0.88, 0.94, 0.78)
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
