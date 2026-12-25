extends RefCounted
class_name Cage05ForestMaterials

static var _cache: Dictionary = {}
static var _tex_cache: Dictionary = {}


static func _hash2(ix: int, iy: int, seed_val: int) -> float:
	var n: int = (ix * 374761393 + iy * 668265263 + seed_val * 1442695041) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0


static func _value_noise(x: float, y: float, period: int, seed_val: int) -> float:
	var xi := int(floor(x))
	var yi := int(floor(y))
	var xf := x - float(xi)
	var yf := y - float(yi)
	var u := xf * xf * (3.0 - 2.0 * xf)
	var v := yf * yf * (3.0 - 2.0 * yf)
	var x0 := ((xi % period) + period) % period
	var y0 := ((yi % period) + period) % period
	var x1 := (x0 + 1) % period
	var y1 := (y0 + 1) % period
	var a := _hash2(x0, y0, seed_val)
	var b := _hash2(x1, y0, seed_val)
	var c := _hash2(x0, y1, seed_val)
	var d := _hash2(x1, y1, seed_val)
	return lerpf(lerpf(a, b, u), lerpf(c, d, u), v)


static func _fbm(u: float, v: float, base_freq: int, octaves: int, seed_val: int, sx: float = 1.0, sy: float = 1.0) -> float:
	var sum := 0.0
	var amp := 0.5
	var norm := 0.0
	var f := base_freq
	for o in range(octaves):
		sum += _value_noise(u * float(f) * sx, v * float(f) * sy, maxi(2, f * int(maxf(sx, sy))), seed_val + o * 97) * amp
		norm += amp
		amp *= 0.5
		f *= 2
	return sum / maxf(norm, 0.0001)


static func _height_to_normal(heights: PackedFloat32Array, res: int, strength: float) -> ImageTexture:
	var img := Image.create(res, res, false, Image.FORMAT_RGBA8)
	for y in range(res):
		var ym := (y - 1 + res) % res
		var yp := (y + 1) % res
		for x in range(res):
			var xm := (x - 1 + res) % res
			var xp := (x + 1) % res
			var dx := (heights[y * res + xp] - heights[y * res + xm]) * strength
			var dy := (heights[yp * res + x] - heights[ym * res + x]) * strength
			var n := Vector3(-dx, -dy, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _get_noise_maps(cache_key: String, seed_val: int, noise_type: FastNoiseLite.NoiseType, freq: float, octaves: int, res: int, bump_strength: float, cellular_dist: bool = false, stretch_x: float = 1.0) -> Dictionary:
	if _tex_cache.has(cache_key):
		return _tex_cache[cache_key] as Dictionary
	var fnl := FastNoiseLite.new()
	fnl.seed = seed_val
	fnl.noise_type = noise_type
	fnl.frequency = freq
	fnl.fractal_type = FastNoiseLite.FRACTAL_FBM
	fnl.fractal_octaves = octaves
	fnl.fractal_lacunarity = 2.15
	fnl.fractal_gain = 0.52
	if cellular_dist:
		fnl.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		fnl.cellular_jitter = 0.85

	var h_img: Image
	if absf(stretch_x - 1.0) > 0.05:
		var small_w := maxi(64, int(float(res) / stretch_x))
		h_img = fnl.get_seamless_image(small_w, res)
		h_img.resize(res, res, Image.INTERPOLATE_CUBIC)
	else:
		h_img = fnl.get_seamless_image(res, res)

	var n_img := h_img.duplicate() as Image
	n_img.bump_map_to_normal_map(bump_strength)
	h_img.generate_mipmaps()
	n_img.generate_mipmaps()

	var pair := {
		"height": ImageTexture.create_from_image(h_img),
		"normal": ImageTexture.create_from_image(n_img),
	}
	_tex_cache[cache_key] = pair
	return pair


static func _make_shader_mat(code: String, params: Dictionary) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var mat := ShaderMaterial.new()
	mat.shader = sh
	for k in params.keys():
		mat.set_shader_parameter(String(k), params[k])
	return mat


static func create_forest_ground_material() -> Material:
	if _cache.has("forest_ground"):
		return _cache["forest_ground"] as Material

	var soil := _get_noise_maps("c5_soil_512", 1019, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.042, 5, 512, 4.8)
	var litter := _get_noise_maps("c5_litter_512", 2083, FastNoiseLite.TYPE_CELLULAR, 0.055, 3, 512, 5.2, true)
	var macro := _get_noise_maps("c5_macro_512", 3313, FastNoiseLite.TYPE_PERLIN, 0.014, 4, 512, 2.2)

	var shader_code := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D soil_height_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D soil_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D litter_height_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D litter_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

vec2 rot_uv(vec2 uv, float ang) {
	float c = cos(ang);
	float s = sin(ang);
	return vec2(uv.x * c - uv.y * s, uv.x * s + uv.y * c);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	vec2 uv_a = wp * 0.28;
	vec2 uv_b = rot_uv(wp * 0.19 + vec2(3.71, 8.13), 0.64);
	vec2 uv_macro = wp * 0.036;
	vec2 uv_micro = wp * 0.92;

	float macro_a = texture(macro_tex, uv_macro).r;
	float macro_b = texture(macro_tex, rot_uv(uv_macro * 1.85 + vec2(0.41, 0.77), 1.12)).r;
	float biome = clamp(macro_a * 0.62 + macro_b * 0.38, 0.0, 1.0);

	float sh_a = texture(soil_height_tex, uv_a).r;
	float soil_h = sh_a;
	float micro_grit = 0.5;
	float lit_h = texture(litter_height_tex, uv_a * 1.35 + vec2(0.25, 0.61)).r;
	float lit_fine = lit_h;

	vec3 sn_a = texture(soil_normal_tex, uv_a).rgb * 2.0 - 1.0;
	vec3 sn_b = vec3(0.0, 0.0, 1.0);
	vec3 ln_a = sn_a;

	float cam_dist = distance(v_world_pos, CAMERA_POSITION_WORLD);
	if (cam_dist < 14.0) {
		float sh_b = texture(soil_height_tex, uv_b).r;
		soil_h = sh_a * 0.58 + sh_b * 0.42;
		micro_grit = texture(soil_height_tex, uv_micro).r;
		lit_fine = texture(litter_height_tex, rot_uv(wp * 0.62, 0.91)).r;
		sn_b = texture(soil_normal_tex, uv_micro).rgb * 2.0 - 1.0;
		ln_a = texture(litter_normal_tex, uv_a * 1.35).rgb * 2.0 - 1.0;
	}

	// Clearing wear near central path & spawn while periphery gets lush moss and fallen leaves
	float r_dist = length(wp);
	float clearing_trail = smoothstep(5.5, 22.0, r_dist);
	float slope = 1.0 - clamp(v_world_nrm.y, 0.0, 1.0);

	// Biome weights: rich loam, wet mud hollows, fallen leaf beds, velvety woodland moss
	float mud_w = smoothstep(0.42, 0.22, biome) * smoothstep(0.54, 0.28, soil_h);
	float moss_w = smoothstep(0.48, 0.74, biome) * (0.45 + 0.55 * clearing_trail) * (1.0 - smoothstep(0.18, 0.48, slope));
	float leaf_w = smoothstep(0.42, 0.72, macro_b) * smoothstep(0.32, 0.66, lit_h) * (0.5 + 0.5 * clearing_trail);

	vec3 col_loam = mix(vec3(0.088, 0.068, 0.047), vec3(0.165, 0.128, 0.086), soil_h * 0.75 + micro_grit * 0.25);
	vec3 col_mud = mix(vec3(0.048, 0.036, 0.026), vec3(0.075, 0.058, 0.042), micro_grit);
	vec3 col_leaf = mix(vec3(0.145, 0.085, 0.046), vec3(0.245, 0.155, 0.076), lit_fine);
	vec3 col_moss = mix(vec3(0.072, 0.138, 0.045), vec3(0.135, 0.205, 0.068), smoothstep(0.35, 0.78, micro_grit));
	vec3 col_stone = vec3(0.18, 0.185, 0.17);

	vec3 col = col_loam;
	col = mix(col, col_mud, mud_w * 0.85);
	col = mix(col, col_leaf, clamp(leaf_w * 0.82, 0.0, 0.82));
	col = mix(col, col_moss, clamp(moss_w * 0.86, 0.0, 0.86));
	col = mix(col, col_stone, smoothstep(0.76, 0.90, micro_grit) * (1.0 - moss_w) * 0.45);
	col = mix(col, vec3(0.11, 0.095, 0.075), smoothstep(0.14, 0.36, slope) * 0.65);

	float cavity = clamp(soil_h * 0.65 + lit_h * 0.35, 0.0, 1.0);
	col *= mix(0.66, 1.08, cavity);

	vec3 n_mix = normalize(mix(sn_a + sn_b * 0.55, ln_a * 0.9 + sn_b * 0.35, clamp(leaf_w, 0.0, 1.0)));
	NORMAL_MAP = n_mix * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.35;

	float rgh = mix(0.88, 0.44, mud_w);
	rgh = mix(rgh, 0.93, clamp(moss_w, 0.0, 1.0));
	rgh = mix(rgh, 0.81, clamp(leaf_w, 0.0, 1.0));
	ROUGHNESS = clamp(rgh + (0.5 - micro_grit) * 0.10, 0.38, 0.98);
	SPECULAR = mix(0.35, 0.62, mud_w);
	METALLIC = 0.0;
	AO = mix(0.45, 1.0, cavity);
	ALBEDO = col;
}
"""
	var mat := _make_shader_mat(shader_code, {
		"soil_height_tex": soil["height"],
		"soil_normal_tex": soil["normal"],
		"litter_height_tex": litter["height"],
		"litter_normal_tex": litter["normal"],
		"macro_tex": macro["height"],
	})
	_cache["forest_ground"] = mat
	return mat


static func create_tree_bark_material() -> Material:
	if _cache.has("tree_bark"):
		return _cache["tree_bark"] as Material

	var bark := _get_noise_maps("c5_bark_512", 4199, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.055, 5, 512, 6.2, false, 3.4)
	var bark_plates := _get_noise_maps("c5_bark_plates_512", 5227, FastNoiseLite.TYPE_CELLULAR, 0.068, 3, 512, 4.5, true, 2.1)
	var macro := _get_noise_maps("c5_macro_512", 3313, FastNoiseLite.TYPE_PERLIN, 0.014, 4, 512, 2.2)

	var shader_code := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D bark_height_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plate_height_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plate_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv_b = UV * vec2(2.6, 2.2) + vec2(floor(v_world_pos.x * 0.25) * 0.17, 0.0);
	float bh = texture(bark_height_tex, uv_b).r;
	float ph = texture(plate_height_tex, uv_b * 1.45).r;
	float macro = texture(macro_tex, v_world_pos.xz * 0.14 + vec2(0.0, v_world_pos.y * 0.18)).r;
	float lichen = texture(macro_tex, UV * 5.2 + v_world_pos.xz * 0.09).r;

	float groove = clamp(bh * 0.62 + ph * 0.38, 0.0, 1.0);
	vec3 crevice_col = vec3(0.055, 0.042, 0.032);
	vec3 ridge_col = mix(vec3(0.175, 0.132, 0.098), vec3(0.245, 0.205, 0.165), smoothstep(0.55, 0.88, bh));
	vec3 col = mix(crevice_col, ridge_col, smoothstep(0.24, 0.78, groove));

	// Pale crustose forest lichen patches on mid-bark
	float lichen_mask = smoothstep(0.70, 0.85, lichen) * smoothstep(0.38, 0.70, bh);
	col = mix(col, vec3(0.26, 0.29, 0.23), lichen_mask * 0.55);

	// Ground moisture + subtle creeping woodland moss on bark crevices and flat root tops
	float base_wet = 1.0 - smoothstep(0.08, 1.15, v_world_pos.y);
	float up_moss = smoothstep(0.62, 0.92, v_world_nrm.y);
	float side_moss = smoothstep(0.62, 0.86, macro) * (1.0 - smoothstep(0.5, 2.8, v_world_pos.y));
	float moss_mask = clamp((base_wet * 0.42 + up_moss * 0.45 + side_moss * 0.42) * smoothstep(0.42, 0.80, macro + 0.10), 0.0, 0.52);
	vec3 moss_col = mix(vec3(0.055, 0.095, 0.036), vec3(0.102, 0.148, 0.055), bh);
	col = mix(col, moss_col, moss_mask);
	col *= mix(0.76, 1.0, (1.0 - base_wet) + base_wet * 0.68);

	vec3 bn = texture(bark_normal_tex, uv_b).rgb * 2.0 - 1.0;
	vec3 pn = texture(plate_normal_tex, uv_b * 1.45).rgb * 2.0 - 1.0;
	NORMAL_MAP = normalize(bn * 0.72 + pn * 0.45) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.55;

	ROUGHNESS = clamp(mix(0.95, 0.82, groove) - base_wet * 0.14 + moss_mask * 0.08, 0.68, 0.98);
	METALLIC = 0.0;
	AO = mix(0.32, 1.0, smoothstep(0.15, 0.82, groove));
	ALBEDO = col;
}
"""
	var mat := _make_shader_mat(shader_code, {
		"bark_height_tex": bark["height"],
		"bark_normal_tex": bark["normal"],
		"plate_height_tex": bark_plates["height"],
		"plate_normal_tex": bark_plates["normal"],
		"macro_tex": macro["height"],
	})
	_cache["tree_bark"] = mat
	return mat


static func create_foliage_material(tint: Color = Color(0.14, 0.25, 0.095), cache_key: String = "foliage_base") -> StandardMaterial3D:
	if _cache.has(cache_key):
		return _cache[cache_key] as StandardMaterial3D
	var res := 256
	var alb := Image.create(res, res, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(res * res)
	for y in range(res):
		var v := float(y) / float(res)
		for x in range(res):
			var u := float(x) / float(res)
			var vein := _fbm(u, v, 8, 4, 613)
			var leaf_speck := _hash2(x, y, 719) * 0.14
			var h := clampf(vein * 0.82 + leaf_speck, 0.0, 1.0)
			heights[y * res + x] = h
			var c := tint.darkened((0.55 - h) * 0.40)
			if h > 0.7:
				c = c.lightened(0.08)
			alb.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	alb.generate_mipmaps()

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(alb)
	mat.normal_enabled = true
	mat.normal_texture = _height_to_normal(heights, res, 2.6)
	mat.normal_scale = 0.7
	mat.roughness = 0.76
	mat.metallic = 0.0
	mat.subsurf_scatter_enabled = true
	mat.subsurf_scatter_strength = 0.22
	mat.uv1_scale = Vector3(3.0, 3.0, 3.0)
	_cache[cache_key] = mat
	return mat


static func create_mossy_rock_material() -> Material:
	if _cache.has("mossy_rock"):
		return _cache["mossy_rock"] as Material

	var rock := _get_noise_maps("c5_rock_512", 8231, FastNoiseLite.TYPE_CELLULAR, 0.048, 4, 512, 5.8, true)
	var grain := _get_noise_maps("c5_rock_grain_512", 9119, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.085, 5, 512, 4.2)
	var macro := _get_noise_maps("c5_macro_512", 3313, FastNoiseLite.TYPE_PERLIN, 0.014, 4, 512, 2.2)

	var shader_code := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D rock_height_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_height_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

float sample_tri_scalar(sampler2D tex, vec3 p, vec3 w, float scale) {
	float x = texture(tex, p.zy * scale).r;
	float y = texture(tex, p.xz * scale).r;
	float z = texture(tex, p.xy * scale).r;
	return x * w.x + y * w.y + z * w.z;
}

vec3 sample_tri_normal(sampler2D tex, vec3 p, vec3 w, float scale) {
	vec3 x = texture(tex, p.zy * scale).rgb * 2.0 - 1.0;
	vec3 y = texture(tex, p.xz * scale).rgb * 2.0 - 1.0;
	vec3 z = texture(tex, p.xy * scale).rgb * 2.0 - 1.0;
	return normalize(x * w.x + y * w.y + z * w.z);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 w = abs(v_world_nrm);
	w = pow(w, vec3(4.0));
	w /= max(w.x + w.y + w.z, 0.0001);

	float rh = sample_tri_scalar(rock_height_tex, v_world_pos, w, 0.42);
	float gh = sample_tri_scalar(grain_height_tex, v_world_pos, w, 1.15);
	float cavity = clamp(rh * 0.55 + gh * 0.45, 0.0, 1.0);
	float macro = texture(macro_tex, v_world_pos.xz * 0.18).r;
	float lichen = sample_tri_scalar(grain_height_tex, v_world_pos, w, 2.4);

	vec3 stone_dark = vec3(0.115, 0.12, 0.112);
	vec3 stone_mid = vec3(0.215, 0.218, 0.202);
	vec3 stone_light = vec3(0.295, 0.29, 0.268);
	vec3 col = mix(stone_dark, stone_mid, smoothstep(0.18, 0.68, cavity));
	col = mix(col, stone_light, smoothstep(0.68, 0.92, gh) * 0.55);

	// Crustose pale lichen speckles on exposed rock faces
	float lich_w = smoothstep(0.76, 0.89, lichen) * smoothstep(0.15, 0.65, v_world_nrm.y);
	col = mix(col, vec3(0.28, 0.31, 0.24), lich_w * 0.55);

	// Velvety dark woodland moss settling into rock pockets without washing out stone detail
	float up_facing = smoothstep(0.38, 0.82, v_world_nrm.y);
	float base_damp = 1.0 - smoothstep(0.05, 0.45, v_world_pos.y);
	float moss_w = clamp((up_facing * 0.68 + base_damp * 0.25) * smoothstep(0.35, 0.75, macro + 0.12), 0.0, 0.65);
	vec3 moss_col = mix(vec3(0.052, 0.092, 0.035), vec3(0.096, 0.138, 0.052), gh);
	col = mix(col, moss_col, moss_w);

	vec3 rn = sample_tri_normal(rock_normal_tex, v_world_pos, w, 0.42);
	vec3 gn = sample_tri_normal(grain_normal_tex, v_world_pos, w, 1.15);
	NORMAL_MAP = normalize(rn * 0.75 + gn * 0.55) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.45;

	ROUGHNESS = clamp(mix(0.84, 0.74, gh) + moss_w * 0.16 - base_damp * 0.12, 0.58, 0.98);
	METALLIC = 0.03;
	AO = mix(0.36, 1.0, smoothstep(0.12, 0.78, cavity));
	ALBEDO = col;
}
"""
	var mat := _make_shader_mat(shader_code, {
		"rock_height_tex": rock["height"],
		"rock_normal_tex": rock["normal"],
		"grain_height_tex": grain["height"],
		"grain_normal_tex": grain["normal"],
		"macro_tex": macro["height"],
	})
	_cache["mossy_rock"] = mat
	return mat


static func create_leaf_cluster_cutout_material(tint: Color = Color(0.14, 0.24, 0.095), cache_key: String = "leaf_cutout_a") -> Material:
	if _cache.has(cache_key):
		return _cache[cache_key] as Material
	var res := 256
	var alb := Image.create(res, res, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(res * res)

	var rng := RandomNumberGenerator.new()
	var seed_map := {"leaf_cutout_a": 4091, "leaf_cutout_b": 5113, "leaf_cutout_c": 6197, "bush_cutout": 7331}
	rng.seed = int(seed_map.get(cache_key, 8111))

	# Natural woody twigs radiating from center + 88 pointed serrated oak/beech leaves
	var leaves: Array[Dictionary] = []
	for i in range(88):
		var a := rng.randf_range(0.0, TAU)
		var d := sqrt(rng.randf()) * 0.36
		leaves.append({
			"cx": 0.5 + cos(a) * d,
			"cy": 0.5 + sin(a) * d,
			"ang": a + rng.randf_range(-0.85, 0.85),
			"rx": rng.randf_range(0.068, 0.125),
			"ry": rng.randf_range(0.028, 0.052),
			"shade": rng.randf_range(-0.26, 0.22),
			"warm": rng.randf_range(-0.04, 0.07),
		})

	for y in range(res):
		var v := float(y) / float(res)
		for x in range(res):
			var u := float(x) / float(res)
			var hit_a := 0.0
			var best_shade := 0.0
			var best_warm := 0.0
			var vein_h := 0.45

			# Subtle dark inner twig skeleton
			var dx0 := u - 0.5
			var dy0 := v - 0.5
			var rad0 := sqrt(dx0 * dx0 + dy0 * dy0)
			var ang0 := atan2(dy0, dx0)
			if rad0 < 0.34 and absf(sin(ang0 * 3.0 + rad0 * 4.0)) < 0.07:
				hit_a = 1.0
				best_shade = -0.55
				vein_h = 0.7

			for lf in leaves:
				var dx: float = u - float(lf["cx"])
				var dy: float = v - float(lf["cy"])
				if absf(dx) > 0.14 or absf(dy) > 0.14:
					continue
				var ca: float = cos(float(lf["ang"]))
				var sa: float = sin(float(lf["ang"]))
				var lx: float = dx * ca + dy * sa
				var ly: float = -dx * sa + dy * ca
				var rx: float = float(lf["rx"])
				var ry: float = float(lf["ry"])
				var nx: float = lx / rx
				# Taper tip & base to form an organic pointed leaf silhouette with serrated edge
				var tip_taper := clampf(1.0 - nx * nx * 0.72, 0.16, 1.0)
				var tooth := 1.0 + 0.10 * sin(nx * 16.0)
				var ny: float = ly / (ry * tip_taper * tooth)
				var dist: float = nx * nx + ny * ny
				if dist < 1.0:
					hit_a = 1.0
					best_shade = float(lf["shade"]) - dist * 0.14
					best_warm = float(lf["warm"])
					var midrib := maxf(0.0, 1.0 - absf(ny) * 5.0) * 0.25
					vein_h = clampf(0.75 - dist * 0.45 + midrib, 0.15, 1.0)
			heights[y * res + x] = vein_h
			if hit_a > 0.5:
				var c := tint
				if best_shade >= 0.0:
					c = c.lightened(best_shade * 0.65)
				else:
					c = c.darkened(-best_shade * 0.75)
				c = Color(clampf(c.r + best_warm * 0.45, 0.02, 0.95), clampf(c.g + best_warm * 0.18, 0.02, 0.95), clampf(c.b * 0.92, 0.01, 0.95), 1.0)
				alb.set_pixel(x, y, c)
			else:
				alb.set_pixel(x, y, Color(tint.r * 0.55, tint.g * 0.55, tint.b * 0.45, 0.0))

	alb.generate_mipmaps()
	var alb_tex := ImageTexture.create_from_image(alb)
	var nrm_tex := _height_to_normal(heights, res, 2.8)

	var shader_code := """
shader_type spatial;
render_mode depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D leaf_alb : source_color, filter_linear_mipmap;
uniform sampler2D leaf_nrm : hint_normal, filter_linear_mipmap;
uniform float wind_amp = 0.055;
uniform float wind_speed = 1.35;
uniform vec3 backlight_tint = vec3(0.22, 0.34, 0.10);

varying vec3 v_world_pos;

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float sway = sin(TIME * wind_speed + wp.x * 0.55 + wp.z * 0.42 + VERTEX.y * 1.3)
		+ 0.45 * cos(TIME * wind_speed * 1.9 + wp.z * 0.9);
	float edge_weight = clamp(length(VERTEX) * 0.65, 0.1, 1.0);
	VERTEX.x += sway * wind_amp * edge_weight;
	VERTEX.y += cos(TIME * wind_speed * 0.8 + wp.x) * wind_amp * 0.35 * edge_weight;
	v_world_pos = wp.xyz;
}

void fragment() {
	vec4 tex = texture(leaf_alb, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	float micro_var = fract(sin(dot(floor(v_world_pos.xz * 0.7), vec2(12.9898, 78.233))) * 43758.5453);
	vec3 col = tex.rgb * mix(0.88, 1.15, micro_var);
	ALBEDO = col;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.48));
	NORMAL_MAP = texture(leaf_nrm, UV).rgb;
	NORMAL_MAP_DEPTH = 0.75;
	ROUGHNESS = 0.74;
	METALLIC = 0.0;
	SPECULAR = 0.32;
	BACKLIGHT = backlight_tint * mix(0.9, 1.35, micro_var);
}
"""
	var mat := _make_shader_mat(shader_code, {
		"leaf_alb": alb_tex,
		"leaf_nrm": nrm_tex,
		"wind_amp": 0.048 if cache_key != "bush_cutout" else 0.032,
		"wind_speed": 1.35,
		"backlight_tint": Vector3(tint.r * 1.45, tint.g * 1.55, tint.b * 0.9),
	})
	_cache[cache_key] = mat
	return mat


static func create_grass_fern_cutout_material(is_fern: bool = false) -> Material:
	var key := "fern_cutout" if is_fern else "grass_cutout"
	if _cache.has(key):
		return _cache[key] as Material
	var res := 256
	var alb := Image.create(res, res, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(res * res)

	for y in range(res):
		var v := 1.0 - float(y) / float(res) # v=0 root, v=1 tip
		for x in range(res):
			var u := float(x) / float(res)
			var alpha := 0.0
			var col := Color(0.14, 0.25, 0.09)
			var h_val := 0.45

			if is_fern:
				# Rich multi-pinnae fern frond with natural curve & feathered sub-leaflets
				var spine_x := 0.5 + sin(v * 2.2) * 0.032
				var env := smoothstep(0.03, 0.14, v) * pow(maxf(0.0, 1.0 - v * 0.88), 0.75)
				var max_w := env * 0.44
				var dx_spine := u - spine_x
				var abs_dx := absf(dx_spine)
				var stem := abs_dx < lerpf(0.022, 0.008, v) and v < 0.96
				# Alternate opposing pinnae offset slightly left vs right
				var side_phase := 0.0 if dx_spine >= 0.0 else 1.55
				var leaf_row := sin(v * 54.0 + side_phase - abs_dx * 9.5)
				var pinna := abs_dx < max_w * clampf(leaf_row * 1.25, 0.0, 1.0) and v < 0.96 and v > 0.06
				if stem or pinna:
					alpha = 1.0
					var base_col := Color(0.11, 0.22, 0.075).lerp(Color(0.20, 0.31, 0.105), v * 0.82)
					if stem:
						base_col = Color(0.13, 0.18, 0.07)
						h_val = 0.85
					else:
						var sub_vein := 0.65 + 0.25 * maxf(0.0, leaf_row)
						h_val = sub_vein
						base_col = base_col.darkened((1.0 - clampf(leaf_row, 0.2, 1.0)) * 0.22)
					col = base_col
			else:
				# 11 organic wild woodland sedge/grass blades + 2 golden-brown dry dead blades
				var hit_v := -1.0
				for bi in range(11):
					var root_x := 0.09 + float(bi) * 0.082
					var lean := sin(float(bi) * 1.97) * 0.09 + (float(bi) - 5.0) * 0.015
					var bh := 0.56 + 0.40 * absf(sin(float(bi) * 2.71 + 0.5))
					if v <= bh:
						var t := v / bh
						var bx := root_x + lean * t * t
						var bw := (1.0 - t * 0.88) * 0.026
						if absf(u - bx) <= bw:
							alpha = 1.0
							if t > hit_v:
								hit_v = t
								var is_dry := (bi == 2 or bi == 8)
								var root_c := Color(0.08, 0.13, 0.05)
								var tip_c := Color(0.24, 0.21, 0.10) if is_dry else Color(0.19, 0.29, 0.105)
								col = root_c.lerp(tip_c, smoothstep(0.08, 0.92, t))
								h_val = 0.55 + (1.0 - absf(u - bx) / maxf(bw, 0.001)) * 0.38
			heights[y * res + x] = h_val
			alb.set_pixel(x, y, Color(col.r, col.g, col.b, alpha))

	alb.generate_mipmaps()
	var alb_tex := ImageTexture.create_from_image(alb)
	var nrm_tex := _height_to_normal(heights, res, 2.2)

	var shader_code := """
shader_type spatial;
render_mode depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D veg_alb : source_color, filter_linear_mipmap;
uniform sampler2D veg_nrm : hint_normal, filter_linear_mipmap;
uniform float wind_amp = 0.055;
uniform float wind_speed = 1.7;
uniform vec3 backlight_tint = vec3(0.24, 0.34, 0.10);

varying vec3 v_world_pos;

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float h_w = clamp(1.0 - UV.y, 0.0, 1.0);
	h_w = h_w * h_w;
	float gust = sin(TIME * wind_speed + wp.x * 0.72 + wp.z * 0.55)
		+ 0.4 * sin(TIME * wind_speed * 2.1 + wp.z * 1.15);
	VERTEX.x += gust * wind_amp * h_w;
	VERTEX.z += cos(TIME * wind_speed * 0.85 + wp.x * 0.65) * wind_amp * 0.55 * h_w;
	v_world_pos = wp.xyz;
}

void fragment() {
	vec4 tex = texture(veg_alb, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	float patch_var = fract(sin(dot(floor(v_world_pos.xz * 1.4), vec2(27.13, 91.7))) * 43758.5453);
	float root_ao = mix(0.68, 1.08, clamp(1.0 - UV.y, 0.0, 1.0));
	vec3 col = tex.rgb * mix(0.86, 1.16, patch_var) * root_ao;
	ALBEDO = col;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.52));
	NORMAL_MAP = texture(veg_nrm, UV).rgb;
	NORMAL_MAP_DEPTH = 0.65;
	ROUGHNESS = 0.76;
	METALLIC = 0.0;
	BACKLIGHT = backlight_tint * mix(0.75, 1.3, 1.0 - UV.y);
}
"""
	var mat := _make_shader_mat(shader_code, {
		"veg_alb": alb_tex,
		"veg_nrm": nrm_tex,
		"wind_amp": 0.036 if is_fern else 0.052,
		"wind_speed": 1.35 if is_fern else 1.85,
		"backlight_tint": Vector3(0.22, 0.34, 0.10),
	})
	_cache[key] = mat
	return mat


static func create_fallen_leaf_litter_material() -> Material:
	if _cache.has("fallen_leaf_litter"):
		return _cache["fallen_leaf_litter"] as Material
	var res := 256
	var alb := Image.create(res, res, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(res * res)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6611
	var palette := [
		Color(0.21, 0.125, 0.062),
		Color(0.155, 0.095, 0.048),
		Color(0.265, 0.175, 0.078),
		Color(0.115, 0.075, 0.042),
		Color(0.19, 0.145, 0.068),
	]
	var leaves: Array[Dictionary] = []
	for i in range(68):
		leaves.append({
			"cx": rng.randf_range(0.10, 0.90),
			"cy": rng.randf_range(0.10, 0.90),
			"ang": rng.randf_range(0.0, TAU),
			"rx": rng.randf_range(0.032, 0.062),
			"ry": rng.randf_range(0.014, 0.028),
			"col": palette[i % palette.size()],
		})
	for y in range(res):
		var v := float(y) / float(res)
		for x in range(res):
			var u := float(x) / float(res)
			var alpha := 0.0
			var col := Color(0.16, 0.10, 0.05, 0.0)
			var h := 0.4
			var speckle := _hash2(x, y, 7793) * 0.12
			for lf in leaves:
				var dx: float = u - float(lf["cx"])
				var dy: float = v - float(lf["cy"])
				if absf(dx) > 0.075 or absf(dy) > 0.075:
					continue
				var ca := cos(float(lf["ang"]))
				var sa := sin(float(lf["ang"]))
				var lx := dx * ca + dy * sa
				var ly := -dx * sa + dy * ca
				var nx := lx / float(lf["rx"])
				var lobe := 1.0 + 0.16 * sin(nx * 14.0)
				var taper := clampf(1.0 - nx * nx * 0.72, 0.14, 1.0)
				var ny := ly / (float(lf["ry"]) * taper * lobe)
				var d := nx * nx + ny * ny
				if d < 1.0:
					alpha = 1.0
					var base: Color = lf["col"]
					var midrib := maxf(0.0, 1.0 - absf(ny) * 5.5) * 0.18
					col = base.darkened(d * 0.34 + speckle * 0.45).lightened(midrib * 0.45)
					h = clampf(0.82 - d * 0.45 + midrib + speckle * 0.3, 0.1, 1.0)
			heights[y * res + x] = h
			alb.set_pixel(x, y, Color(col.r, col.g, col.b, alpha))
	alb.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(alb)
	mat.normal_enabled = true
	mat.normal_texture = _height_to_normal(heights, res, 2.5)
	mat.normal_scale = 0.8
	mat.roughness = 0.84
	mat.metallic = 0.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.45
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["fallen_leaf_litter"] = mat
	return mat


static func create_climbing_vine_material() -> StandardMaterial3D:
	if _cache.has("climbing_vine"):
		return _cache["climbing_vine"] as StandardMaterial3D
	var res := 128
	var alb := Image.create(res, res, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(res * res)
	for y in range(res):
		var v := float(y) / float(res)
		for x in range(res):
			var u := float(x) / float(res)
			var fibre := _fbm(u, v, 10, 3, 5501, 2.2, 0.4)
			var h := clampf(fibre, 0.0, 1.0)
			heights[y * res + x] = h
			var c := Color(0.11, 0.14, 0.07).lerp(Color(0.17, 0.24, 0.10), h)
			alb.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	alb.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(alb)
	mat.normal_enabled = true
	mat.normal_texture = _height_to_normal(heights, res, 3.0)
	mat.roughness = 0.86
	mat.uv1_scale = Vector3(1.5, 4.0, 1.5)
	_cache["climbing_vine"] = mat
	return mat


static func create_deadwood_fungi_material() -> StandardMaterial3D:
	if _cache.has("deadwood_fungi"):
		return _cache["deadwood_fungi"] as StandardMaterial3D
	var res := 128
	var alb := Image.create(res, res, false, Image.FORMAT_RGBA8)
	for y in range(res):
		var v := float(y) / float(res)
		for x in range(res):
			var u := float(x) / float(res)
			var band := sin((u - 0.5) * (u - 0.5) * 14.0 + v * 12.0) * 0.5 + 0.5
			var c := Color(0.32, 0.27, 0.19).lerp(Color(0.56, 0.49, 0.36), band)
			alb.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	alb.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(alb)
	mat.roughness = 0.72
	_cache["deadwood_fungi"] = mat
	return mat


static func create_dragon_scale_material(base_tint: Color = Color(0.18, 0.24, 0.16), belly: bool = false) -> StandardMaterial3D:
	var key := "dragon_scale_%s_%s" % [base_tint.to_html(false), "belly" if belly else "armor"]
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var res := 256
	var alb := Image.create(res, res, false, Image.FORMAT_RGBA8)
	var rgh := Image.create(res, res, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(res * res)
	var cols_x := 16.0
	var rows_y := 20.0

	for y in range(res):
		var v := float(y) / float(res)
		for x in range(res):
			var u := float(x) / float(res)
			var row_f := v * rows_y
			var row_i := int(floor(row_f))
			var col_f := u * cols_x + (0.5 if (row_i % 2) == 1 else 0.0)
			var fx: float = (col_f - floor(col_f)) - 0.5
			var fy: float = (row_f - floor(row_f)) - 0.5
			var radial := sqrt(fx * fx * 1.15 + fy * fy * 0.95)
			var scale_dome := clampf(1.0 - smoothstep(0.28, 0.56, radial), 0.0, 1.0)
			var mottle := _fbm(u, v, 5, 3, 1301)
			var micro := _hash2(x, y, 1409) * 0.08
			var h := clampf(scale_dome * 0.78 + mottle * 0.14 + micro, 0.0, 1.0)
			heights[y * res + x] = h

			var c := base_tint
			if belly:
				c = Color(0.32, 0.29, 0.21)
			var rim := c.darkened(0.34)
			var crest := c.lightened(0.16 * mottle)
			var final_c := rim.lerp(crest, scale_dome)
			alb.set_pixel(x, y, Color(final_c.r, final_c.g, final_c.b, 1.0))
			var rv := clampf(0.62 + (1.0 - scale_dome) * 0.24 + micro * 0.3, 0.48, 0.90)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))

	alb.generate_mipmaps()
	rgh.generate_mipmaps()

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(alb)
	mat.normal_enabled = true
	mat.normal_texture = _height_to_normal(heights, res, 4.8)
	mat.normal_scale = 1.1
	mat.roughness_texture = ImageTexture.create_from_image(rgh)
	mat.roughness = 0.72
	mat.metallic = 0.08
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(1.6, 1.6, 1.6)
	_cache[key] = mat
	return mat


static func create_dragon_wing_membrane_material() -> StandardMaterial3D:
	if _cache.has("dragon_wing_membrane"):
		return _cache["dragon_wing_membrane"] as StandardMaterial3D
	var res := 128
	var alb := Image.create(res, res, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(res * res)
	for y in range(res):
		var v := float(y) / float(res)
		for x in range(res):
			var u := float(x) / float(res)
			var veins := _fbm(u, v, 8, 4, 1703, 1.0, 2.5)
			var fold := absf(sin(u * PI * 6.0 + veins * 1.8))
			var h := clampf(veins * 0.65 + fold * 0.35, 0.0, 1.0)
			heights[y * res + x] = h
			var base := Color(0.24, 0.20, 0.14)
			var thin := Color(0.34, 0.27, 0.18)
			var c := base.lerp(thin, veins)
			alb.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
	alb.generate_mipmaps()

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(alb)
	mat.normal_enabled = true
	mat.normal_texture = _height_to_normal(heights, res, 2.8)
	mat.normal_scale = 0.75
	mat.roughness = 0.68
	mat.metallic = 0.04
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.subsurf_scatter_enabled = true
	mat.subsurf_scatter_strength = 0.35
	_cache["dragon_wing_membrane"] = mat
	return mat


static func create_timber_wood_material() -> StandardMaterial3D:
	if _cache.has("timber_wood"):
		return _cache["timber_wood"] as StandardMaterial3D
	var res := 256
	var alb := Image.create(res, res, false, Image.FORMAT_RGBA8)
	var rgh := Image.create(res, res, false, Image.FORMAT_RGBA8)
	var heights := PackedFloat32Array()
	heights.resize(res * res)
	for y in range(res):
		var v := float(y) / float(res)
		for x in range(res):
			var u := float(x) / float(res)
			var grain := _fbm(u, v, 10, 4, 2141, 0.45, 5.0)
			var knot := _fbm(u, v, 4, 2, 2399)
			var plank_seam := 1.0 if ((y % 42) < 2) else 0.0
			var h := clampf((grain * 0.8 + knot * 0.2) * (1.0 - plank_seam * 0.75), 0.0, 1.0)
			heights[y * res + x] = h
			var weathered := Color(0.18, 0.125, 0.082).lerp(Color(0.30, 0.21, 0.13), h)
			if plank_seam > 0.5:
				weathered = weathered.darkened(0.45)
			alb.set_pixel(x, y, Color(weathered.r, weathered.g, weathered.b, 1.0))
			var rv := clampf(0.88 - h * 0.12 + plank_seam * 0.08, 0.70, 0.96)
			rgh.set_pixel(x, y, Color(rv, rv, rv, 1.0))
	alb.generate_mipmaps()
	rgh.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(alb)
	mat.normal_enabled = true
	mat.normal_texture = _height_to_normal(heights, res, 3.6)
	mat.normal_scale = 0.95
	mat.roughness_texture = ImageTexture.create_from_image(rgh)
	mat.roughness = 0.86
	mat.uv1_scale = Vector3(2.0, 2.0, 2.0)
	_cache["timber_wood"] = mat
	return mat
