shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Dark Sumi-e Nocturnal Lotus Pond Water Shader
// Deep ink-jade still water with animated moonlight ripples, shoreline rim highlight,
// and subtle drifting ink caustics so pond boundaries read crisply from 55-deg top-down.

uniform vec4 deep_color : source_color = vec4(0.035, 0.095, 0.115, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.085, 0.215, 0.225, 1.0);
uniform vec4 ripple_color : source_color = vec4(0.46, 0.72, 0.78, 1.0);
uniform vec4 edge_foam_color : source_color = vec4(0.28, 0.44, 0.46, 1.0);
uniform float ripple_speed = 0.85;
uniform float shore_rim_strength : hint_range(0.0, 1.0) = 1.0;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * ripple_speed;
	vec2 wp = v_world_pos.xz;

	// Edge proximity inside pond quad (UV in [0,1])
	vec2 edge_d = min(UV, vec2(1.0) - UV);
	float min_edge = min(edge_d.x, edge_d.y);
	float shore_blend = (1.0 - smoothstep(0.0, 0.22, min_edge)) * shore_rim_strength;
	float rim_line = (1.0 - smoothstep(0.015, 0.065, min_edge)) * shore_rim_strength;

	// Layered gentle drifting ink-water ripples + subtle concentric lotus ring wave
	float w1 = vnoise(wp * 0.65 + vec2(t * 0.22, -t * 0.16));
	float w2 = vnoise(wp * 1.45 + vec2(-t * 0.18, t * 0.26));
	float wave = w1 * 0.65 + w2 * 0.35;

	float r_dist = length((UV - vec2(0.5)) * vec2(3.6, 4.2));
	float ring_wave = sin(r_dist * 7.5 - t * 2.2) * 0.5 + 0.5;
	float ring_mask = smoothstep(0.76, 0.98, ring_wave) * (1.0 - smoothstep(0.3, 1.9, r_dist)) * shore_rim_strength;

	vec3 col = mix(deep_color.rgb, shallow_color.rgb, clamp(shore_blend * 0.72 + wave * 0.28, 0.0, 1.0));
	float glint = smoothstep(0.68, 0.90, wave) * 0.34 + ring_mask * 0.28;
	col = mix(col, ripple_color.rgb, clamp(glint, 0.0, 0.55));
	col = mix(col, edge_foam_color.rgb, rim_line * 0.48);

	ALBEDO = col;
	ROUGHNESS = mix(0.11, 0.28, shore_blend);
	METALLIC = 0.26;
	EMISSION = ripple_color.rgb * (glint * 0.28 + rim_line * 0.10);
}
