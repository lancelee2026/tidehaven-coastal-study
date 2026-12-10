shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// TE-G20.1 Unified Multi-Material Coastal & Intertidal Shader (Coastal Tier).
// - Applied ONLY to coastal/intertidal/steep-cliff tiles (pure open-sea tiles use lightweight reef_substrate.gdshader).
// - Skips terrestrial texture taps on fully submerged fragments (h_above < -1.05).
// - Blends seamlessly into reef_substrate.gdshader (stone=false) at outer coast_mask perimeter.
// - Smoothly matches coastal_terrain.gdshader grass/loam palette along the narrow W.x in [21.93, 27.5] town seam.

#include "res://shaders/reef_optics.gdshaderinc"

uniform sampler2D coast_mask : filter_linear, repeat_disable;
uniform vec4 reef_grid_bounds = vec4(-112.0, -48.0, 96.0, 128.0);

uniform sampler2D grass_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D trail_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D land_rock_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D reef_sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D reef_sand_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D reef_stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D reef_stone_relief : filter_linear_mipmap_anisotropic, repeat_enable;

uniform float rain_wetness = 0.0;

varying vec3 world_point;
varying vec3 world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

vec3 triplanar_rgb(sampler2D tex, vec3 wp, vec3 wn, float sc) {
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= max(w.x + w.y + w.z, 1e-5);
	return texture(tex, wp.zy * sc).rgb * w.x
		+ texture(tex, wp.xz * sc).rgb * w.y
		+ texture(tex, wp.xy * sc).rgb * w.z;
}

vec2 triplanar_rg(sampler2D tex, vec3 wp, vec3 wn, float sc) {
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= max(w.x + w.y + w.z, 1e-5);
	return texture(tex, wp.zy * sc).rg * w.x
		+ texture(tex, wp.xz * sc).rg * w.y
		+ texture(tex, wp.xy * sc).rg * w.z;
}

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 wn = normalize(world_normal);
	vec2 p = vec2(world_point.x, -world_point.z);
	float h_above = world_point.y - waterline;
	float sub_w = 1.0 - smoothstep(-0.85, 0.20, h_above);

	// Sample editable coast_mask on exact G19 reef grid (rx = wz - 9.2, rz = 79 - wx)
	float rx = world_point.z - 9.2;
	float rz = 79.0 - world_point.x;
	vec2 uv_m = vec2(
		(rx - reef_grid_bounds.x) / max(1.0, reef_grid_bounds.z - reef_grid_bounds.x),
		(rz - reef_grid_bounds.y) / max(1.0, reef_grid_bounds.w - reef_grid_bounds.y)
	);
	vec4 m = vec4(0.0);
	if (uv_m.x >= 0.0 && uv_m.x <= 1.0 && uv_m.y >= 0.0 && uv_m.y <= 1.0) {
		m = texture(coast_mask, uv_m);
	}

	float macro_n = vnoise(p * 0.15) * 0.73 + vnoise(p * 0.57 + vec2(5.1, -3.4)) * 0.27;
	float micro_n = vnoise(p * 2.15 + vec2(-2.3, 8.7));
	float steep = clamp(1.0 - wn.y, 0.0, 1.0);

	// --- 1. Terrestrial coastal materials (skipped on deep underwater fragments where sub_w >= 0.999) ---
	vec3 dry_col = vec3(0.0);
	float dry_rough = 0.88;
	float wet = 0.0;
	float rock_w = 0.0;
	if (sub_w < 0.999) {
		vec2 turn = mat2(vec2(0.838, -0.546), vec2(0.546, 0.838)) * p;
		vec3 grass_a = texture(grass_tile, turn * 0.73).rgb;
		vec3 grass_b = texture(grass_tile, turn * 2.48 + vec2(7.2, -4.6)).rgb;
		vec3 olive_col = vec3(0.38, 0.48, 0.27);
		vec3 dry_straw = vec3(0.62, 0.59, 0.39);
		vec3 warm_loam = vec3(0.58, 0.50, 0.38);
		vec3 grass_tint = mix(olive_col, dry_straw, smoothstep(0.28, 0.76, macro_n));
		grass_tint = mix(grass_tint, warm_loam, smoothstep(0.62, 0.88, micro_n) * 0.42);
		vec3 turf = mix(grass_a, grass_b, 0.37) * grass_tint;
		turf = mix(turf, turf * 0.59 + warm_loam * 0.055, smoothstep(0.54, 0.78, macro_n + (micro_n - 0.5) * 0.18));

		vec3 beach_sand = texture(sand_tile, p * 0.63).rgb * mix(vec3(0.95, 0.89, 0.78), vec3(0.88, 0.82, 0.72), micro_n * 0.45);
		if (a01_art_weight > 0.001) {
			beach_sand *= mix(vec3(1.0), vec3(1.07, 1.04, 0.96), a01_art_weight * (1.0 - rain_wetness));
		}
		vec3 gravel = texture(trail_tile, turn * 0.92).rgb * vec3(0.86, 0.82, 0.75);
		vec3 rock_soil = texture(trail_tile, turn * 0.58 + vec2(3.1, 1.9)).rgb * vec3(0.66, 0.61, 0.54);

		float coast_jitter = (macro_n - 0.5) * 0.58 + (micro_n - 0.5) * 0.18;
		float beach_band = 1.0 - smoothstep(0.32, 1.72, h_above + coast_jitter);
		rock_w = clamp(max(m.r, smoothstep(0.18, 0.42, steep + (macro_n - 0.5) * 0.10)), 0.0, 1.0);
		float grass_w = clamp(m.g * (1.0 - beach_band * 0.85) * (1.0 - rock_w * 0.85), 0.0, 1.0);

		// Narrow W.x in [21.93, 28.5] transition along Town Ground (z in [-71, 38]) so Pelican Point & cove match coastal_terrain.gdshader continuously
		float in_town_z = smoothstep(-74.0, -70.0, world_point.z) * (1.0 - smoothstep(37.0, 41.0, world_point.z));
		float town_seam = (1.0 - smoothstep(21.93, 28.5, world_point.x)) * in_town_z;
		float slope_rock_town = smoothstep(0.14, 0.38, steep + (macro_n - 0.5) * 0.10) * (1.0 - beach_band * 0.75);

		vec3 land_rock = (rock_w > 0.01 && town_seam < 0.99)
			? triplanar_rgb(land_rock_tile, world_point, wn, 0.26) * vec3(0.86, 0.85, 0.81)
			: rock_soil;

		vec3 g20_dry = mix(beach_sand, turf, grass_w);
		g20_dry = mix(g20_dry, land_rock, rock_w * (1.0 - beach_band * 0.42));
		g20_dry = mix(g20_dry, gravel, m.b * 0.90);

		// Match coastal_terrain.gdshader palette right along W.x=21.93 (including far base_col olive warmth & ground_light AO)
		vec3 cam_w = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float near_cam = 1.0 - smoothstep(10.0, 38.0, distance(cam_w, world_point));
		vec3 town_detail = mix(turf, rock_soil, slope_rock_town * 0.78);
		town_detail = mix(town_detail, beach_sand, beach_band);
		vec3 town_far_base = mix(vec3(0.39, 0.43, 0.26), vec3(0.62, 0.58, 0.46), beach_band);
		vec3 town_match = mix(town_far_base, town_detail, mix(0.64, 0.94, near_cam)) * mix(0.86, 0.94, beach_band);

		dry_col = mix(g20_dry, town_match, town_seam);

		// Tidal shoreline wetness & rain darkening on dry land
		float wet_edge = 0.12 + 0.072 * sin(p.y * 0.85 + TIME * 1.44);
		float shore_wet = 1.0 - smoothstep(wet_edge, wet_edge + 0.56, h_above);
		wet = clamp(max(shore_wet, rain_wetness * 0.78), 0.0, 1.0);
		dry_col *= mix(1.0, mix(0.54, 0.50, a01_art_weight * shore_wet), wet);
		float swash_gloss = shore_wet * a01_art_weight * (1.0 - rain_wetness * 0.5);
		dry_rough = mix(mix(mix(0.93, 0.84, beach_band), 0.43, wet), 0.19, swash_gloss);
	}

	// --- 2. Underwater Reef Canyon materials (skipped on fully dry land where sub_w <= 0.001) ---
	vec3 uw_base = vec3(0.0);
	float uw_h = 0.0;
	float uw_rough = 0.82;
	float uw_rock_w = 0.0;
	if (sub_w > 0.001) {
		vec2 sand_uv = world_point.xz * 0.16;
		vec2 sed_uv = vec2(dot(world_point.xz, vec2(0.42, 0.21)), dot(world_point.xz, vec2(-0.21, 0.42)));
		vec3 uw_sand = texture(reef_sand, sand_uv).rgb;
		vec2 uw_sand_rel = texture(reef_sand_relief, sand_uv).rg;
		float uw_sed = texture(reef_sand_relief, sed_uv).r;

		// Blend rock weight cleanly to 0 at coast_mask outer edge so coastal tiles match open_sea_mat seamlessly
		float outer_keep = smoothstep(0.02, 0.35, m.a);
		uw_rock_w = clamp(max(smoothstep(0.16, 0.40, steep + (macro_n - 0.5) * 0.12), m.r * 0.82), 0.0, 1.0) * outer_keep;
		vec3 uw_stone = uw_sand;
		vec2 uw_stone_rel = uw_sand_rel;
		if (uw_rock_w > 0.01) {
			uw_stone = triplanar_rgb(reef_stone, world_point, wn, 0.28);
			uw_stone_rel = triplanar_rg(reef_stone_relief, world_point, wn, 0.28);
		}

		uw_base = mix(uw_sand, uw_stone, uw_rock_w);
		float sorting = sin(world_point.x * 0.48 + world_point.z * 0.29) * cos(world_point.z * 0.63 - world_point.x * 0.11);
		uw_base *= mix(vec3(0.78, 0.81, 0.80), vec3(1.08, 1.05, 1.00),
			smoothstep(-0.70, 0.75, sorting + (uw_sed - 0.5) * 0.7));

		float uw_depth = max(waterline - world_point.y, 0.0);
		float a01_uw = a01_art_weight * (1.0 - smoothstep(11.0, 22.0, uw_depth)) * smoothstep(0.0, 0.25, solar_weight);
		float sand_ripple = 0.0;
		if (a01_uw > 0.001) {
			// Gentle current-sculpted shallow sand ripples + subtle calcareous reef sediment variety (shallow daytime ONLY)
			float r_coord = world_point.x * 3.8 + world_point.z * 1.65 + sin(world_point.z * 0.55) * 1.4;
			sand_ripple = (sin(r_coord) * 0.65 + sin(r_coord * 2.1 + 1.2) * 0.25) * 0.022 * (1.0 - uw_rock_w) * a01_uw;
			// Soften dry-sand brightness slightly & tint limestone ledges with natural marine olive-ochre biofilm
			vec3 sand_tone = mix(vec3(0.84, 0.90, 0.90), vec3(0.96, 0.94, 0.88), smoothstep(-0.4, 0.6, sorting));
			vec3 rock_bio = mix(vec3(0.74, 0.78, 0.70), vec3(0.92, 0.88, 0.80), clamp(wn.y, 0.0, 1.0));
			uw_base *= mix(vec3(1.0), mix(sand_tone, rock_bio, uw_rock_w), a01_uw);
		}

		uw_h = mix((mix(uw_sand_rel.r, uw_sed, 0.27) - 0.5) * 0.048 + sand_ripple, (uw_stone_rel.r - 0.5) * 0.115, uw_rock_w);
		uw_rough = mix(mix(0.71, 0.94, uw_sand_rel.g), mix(0.54, 0.92, uw_stone_rel.g), uw_rock_w);
	}

	// Screen-space micro-relief normal perturbation
	float relief_h = mix(uw_h, (micro_n - 0.5) * mix(0.03, 0.08, rock_w), smoothstep(-0.25, 0.25, h_above));
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 n = normalize(NORMAL);
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	if (abs(det) > 1e-9) {
		vec3 grad = sign(det) * (dFdx(relief_h) * r1 + dFdy(relief_h) * r2);
		NORMAL = normalize(abs(det) * n - grad);
	}

	vec3 base_albedo = mix(dry_col, uw_base, sub_w);
	float focus = sub_w > 0.001 ? reef_sunlight(world_point, wn) : 0.0;
	vec3 trans = mix(vec3(1.0), reef_water_transmission(world_point), sub_w);
	float a01_uw_out = a01_art_weight * (1.0 - smoothstep(11.0, 22.0, max(waterline - world_point.y, 0.0))) * smoothstep(0.0, 0.25, solar_weight);
	float base_light = mix(0.96, mix(0.80, 0.84, uw_rock_w), a01_uw_out * sub_w);
	float contrast = mix(0.0, mix(mix(0.86, 1.32, a01_uw_out), mix(0.73, 1.05, a01_uw_out), uw_rock_w), sub_w);

	vec3 cam_w = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	ALBEDO = base_albedo * trans * mix(vec3(1.0), reef_s2b_view_attenuation(world_point, cam_w), sub_w) * (base_light + focus * contrast);
	EMISSION = reef_s2b_column_inscatter(world_point, cam_w) * sub_w;
	ROUGHNESS = mix(dry_rough, uw_rough, sub_w);
	SPECULAR = mix(mix(0.30, mix(0.45, 0.64, a01_art_weight), wet), 0.24, sub_w);
}
