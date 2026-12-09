class_name ProceduralMaterials
extends RefCounted


static func create_brushed_metal(
	albedo: Color,
	metallic: float = 0.82,
	roughness: float = 0.34,
	uv_scale: Vector3 = Vector3(2.0, 2.0, 2.0),
	bump_strength: float = 0.25
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true

	var noise := FastNoiseLite.new()
	noise.seed = 1047
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.14
	noise.fractal_octaves = 2

	var normal_img := noise.get_seamless_image(128, 128)
	mat.normal_enabled = true
	mat.normal_scale = 0.08
	mat.normal_texture = _height_to_normal_texture(normal_img, bump_strength)

	# Subtle clamped roughness variation (0.72..0.95) so surfaces stay satin, never blotchy
	var rough_noise := FastNoiseLite.new()
	rough_noise.seed = 2099
	rough_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rough_noise.frequency = 0.08
	var rough_img := rough_noise.get_seamless_image(128, 128)
	for y in range(rough_img.get_height()):
		for x in range(rough_img.get_width()):
			var v := lerpf(0.75, 0.98, rough_img.get_pixel(x, y).r)
			rough_img.set_pixel(x, y, Color(v, v, v))
	mat.roughness_texture = ImageTexture.create_from_image(rough_img)
	return mat


static func create_panel_armor(
	albedo: Color = Color("#1F2A36"),
	metallic: float = 0.35,
	roughness: float = 0.56
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	mat.uv1_scale = Vector3(1.5, 1.5, 1.5)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true

	var noise := FastNoiseLite.new()
	noise.seed = 3313
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 0.1
	noise.fractal_octaves = 3
	var normal_img := noise.get_seamless_image(128, 128)
	mat.normal_enabled = true
	mat.normal_scale = 0.07
	mat.normal_texture = _height_to_normal_texture(normal_img, 0.22)
	return mat


static func _height_to_normal_texture(height_img: Image, strength: float) -> ImageTexture:
	var w := height_img.get_width()
	var h := height_img.get_height()
	var normal_img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		var ym := (y - 1 + h) % h
		var yp := (y + 1) % h
		for x in range(w):
			var xm := (x - 1 + w) % w
			var xp := (x + 1) % w
			var dx := (height_img.get_pixel(xp, y).r - height_img.get_pixel(xm, y).r) * strength
			var dy := (height_img.get_pixel(x, yp).r - height_img.get_pixel(x, ym).r) * strength
			var n := Vector3(-dx, -dy, 1.0).normalized()
			normal_img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	return ImageTexture.create_from_image(normal_img)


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

	// Fine CRT/holo scanlines
	float scan = 0.82 + 0.18 * sin(uv.y * 140.0 + TIME * mix(2.0, 8.0, u_active));
	// Sweeping scanner beam
	float sweep_pos = fract(TIME * mix(0.22, 0.75, u_active));
	float sweep = exp(-abs(uv.y - sweep_pos) * 28.0) * 0.55;

	// Clean perimeter frame
	float border_x = smoothstep(0.03, 0.05, uv.x) * smoothstep(0.03, 0.05, 1.0 - uv.x);
	float border_y = smoothstep(0.04, 0.07, uv.y) * smoothstep(0.04, 0.07, 1.0 - uv.y);
	float frame_mask = 1.0 - (border_x * border_y);

	// Central waveform / status bars
	float wave_y = 0.5 + 0.14 * sin(uv.x * 18.0 - TIME * mix(2.0, 9.0, u_active)) * cos(uv.x * 7.0 + TIME * 2.5);
	float wave = exp(-abs(uv.y - wave_y) * 55.0);

	// Subtle tech grid
	float grid_x = smoothstep(0.95, 0.99, abs(sin(uv.x * 3.14159 * 8.0)));
	float grid_y = smoothstep(0.95, 0.99, abs(sin(uv.y * 3.14159 * 5.0)));
	float grid = max(grid_x, grid_y) * 0.25;

	// Progress / telemetry bar at bottom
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


static var _normal_tex_cache: Dictionary = {}


static func create_dark_surface(
	albedo: Color,
	metallic: float = 0.28,
	roughness: float = 0.72,
	uv_scale: Vector3 = Vector3(1.8, 1.8, 1.8),
	bump_strength: float = 0.2,
	noise_seed: int = 4409
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true

	var cache_key := "%d_%.2f" % [noise_seed, bump_strength]
	if not _normal_tex_cache.has(cache_key):
		var noise := FastNoiseLite.new()
		noise.seed = noise_seed
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.12
		noise.fractal_octaves = 2
		var img := noise.get_seamless_image(128, 128)
		_normal_tex_cache[cache_key] = _height_to_normal_texture(img, bump_strength)

	mat.normal_enabled = true
	mat.normal_scale = 0.08
	mat.normal_texture = _normal_tex_cache[cache_key]
	return mat
