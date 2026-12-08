shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

// Drifting Sumi-e Night Mist Shader
// Dual-layer counter-scrolling ink-wash clouds with soft radial/edge falloff.

uniform sampler2D mist_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 mist_color : source_color = vec4(0.32, 0.44, 0.58, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.24;
uniform vec2 scroll_a = vec2(0.014, 0.008);
uniform vec2 scroll_b = vec2(-0.010, 0.012);
uniform float uv_scale = 2.0;
uniform float radial_fade : hint_range(0.0, 1.0) = 0.45;

void fragment() {
	vec2 uv1 = UV * uv_scale + TIME * scroll_a;
	vec2 uv2 = UV * (uv_scale * 1.45) + TIME * scroll_b + vec2(0.37, 0.61);
	float m1 = texture(mist_tex, uv1).a;
	float m2 = texture(mist_tex, uv2).a;
	float cloud = smoothstep(0.18, 0.85, m1 * 0.62 + m2 * 0.52);

	// Optional soft circular fade so mist sheets never show hard rectangle corners
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	float r = length(centered);
	float edge_fade = 1.0 - smoothstep(1.0 - radial_fade, 1.0, r);

	ALBEDO = mist_color.rgb;
	ALPHA = clamp(cloud * edge_fade * opacity, 0.0, 0.85);
}
