shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

// Dark Sumi-e sculpted terrain shader (multi-weight blending + BasePlane chunk cutout + projected brush ring):
// - Vertex COLOR = (w_grass, w_dirt, w_ice, w_shallow_water)
// - Vertex UV2.x = w_wood  (w_stone = max(0, 1 - w_grass - w_dirt - w_ice - w_water - w_wood))
// - Vertex UV2.y = steepness ratio (0=flat, 1=at or above max walkable slope -> cliff rock + ink rim)
// - Vertex UV.x  = underwater depth factor (0=dry, 1=deep submerged bed)
// - Vertex UV.y  = 1.0 for streaming TerrainBasePlane, 0.0 for materialized terrain chunks
uniform float u_slope_heatmap_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float u_contour_strength : hint_range(0.0, 1.0) = 0.24;

// Streaming BasePlane cutout mask (prevents flat horizon plane from occluding lowered pits/rivers)
uniform float u_chunk_mask_enabled = 0.0;
uniform sampler2D u_chunk_mask : filter_nearest, repeat_disable;
uniform vec2 u_terrain_origin = vec2(0.0, 0.0);
uniform float u_chunk_world_size = 16.0;
uniform vec2 u_chunk_grid_size = vec2(1.0, 1.0);

// Editor ground-projected brush cursor & falloff preview (zero overhead when u_brush_active = 0)
uniform float u_brush_active = 0.0;
uniform vec2 u_brush_center = vec2(0.0, 0.0);
uniform int u_brush_mirror_count = 0;
uniform vec2 u_brush_mirror_0 = vec2(0.0, 0.0);
uniform vec2 u_brush_mirror_1 = vec2(0.0, 0.0);
uniform vec2 u_brush_mirror_2 = vec2(0.0, 0.0);
uniform float u_brush_radius = 3.0;
uniform int u_brush_falloff_type = 0; // 0=smooth, 1=gaussian, 2=linear, 3=flat
uniform vec3 u_brush_color = vec3(0.95, 0.80, 0.34);

varying vec3 v_world_pos;
varying vec4 v_surf_w1; // (grass, dirt, ice, water)
varying float v_surf_wood;
varying float v_steepness;
varying float v_submerge;
varying float v_is_base_plane;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_surf_w1 = COLOR;
	v_surf_wood = UV2.x;
	v_steepness = UV2.y;
	v_submerge = UV.x;
	v_is_base_plane = UV.y;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i + vec2(0.0, 0.0)), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float eval_falloff_preview(float nd, int ftype) {
	float d = clamp(nd, 0.0, 1.0);
	if (d >= 1.0) {
		return 0.0;
	}
	if (ftype == 1) {
		return exp(-4.5 * d * d);
	} else if (ftype == 2) {
		return 1.0 - d;
	} else if (ftype == 3) {
		return 1.0;
	}
	float t = 1.0 - d;
	return t * t * (3.0 - 2.0 * t);
}

vec4 eval_brush_overlay(vec2 xz, vec2 center, float radius, int ftype, vec3 col) {
	vec2 delta = xz - center;
	float dist = length(delta);
	float safe_r = max(0.25, radius);
	float edge_w = max(fwidth(dist) * 1.65, clamp(safe_r * 0.024, 0.045, 0.35));
	if (dist > safe_r + edge_w * 2.5) {
		return vec4(0.0);
	}

	// Outer crisp ring at dist == safe_r
	float outer_ring = 1.0 - smoothstep(edge_w * 0.45, edge_w * 1.45, abs(dist - safe_r));

	// Half-strength inner falloff ring (shows exact Smooth/Gaussian/Linear/Flat profile)
	float inner_ratio = 0.50;
	if (ftype == 1) {
		inner_ratio = 0.392; // exp(-4.5 * 0.392^2) ~= 0.50
	} else if (ftype == 2) {
		inner_ratio = 0.50;
	} else if (ftype == 3) {
		inner_ratio = 0.92;
	}
	float inner_r = safe_r * inner_ratio;
	float inner_ring = (1.0 - smoothstep(edge_w * 0.35, edge_w * 1.15, abs(dist - inner_r))) * 0.52;

	// Soft falloff interior tint
	float nd = dist / safe_r;
	float fo = eval_falloff_preview(nd, ftype);
	float fill_alpha = fo * 0.13 * step(dist, safe_r);

	// Center crosshair
	float cross_len = clamp(safe_r * 0.16, 0.18, 1.2);
	float cross_w = max(edge_w * 0.55, 0.03);
	float cx_line = (1.0 - smoothstep(cross_w * 0.5, cross_w * 1.4, abs(delta.x))) * step(abs(delta.y), cross_len);
	float cz_line = (1.0 - smoothstep(cross_w * 0.5, cross_w * 1.4, abs(delta.y))) * step(abs(delta.x), cross_len);
	float cross_alpha = max(cx_line, cz_line) * 0.72;

	float alpha = clamp(max(max(outer_ring * 0.92, inner_ring), max(fill_alpha, cross_alpha)), 0.0, 0.95);
	vec3 out_col = mix(col, vec3(1.0, 0.97, 0.88), outer_ring * 0.25 + cross_alpha * 0.35);
	return vec4(out_col, alpha);
}

void fragment() {
	// Cut out materialized chunk regions from the flat streaming horizon plane
	if (v_is_base_plane > 0.5 && u_chunk_mask_enabled > 0.5) {
		vec2 rel = (v_world_pos.xz - u_terrain_origin) / max(0.01, u_chunk_world_size);
		ivec2 cidx = ivec2(floor(rel));
		ivec2 gsz = ivec2(u_chunk_grid_size);
		if (cidx.x >= 0 && cidx.y >= 0 && cidx.x < gsz.x && cidx.y < gsz.y) {
			float occupied = texelFetch(u_chunk_mask, cidx, 0).r;
			if (occupied > 0.5) {
				discard;
			}
		}
	}

	float grain = value_noise(v_world_pos.xz * 1.45) * 0.65 + value_noise(v_world_pos.xz * 4.2) * 0.35;
	vec3 stone_col = mix(vec3(0.15, 0.16, 0.18), vec3(0.24, 0.25, 0.27), grain);
	vec3 grass_col = mix(vec3(0.11, 0.17, 0.13), vec3(0.18, 0.26, 0.19), grain);
	vec3 dirt_col  = mix(vec3(0.19, 0.15, 0.12), vec3(0.29, 0.23, 0.18), grain);
	vec3 ice_col   = mix(vec3(0.32, 0.45, 0.56), vec3(0.54, 0.68, 0.78), grain);
	vec3 water_bed = mix(vec3(0.05, 0.09, 0.12), vec3(0.09, 0.15, 0.19), grain);
	vec3 wood_col  = mix(vec3(0.22, 0.16, 0.11), vec3(0.33, 0.24, 0.16), grain);

	// True multi-material weighted blending (zero rainbow interpolation artifacts!)
	float w_grass = max(0.0, v_surf_w1.r);
	float w_dirt  = max(0.0, v_surf_w1.g);
	float w_ice   = max(0.0, v_surf_w1.b);
	float w_water = max(0.0, v_surf_w1.a);
	float w_wood  = max(0.0, v_surf_wood);
	float w_stone = max(0.0, 1.0 - (w_grass + w_dirt + w_ice + w_water + w_wood));

	// Subtle ink-grain edge modulation so surface transitions look hand-brushed
	float edge_jitter = (grain - 0.5) * 0.18;
	w_stone = max(0.0, w_stone + edge_jitter * step(0.001, w_stone) * step(w_stone, 0.999));
	w_grass = max(0.0, w_grass + edge_jitter * step(0.001, w_grass) * step(w_grass, 0.999));
	w_dirt  = max(0.0, w_dirt  - edge_jitter * step(0.001, w_dirt)  * step(w_dirt, 0.999));
	w_ice   = max(0.0, w_ice   + edge_jitter * step(0.001, w_ice)   * step(w_ice, 0.999));
	w_water = max(0.0, w_water - edge_jitter * step(0.001, w_water) * step(w_water, 0.999));
	w_wood  = max(0.0, w_wood  + edge_jitter * step(0.001, w_wood)  * step(w_wood, 0.999));

	float w_sum = max(0.0001, w_stone + w_grass + w_dirt + w_ice + w_water + w_wood);
	w_stone /= w_sum;
	w_grass /= w_sum;
	w_dirt  /= w_sum;
	w_ice   /= w_sum;
	w_water /= w_sum;
	w_wood  /= w_sum;

	vec3 base_col = stone_col * w_stone + grass_col * w_grass + dirt_col * w_dirt + ice_col * w_ice + water_bed * w_water + wood_col * w_wood;
	float rough = 0.86 * w_stone + 0.92 * w_grass + 0.90 * w_dirt + 0.22 * w_ice + 0.45 * w_water + 0.78 * w_wood;
	float metal = 0.02 + 0.10 * w_ice;

	// Subtle ink height contour rings every 1.0m
	float h_frac = abs(fract(v_world_pos.y + 0.5) - 0.5);
	float contour = 1.0 - smoothstep(0.015, 0.055, h_frac);
	base_col = mix(base_col, base_col * 0.62, contour * u_contour_strength);

	// Steep cliff ink rock blending when approaching or exceeding max walkable slope
	float cliff_mask = smoothstep(0.68, 1.0, v_steepness);
	vec3 cliff_col = mix(vec3(0.07, 0.08, 0.10), vec3(0.14, 0.15, 0.18), grain);
	base_col = mix(base_col, cliff_col, cliff_mask);
	// Bright ink-chalk rim right along the walkability boundary (steepness ~ 0.85..1.0)
	float rim_band = smoothstep(0.76, 0.92, v_steepness) * (1.0 - smoothstep(0.95, 1.12, v_steepness));
	base_col += vec3(0.16, 0.15, 0.13) * rim_band;
	rough = mix(rough, 0.94, cliff_mask);

	// Darken submerged basin floor
	base_col = mix(base_col, water_bed * 0.72, clamp(v_submerge, 0.0, 1.0));

	// Optional Editor Slope Heatmap Overlay (green=flat, amber=near limit, crimson=unwalkable)
	if (u_slope_heatmap_alpha > 0.001) {
		vec3 heat_col = vec3(0.18, 0.78, 0.34);
		if (v_steepness >= 0.99) {
			heat_col = vec3(0.92, 0.18, 0.16);
		} else if (v_steepness >= 0.72) {
			heat_col = mix(vec3(0.95, 0.76, 0.18), vec3(0.92, 0.18, 0.16), (v_steepness - 0.72) / 0.27);
		} else {
			heat_col = mix(vec3(0.18, 0.78, 0.34), vec3(0.95, 0.76, 0.18), v_steepness / 0.72);
		}
		base_col = mix(base_col, heat_col, u_slope_heatmap_alpha);
	}

	// Ground-projected editor brush cursor ring & falloff preview (supports up to 3 symmetry mirrors)
	vec3 brush_emit = vec3(0.0);
	if (u_brush_active > 0.5) {
		vec4 bo = eval_brush_overlay(v_world_pos.xz, u_brush_center, u_brush_radius, u_brush_falloff_type, u_brush_color);
		if (bo.a > 0.001) {
			base_col = mix(base_col, bo.rgb, bo.a);
			brush_emit += bo.rgb * bo.a * 0.55;
		}
		if (u_brush_mirror_count >= 1) {
			vec4 bm0 = eval_brush_overlay(v_world_pos.xz, u_brush_mirror_0, u_brush_radius, u_brush_falloff_type, vec3(0.36, 0.84, 0.96));
			if (bm0.a > 0.001) {
				base_col = mix(base_col, bm0.rgb, bm0.a);
				brush_emit += bm0.rgb * bm0.a * 0.45;
			}
		}
		if (u_brush_mirror_count >= 2) {
			vec4 bm1 = eval_brush_overlay(v_world_pos.xz, u_brush_mirror_1, u_brush_radius, u_brush_falloff_type, vec3(0.36, 0.84, 0.96));
			if (bm1.a > 0.001) {
				base_col = mix(base_col, bm1.rgb, bm1.a);
				brush_emit += bm1.rgb * bm1.a * 0.45;
			}
		}
		if (u_brush_mirror_count >= 3) {
			vec4 bm2 = eval_brush_overlay(v_world_pos.xz, u_brush_mirror_2, u_brush_radius, u_brush_falloff_type, vec3(0.36, 0.84, 0.96));
			if (bm2.a > 0.001) {
				base_col = mix(base_col, bm2.rgb, bm2.a);
				brush_emit += bm2.rgb * bm2.a * 0.45;
			}
		}
	}

	ALBEDO = base_col;
	EMISSION = brush_emit;
	ROUGHNESS = rough;
	METALLIC = metal;
}
