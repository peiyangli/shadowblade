shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Edo Mansion Indoor Woven Tatami & Dark Lacquer Wood Corridor Floor Shader
// Completely replaces stone tiles with warm candlelit woven rush Tatami mats (2:1 layout with dark brocade borders)
// in the 4 corner rooms & central hall, framed by dark polished hardwood engawa corridors!

uniform vec2 arena_half_size = vec2(11.0, 11.0);
uniform vec4 tatami_warm : source_color = vec4(0.46, 0.38, 0.23, 1.0);
uniform vec4 tatami_cool : source_color = vec4(0.39, 0.33, 0.20, 1.0);
uniform vec4 heri_border : source_color = vec4(0.08, 0.09, 0.11, 1.0);
uniform vec4 wood_color : source_color = vec4(0.16, 0.095, 0.068, 1.0);
uniform vec4 wood_grain : source_color = vec4(0.10, 0.055, 0.040, 1.0);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	vec2 awp = abs(wp);

	// Outer engawa wood veranda (|x|>8.3 or |z|>8.3) + inner hallway strips around +-4.4 framing the 4 Tatami rooms!
	bool is_outer_wood = (awp.x > 8.35 || awp.y > 8.35);
	bool is_cross_corridor = (abs(awp.x - 4.4) < 0.48 || abs(awp.y - 4.4) < 0.48);
	bool is_wood = is_outer_wood || is_cross_corridor;

	vec3 col;
	float rough;
	float metal = 0.04;

	if (is_wood) {
		// Polished Edo dark lacquer timber floorboards with subtle plank seams
		float plank_coord = (awp.x > awp.y) ? wp.x * 2.8 : wp.y * 2.8;
		float plank_idx = floor(plank_coord);
		float seam = 1.0 - smoothstep(0.0, 0.065, abs(fract(plank_coord) - 0.5) * 2.0);
		float grain = sin((wp.x * 16.0 + wp.y * 2.2) + hash21(vec2(plank_idx, 1.0)) * 12.0) * 0.5 + 0.5;
		float plank_var = mix(0.88, 1.12, hash21(vec2(plank_idx, 7.3)));
		col = mix(wood_grain.rgb, wood_color.rgb, 0.55 + 0.45 * grain) * plank_var;
		col *= (1.0 - seam * 0.42);
		rough = 0.36;
		metal = 0.12;
	} else {
		// Authentic alternating 2:1 Japanese Tatami mats with fine woven rush lines & dark cloth heri borders
		vec2 cell_sz = vec2(2.2, 1.1);
		vec2 tc = wp / cell_sz;
		vec2 cid = floor(tc);
		vec2 f = fract(tc);
		float checker = mod(cid.x + cid.y, 2.0);

		// Fine woven igusa rush stripes alternating orientation
		float weave = checker > 0.5 ? sin(wp.x * 68.0) : sin(wp.y * 68.0);
		float mat_tint = mix(0.92, 1.08, hash21(cid * 3.7));
		vec3 base_t = mix(tatami_cool.rgb, tatami_warm.rgb, checker * 0.65 + 0.35 * (weave * 0.5 + 0.5)) * mat_tint;

		// Dark silk cloth heri border along mat edges
		vec2 edge_d = min(f, vec2(1.0) - f);
		float border_x = 1.0 - smoothstep(0.025, 0.045, edge_d.x);
		float border_y = 1.0 - smoothstep(0.045, 0.080, edge_d.y);
		float border_m = max(border_x, border_y);
		col = mix(base_t, heri_border.rgb, border_m * 0.92);
		rough = mix(0.84, 0.62, border_m);
	}

	// Subtle warm candlelight falloff toward outer walls
	float edge_n = max(awp.x / max(arena_half_size.x, 1.0), awp.y / max(arena_half_size.y, 1.0));
	float wall_ao = 1.0 - smoothstep(0.84, 1.0, edge_n) * 0.36;
	col *= wall_ao;

	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
}
