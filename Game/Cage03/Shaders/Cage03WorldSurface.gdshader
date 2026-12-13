shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec4 tint_color : source_color = vec4(1.0);
uniform bool is_horizontal = false;
uniform float horiz_scale = 0.25;
uniform float room_height = 3.2;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.15;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.03;

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 wuv;
	if (is_horizontal) {
		wuv = world_pos.xz * horiz_scale;
	} else {
		float side_u = (abs(world_nrm.x) > abs(world_nrm.z)) ? world_pos.z : world_pos.x;
		float h_v = clamp(1.0 - (world_pos.y / room_height), 0.002, 0.998);
		wuv = vec2(side_u * horiz_scale, h_v);
	}
	vec3 alb = texture(albedo_tex, wuv).rgb * tint_color.rgb;
	float macro = 0.95 + 0.05 * sin(world_pos.x * 0.82 + world_pos.z * 0.67) * cos(world_pos.y * 1.15);
	ALBEDO = alb * macro;
	NORMAL_MAP = texture(normal_tex, wuv).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = texture(rough_tex, wuv).r;
	METALLIC = metallic_val;
	SPECULAR = 0.42;
}
