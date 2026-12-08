shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_schlick_ggx;

// Stylized Sumi-e Red Maple Foliage Card Shader
// Crisp alpha-cutout momiji clusters with gentle nocturnal wind sway and lantern/moonlight rim tint.

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap;
uniform vec4 tint_color : source_color = vec4(1.0, 0.92, 0.88, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.42, 0.24, 1.0);
uniform float rim_strength : hint_range(0.0, 1.5) = 0.28;
uniform float sway_amount : hint_range(0.0, 0.4) = 0.085;
uniform float sway_speed : hint_range(0.0, 5.0) = 1.6;
uniform float alpha_cut : hint_range(0.1, 0.9) = 0.38;

void vertex() {
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float phase = wpos.x * 0.55 + wpos.z * 0.45 + TIME * sway_speed;
	float top_weight = clamp(1.0 - UV.y, 0.0, 1.0);
	VERTEX.x += sin(phase) * sway_amount * top_weight;
	VERTEX.z += cos(phase * 0.83) * sway_amount * 0.65 * top_weight;
}

void fragment() {
	vec4 tex = texture(leaf_tex, UV);
	if (tex.a < alpha_cut) {
		discard;
	}
	vec3 col = tex.rgb * tint_color.rgb;
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.2);
	ALBEDO = col;
	ROUGHNESS = 0.78;
	METALLIC = 0.0;
	EMISSION = col * 0.14 + rim_color.rgb * rim * rim_strength;
}
