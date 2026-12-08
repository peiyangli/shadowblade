shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Glacial Deep-Blue Cracked Frozen Lake Shader for "镜冰寒潭"
// Pure circular alpine lake: dark abyssal indigo-blue depth under translucent mirror ice,
// crisp frost-white procedural Voronoi ice fracture webs, and snow-dusted rocky shoreline rim!

uniform float lake_radius = 12.0;
uniform vec4 abyss_ice : source_color = vec4(0.075, 0.145, 0.245, 1.0);
uniform vec4 mid_ice : source_color = vec4(0.16, 0.30, 0.44, 1.0);
uniform vec4 frost_rim : source_color = vec4(0.56, 0.66, 0.78, 1.0);
uniform vec4 crack_color : source_color = vec4(0.76, 0.90, 1.0, 1.0);

varying vec3 v_world_pos;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash22(i).x;
	float b = hash22(i + vec2(1.0, 0.0)).x;
	float c = hash22(i + vec2(0.0, 1.0)).x;
	float d = hash22(i + vec2(1.0, 1.0)).x;
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Voronoi edge distance for sharp authentic glacial ice cracks!
float voronoi_edge(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	vec2 mg, mr;
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
			}
		}
	}
	md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 o = hash22(n + g);
			vec2 r = g + o - f;
			if (dot(mr - r, mr - r) > 0.0001) {
				md = min(md, dot(0.5 * (mr + r), normalize(r - mr)));
			}
		}
	}
	return md;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	float r_norm = length(wp) / max(lake_radius, 1.0);

	// Deep abyssal lake center lightening slightly toward frosted snowy shore
	float depth_n = vnoise(wp * 0.24 + vec2(4.2, 8.1));
	float snow_drift = smoothstep(0.68, 0.96, r_norm + (depth_n - 0.5) * 0.16);
	vec3 col = mix(abyss_ice.rgb, mid_ice.rgb, clamp(r_norm * 0.65 + depth_n * 0.45, 0.0, 1.0));

	// Two scales of sharp crystalline ice fracture webs
	float c1 = 1.0 - smoothstep(0.008, 0.042, voronoi_edge(wp * 0.34));
	float c2 = 1.0 - smoothstep(0.006, 0.030, voronoi_edge(wp * 0.85 + vec2(7.3, 2.1)));
	float crack_mask = clamp(c1 * 0.80 + c2 * 0.38, 0.0, 1.0) * (1.0 - snow_drift * 0.7);
	col = mix(col, crack_color.rgb, crack_mask * 0.78);

	// Frosted snow shoreline transition around circular rim
	col = mix(col, frost_rim.rgb, snow_drift * 0.72);

	// Subtle cool moonlit glint across mirror ice
	float sheen = smoothstep(0.58, 0.92, vnoise(wp * 0.45 + vec2(TIME * 0.03, -TIME * 0.02)));
	ALBEDO = col;
	ROUGHNESS = mix(0.10, 0.78, snow_drift);
	METALLIC = mix(0.32, 0.04, snow_drift);
	EMISSION = crack_color.rgb * (crack_mask * 0.22 + sheen * 0.08 * (1.0 - snow_drift));
}
