shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

// Dark Sumi-e 3D Fog of War Shader
// Projects camera view ray from elevated veil plane onto character-focus height (y=0.72m)
// so fog edges align pixel-accurately with walls, hanging curtains, bushes, and characters
// under the -55 deg orthographic camera while veiling unseen terrain & structures cleanly!

uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform sampler2D mist_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 map_half_size = vec2(12.0, 12.0);
uniform float fog_enabled = 1.0;
uniform vec4 fog_dark_color : source_color = vec4(0.014, 0.020, 0.032, 1.0);
uniform vec4 fog_explored_color : source_color = vec4(0.025, 0.036, 0.056, 1.0);
uniform vec4 fog_edge_ink : source_color = vec4(0.09, 0.14, 0.21, 1.0);
uniform float unexplored_alpha : hint_range(0.0, 1.0) = 0.90;
uniform float explored_alpha : hint_range(0.0, 1.0) = 0.56;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (fog_enabled < 0.5) {
		ALPHA = 0.0;
		ALBEDO = vec3(0.0);
	} else {
		// Intersect orthographic camera ray with ground/torso plane y = 0.72m for 1:1 shadow alignment
		vec3 cam_fwd = normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
		float denom = min(cam_fwd.y, -0.15);
		float t_hit = (0.72 - v_world_pos.y) / denom;
		vec2 g_xz = v_world_pos.xz + cam_fwd.xz * t_hit;

		vec2 uv_map = (g_xz + map_half_size) / max(map_half_size * 2.0, vec2(1.0));
		bool outside_map = (uv_map.x < 0.0 || uv_map.x > 1.0 || uv_map.y < 0.0 || uv_map.y > 1.0);

		// Organic swirling sumi-e ink-wash texture for living fog edge & dark cloud depth
		vec2 w_uv1 = g_xz * 0.052 + vec2(TIME * 0.011, TIME * 0.006);
		vec2 w_uv2 = g_xz * 0.078 + vec2(-TIME * 0.008, TIME * 0.013) + vec2(0.41, 0.23);
		float m1 = texture(mist_tex, w_uv1).a;
		float m2 = texture(mist_tex, w_uv2).a;
		float ink_cloud = smoothstep(0.14, 0.86, m1 * 0.58 + m2 * 0.54);

		// Subtle world-space UV distortion only near the visibility boundary for brushstroke softness
		vec2 jitter = (vec2(m1, m2) - vec2(0.5)) * 0.014;
		vec2 sample_uv = clamp(uv_map + jitter, vec2(0.002), vec2(0.998));
		vec2 fog_rg = texture(fog_tex, sample_uv).rg;
		float vis = outside_map ? 0.0 : fog_rg.r;
		float explored = outside_map ? 0.0 : fog_rg.g;

		// Soft outer-margin fade just outside arena perimeter so scenery frames gracefully
		vec2 edge_dist = max(abs(g_xz) - map_half_size, vec2(0.0));
		float out_fade = clamp(length(edge_dist) / 3.2, 0.0, 1.0);
		vis = mix(vis, 0.0, out_fade);
		explored = mix(explored, 0.0, out_fade);

		// Smooth visibility curve & swirling brushstroke rim transition
		float vis_smooth = smoothstep(0.10, 0.88, vis + (ink_cloud - 0.5) * 0.14);
		float exp_smooth = smoothstep(0.08, 0.72, explored);

		// Base opacity: unexplored deep ink -> explored dim memory -> live vision clear
		float hidden_alpha = mix(unexplored_alpha, explored_alpha, exp_smooth);
		float final_alpha = hidden_alpha * (1.0 - vis_smooth);

		// Subtle moonlit ink swirl highlights along the boundary of sight
		float boundary_band = clamp(4.0 * vis_smooth * (1.0 - vis_smooth), 0.0, 1.0);
		vec3 base_col = mix(fog_dark_color.rgb, fog_explored_color.rgb, exp_smooth);
		vec3 swirl_col = mix(base_col, fog_edge_ink.rgb, ink_cloud * 0.45 + boundary_band * 0.35);

		ALBEDO = swirl_col;
		ALPHA = clamp(final_alpha, 0.0, 0.94);
	}
}
