shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// World-space Dark Sumi-e Shrine Courtyard Floor Shader
// Breaks texture tiling with macro ink-wash blotches, crevice moss, rain-damp moonlight sheen,
// and soft vignette darkening toward outer boundary walls.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D roughness_tex : filter_linear_mipmap, repeat_enable;

uniform float tile_repeat = 4.5;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.95;
uniform float arena_half_extent = 12.0;
uniform vec4 tint_color : source_color = vec4(0.92, 0.94, 0.98, 1.0);
uniform vec4 moss_color : source_color = vec4(0.11, 0.19, 0.14, 1.0);
uniform float moss_strength : hint_range(0.0, 1.0) = 0.42;
uniform float puddle_strength : hint_range(0.0, 1.0) = 0.55;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 tiled_uv = UV * tile_repeat;
	vec3 base_col = texture(albedo_tex, tiled_uv).rgb * tint_color.rgb;
	float rough = texture(roughness_tex, tiled_uv).r;

	// Macro world-space ink-wash variation to eliminate visible tile repetition
	float macro_ink = fbm(v_world_pos.xz * 0.14 + vec2(3.1, 7.4));
	float detail_wash = fbm(v_world_pos.xz * 0.42 + vec2(11.2, 2.8));
	base_col *= mix(0.82, 1.12, macro_ink);

	// Subtle damp moss concentrating along outer edges & stone grout crevices
	float edge_dist = max(abs(v_world_pos.x), abs(v_world_pos.z)) / max(arena_half_extent, 1.0);
	float edge_factor = smoothstep(0.55, 0.98, edge_dist);
	float grout_mask = smoothstep(0.22, 0.10, dot(base_col, vec3(0.333)));
	float moss_mask = clamp((detail_wash * 0.75 + edge_factor * 0.55 - 0.52) * 2.2, 0.0, 1.0);
	moss_mask *= mix(0.35, 1.0, grout_mask) * moss_strength;
	base_col = mix(base_col, moss_color.rgb, moss_mask);

	// Rain-damp moonlit stone patches (lower roughness, slightly richer dark tone)
	float damp_n = fbm(v_world_pos.xz * 0.22 + vec2(19.7, 5.3));
	float damp_mask = smoothstep(0.54, 0.76, damp_n) * puddle_strength;
	base_col *= mix(1.0, 0.84, damp_mask);
	rough = mix(rough, 0.24, damp_mask);

	// Soft natural AO darkening right next to perimeter walls (grounds the architecture)
	float wall_ao = 1.0 - smoothstep(0.86, 1.0, edge_dist) * 0.38;
	base_col *= wall_ao;

	// Subtle cool moonlight lift near center altar so combat center pops
	float center_glow = 1.0 + (1.0 - smoothstep(2.0, 10.5, length(v_world_pos.xz))) * 0.10;
	base_col *= center_glow;

	ALBEDO = base_col;
	NORMAL_MAP = texture(normal_tex, tiled_uv).rgb;
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = clamp(rough, 0.18, 0.96);
	METALLIC = mix(0.04, 0.14, damp_mask);
}
