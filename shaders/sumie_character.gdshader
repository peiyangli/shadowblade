shader_type spatial;
render_mode diffuse_toon, specular_schlick_ggx;

// Refined Dark Sumi-e 3D Character Shader (v4):
// Supports multi-material PBR textures (Albedo pattern + Normal map), 1:1 Face/Mask painted UV mode,
// clean faction dye compatibility, rich 3-step sumi-e ink shading, and zero HDR bloom blowout.

uniform vec4 base_color : source_color = vec4(0.14, 0.22, 0.26, 1.0);
uniform vec4 rim_color : source_color = vec4(0.52, 0.78, 0.88, 1.0);
uniform vec4 ink_edge_color : source_color = vec4(0.025, 0.032, 0.048, 1.0);
uniform float rim_strength : hint_range(0.0, 1.5) = 0.16;
uniform float rim_power : hint_range(1.0, 8.0) = 4.2;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.72;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.08;
uniform float emission_boost : hint_range(0.0, 1.5) = 0.0;
uniform float ink_gradient_strength : hint_range(0.0, 0.5) = 0.14;

uniform sampler2D cloth_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_cloth_tex = false;
uniform vec2 uv_scale = vec2(4.0, 4.0);
uniform float tex_strength : hint_range(0.0, 1.0) = 0.85;
uniform bool face_tex_mode = false;

uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool use_normal_tex = false;
uniform float normal_scale : hint_range(0.0, 2.0) = 0.75;

varying float v_local_y;

void vertex() {
	v_local_y = VERTEX.y;
}

void fragment() {
	vec2 uv_t = face_tex_mode ? UV : (UV * uv_scale);
	vec3 col;

	if (face_tex_mode && use_cloth_tex) {
		// Direct 1:1 painted character face / mask texture (preserves eyes, ink brows, markings cleanly)
		vec4 face_s = texture(cloth_tex, uv_t);
		col = face_s.rgb * 0.84;
	} else {
		// Compress peak albedo slightly so white silk/hair/gold never clips into HDR bloom
		col = base_color.rgb * 0.82;
		if (use_cloth_tex) {
			vec3 tex_rgb = texture(cloth_tex, uv_t).rgb;
			// Modulate centered around mid-grey (0.55) so textures add crisp woven/lacquer/bamboo detail
			// while preserving faction dye hues and lifting dark armor legibility!
			vec3 detail = mix(vec3(1.0), tex_rgb * 1.48 + vec3(0.06), tex_strength);
			col *= clamp(detail, vec3(0.42), vec3(1.32));
		}
		// Subtle sumi-e ink-wash tonal gradient along local height
		float grad = clamp(v_local_y * 1.35 + 0.55, 0.0, 1.0);
		col *= mix(1.0 - ink_gradient_strength, 1.0 + ink_gradient_strength * 0.18, grad);
	}

	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, uv_t).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}

	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, rim_power);
	// Crisp inner ink contour band bordering a fine controlled moonlight edge
	float ink_band = smoothstep(0.16, 0.36, fresnel) * (1.0 - smoothstep(0.48, 0.74, fresnel));
	float ink_amt = face_tex_mode ? 0.22 : 0.36;
	col = mix(col, ink_edge_color.rgb, ink_band * ink_amt);

	ALBEDO = col;
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val * 0.52;

	vec3 rim_emit = rim_color.rgb * smoothstep(0.46, 0.94, fresnel) * rim_strength;
	vec3 shadow_fill = col * (face_tex_mode ? 0.22 : 0.17);
	EMISSION = min(rim_emit + shadow_fill + base_color.rgb * emission_boost, vec3(0.74));
}

void light() {
	// 3-step sumi-e cel shading ramp; carefully scaled so multiple shrine lights never blow out into bloom
	float ndl = dot(NORMAL, LIGHT);
	float band = mix(0.28, 1.0, smoothstep(-0.14, 0.14, ndl) * 0.56 + smoothstep(0.38, 0.64, ndl) * 0.44);
	float att = mix(0.30, 1.0, ATTENUATION);
	vec3 diff = ALBEDO * LIGHT_COLOR * band * att * 0.56;
	DIFFUSE_LIGHT += min(diff, vec3(0.66));

	if (metallic_val > 0.20 || roughness_val < 0.45) {
		vec3 half_v = normalize(LIGHT + VIEW);
		float ndh = clamp(dot(NORMAL, half_v), 0.0, 1.0);
		float spec_pow = mix(18.0, 68.0, 1.0 - roughness_val);
		float spec_step = smoothstep(0.55, 0.82, pow(ndh, spec_pow));
		float spec_scale = clamp(metallic_val * 0.40 + (0.45 - min(roughness_val, 0.45)) * 0.32, 0.0, 0.36);
		SPECULAR_LIGHT += min(LIGHT_COLOR * spec_step * spec_scale * att, vec3(0.40));
	}
}
