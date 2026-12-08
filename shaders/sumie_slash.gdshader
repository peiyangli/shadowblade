shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

// Calligraphy Sumi-e Katana Slash Arc Shader (matched strictly to 1.8m / 100 deg melee hitbox).

uniform sampler2D slash_tex : source_color, filter_linear_mipmap;
uniform vec4 core_color : source_color = vec4(0.98, 0.96, 0.90, 1.0);
uniform vec4 edge_color : source_color = vec4(0.32, 0.78, 0.86, 1.0);
uniform float sweep_progress : hint_range(0.0, 1.0) = 0.65;
uniform float glow_strength : hint_range(0.5, 4.0) = 2.4;

void fragment() {
	vec4 tex = texture(slash_tex, UV);
	// Wipe trail smoothly across active window without extending past hitbox
	float trail_mask = smoothstep(max(0.0, sweep_progress - 0.85), sweep_progress, UV.x) * (1.0 - smoothstep(sweep_progress + 0.04, sweep_progress + 0.16, UV.x));
	float alpha = tex.a * max(trail_mask, 0.35) * (1.0 - smoothstep(0.88, 1.0, sweep_progress) * 0.55);
	vec3 col = mix(edge_color.rgb, core_color.rgb, smoothstep(0.35, 0.85, UV.y));
	ALBEDO = col * glow_strength;
	ALPHA = clamp(alpha, 0.0, 0.95);
}
