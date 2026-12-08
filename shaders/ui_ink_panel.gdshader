shader_type canvas_item;

// Procedural Sumi-e UI Surface Shader
// mode 0 = Washi ink-wash panel (subtle rice-paper fibers, edge ink mist, top gold sheen)
// mode 1 = Main menu left-to-right organic ink-wash curtain (drifting wisps, feathered brush right edge)
// mode 2 = Horizontal katana slash banner (feathered top/bottom ink brush band + razor flash lines)

uniform int mode = 0;
uniform vec4 ink_top : source_color = vec4(0.065, 0.078, 0.105, 0.92);
uniform vec4 ink_bottom : source_color = vec4(0.035, 0.042, 0.058, 0.95);
uniform vec4 accent_color : source_color = vec4(0.78, 0.65, 0.40, 1.0);
uniform float grain_strength : hint_range(0.0, 0.15) = 0.042;
uniform float mist_speed : hint_range(0.0, 1.0) = 0.18;
uniform float reveal : hint_range(0.0, 1.0) = 1.0;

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
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * vnoise(p);
		p *= 2.07;
		amp *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * mist_speed;

	// Fine washi paper fiber + organic ink cloud noise
	float paper = vnoise(uv * vec2(90.0, 55.0)) * 0.55 + vnoise(uv * vec2(260.0, 140.0)) * 0.45;
	float cloud = fbm(uv * vec2(3.6, 2.8) + vec2(t * 0.35, -t * 0.22));
	float cloud2 = fbm(uv * vec2(7.2, 5.4) + vec2(-t * 0.28, t * 0.19));

	vec4 base = mix(ink_top, ink_bottom, clamp(uv.y * 0.85 + uv.x * 0.15, 0.0, 1.0));
	// Subtle ink-wash density variation
	base.rgb += (paper - 0.5) * grain_strength;
	base.rgb = mix(base.rgb, base.rgb * 1.28 + accent_color.rgb * 0.05, smoothstep(0.45, 0.88, cloud) * 0.32);

	if (mode == 0) {
		// Framed Washi Ink Panel
		float edge_x = min(uv.x, 1.0 - uv.x);
		float edge_y = min(uv.y, 1.0 - uv.y);
		float edge_d = min(edge_x, edge_y);
		// Subtle warm-gold top rim glow
		float top_sheen = exp(-uv.y * 9.0) * (0.45 + 0.55 * sin(uv.x * 3.14159));
		base.rgb += accent_color.rgb * top_sheen * 0.11;
		// Subtle darker vignette near panel edges
		float vig = smoothstep(0.0, 0.14, edge_d);
		base.rgb *= mix(0.84, 1.0, vig);
		COLOR = vec4(base.rgb, base.a * reveal);
	} else if (mode == 1) {
		// Main Menu Left Ink Curtain: solid ink on left, painterly brush-fade toward right
		float brush_edge = 0.66 + (cloud - 0.5) * 0.22 + (cloud2 - 0.5) * 0.10;
		float alpha_mask = 1.0 - smoothstep(brush_edge - 0.34, brush_edge + 0.18, uv.x);
		// Soft vertical drifting ink smoke accents
		float wisp = smoothstep(0.42, 0.82, cloud2) * (1.0 - uv.x) * 0.16;
		vec3 col = base.rgb + accent_color.rgb * wisp * 0.22;
		// Slight crimson/gold vertical mist glow along left margin
		float left_glow = exp(-uv.x * 8.0) * 0.08;
		col += accent_color.rgb * left_glow;
		COLOR = vec4(col, base.a * alpha_mask * reveal);
	} else {
		// Mode 2: Full-width Sumi-e Slash Banner (Ready / Round Result)
		float vert_dist = abs(uv.y - 0.5) * 2.0; // 0 at center, 1 at top/bottom edges
		float brush_jag = (cloud2 - 0.5) * 0.18;
		float band = 1.0 - smoothstep(0.70 + brush_jag, 0.98 + brush_jag, vert_dist);
		// Horizontal wipe reveal from center outward
		float horiz_dist = abs(uv.x - 0.5) * 2.0;
		float horiz_fade = 1.0 - smoothstep(max(0.02, reveal * 0.82), max(0.05, reveal * 1.05), horiz_dist);
		// Crisp glowing katana slash borders near top and bottom of band
		float line_pos = abs(vert_dist - 0.74);
		float blade_line = exp(-line_pos * 55.0) * (1.0 - smoothstep(0.45, 1.0, horiz_dist));
		// Center subtle radial ink glow
		float center_glow = exp(-horiz_dist * 2.2) * (1.0 - vert_dist) * 0.16;
		vec3 col = base.rgb + accent_color.rgb * (blade_line * 0.95 + center_glow);
		float out_a = clamp(band * base.a + blade_line * 0.85, 0.0, 1.0) * horiz_fade;
		COLOR = vec4(col, out_a);
	}
}
