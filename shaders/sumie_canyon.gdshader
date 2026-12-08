shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Weathered Rust-Slate Canyon Floor Shader for "朔风裂谷"
// Wind-scoured horizontal sandstone strata + animated silver-dust wind streaks
// driven in real time by deterministic wind_dir & wind_visual_intensity uniforms!

uniform vec2 arena_half_size = vec2(14.0, 8.8);
uniform vec4 rock_dark : source_color = vec4(0.18, 0.125, 0.115, 1.0);
uniform vec4 rock_mid : source_color = vec4(0.31, 0.20, 0.165, 1.0);
uniform vec4 dust_highlight : source_color = vec4(0.46, 0.33, 0.25, 1.0);
uniform vec4 wind_streak_col : source_color = vec4(0.84, 0.92, 0.98, 1.0);
uniform vec2 wind_dir = vec2(0.0, 1.0);
uniform float wind_visual_intensity : hint_range(0.0, 1.0) = 0.0;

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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.02;
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;

	// Natural horizontal wind-scoured canyon sandstone strata (zero square tiles!)
	float strata = fbm(vec2(wp.x * 0.16, wp.y * 0.52) + vec2(2.3, 5.1));
	float grit = fbm(wp * 0.85 + vec2(13.1, 4.7));
	vec3 col = mix(rock_dark.rgb, rock_mid.rgb, smoothstep(0.28, 0.72, strata));
	col = mix(col, dust_highlight.rgb, smoothstep(0.56, 0.84, grit) * 0.45);

	// Cliff shadow darkening near North/South sheer canyon walls
	float z_edge = abs(wp.y) / max(arena_half_size.y, 1.0);
	float cliff_ao = 1.0 - smoothstep(0.76, 1.0, z_edge) * 0.46;
	col *= cliff_ao;

	// Delicate translucent silver-ochre wind wisps sweeping smoothly across canyon floor (never overpowering projectiles!)
	float streak = 0.0;
	if (wind_visual_intensity > 0.01) {
		vec2 w_scroll = wp - wind_dir * TIME * (10.0 + 8.0 * wind_visual_intensity);
		float band = fbm(vec2(w_scroll.x * 2.4, w_scroll.y * 0.18));
		float fine = vnoise(vec2(w_scroll.x * 5.2, w_scroll.y * 0.32));
		streak = smoothstep(0.68, 0.88, band * 0.65 + fine * 0.35) * wind_visual_intensity;
		col = mix(col, wind_streak_col.rgb, streak * 0.22);
	}

	ALBEDO = col;
	ROUGHNESS = 0.88;
	METALLIC = 0.04;
	EMISSION = wind_streak_col.rgb * streak * 0.12;
}
