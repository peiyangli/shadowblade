shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

// Stylized Dark Sumi-e Faction Contact Shadow Blob:
// Deep sumi ink core surrounded by a crisp feathered faction-colored ink aura
// so players immediately identify allies vs enemies on every arena surface from 55-deg top-down view.

uniform vec4 core_ink_color : source_color = vec4(0.02, 0.025, 0.035, 0.78);
uniform vec4 faction_tint_color : source_color = vec4(0.22, 0.86, 0.92, 1.0);
uniform float tint_strength : hint_range(0.0, 1.0) = 0.82;
uniform float overall_alpha : hint_range(0.0, 1.0) = 0.86;
uniform float is_player_glow : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	// Subtle organic brush-stroke wobble around shadow rim
	float ang = atan(p.y, p.x);
	float wobble = sin(ang * 5.0) * 0.025 + cos(ang * 3.0) * 0.020;
	float r = length(p) + wobble;

	// Deep ink center (0..0.52), faction-dyed ink bleed halo (0.44..0.95)
	float core_mask = 1.0 - smoothstep(0.32, 0.62, r);
	float halo_mask = smoothstep(0.28, 0.62, r) * (1.0 - smoothstep(0.68, 0.98, r));
	float outer_fade = 1.0 - smoothstep(0.76, 1.0, r);

	vec3 col = mix(core_ink_color.rgb, faction_tint_color.rgb * 0.92, halo_mask * tint_strength);
	// Slight bright inner ring accent for local player so you never lose track of yourself in 6-ninja chaos
	float player_ring = smoothstep(0.56, 0.63, r) * (1.0 - smoothstep(0.65, 0.72, r)) * is_player_glow;
	col = mix(col, vec3(1.0, 0.94, 0.70), player_ring * 0.75);

	float alpha = clamp(core_mask * core_ink_color.a + halo_mask * (0.46 + 0.34 * tint_strength) + player_ring * 0.55, 0.0, 0.95);
	alpha *= outer_fade * overall_alpha;

	if (alpha < 0.01) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
