shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// TE-G20 Unified Multi-Material Coastal & Underwater Seabed Shader.
// Reuses historical Poly Haven / A8 / T01 / Reef Canyon textures with:
//   - Editable RGBA8 coastal mask (R=rock, G=grass, B=track/gravel, A=coast_blend)
//   - World-space triplanar projection on coastal granite & submerged reef rock (zero vertical UV stretching!)
//   - Organic Mediterranean turf, gravel tracks, warm dry/wet tidal beach sand
//   - Seamless underwater transition into Reef Canyon sand/stone + wave-focus caustics + Beer-Lambert transmission.

#include "res://shaders/reef_optics.gdshaderinc"

uniform sampler2D coast_mask : filter_linear, repeat_disable;
// World coverage of coast_mask: (wx_min, wz_min, wx_max, wz_max)
// Texture U maps rx = wz - 9.2 in [rx_min, rx_max]; Texture V maps rz = 79 - wx in [rz_min, rz_max].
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

	float macro_n = vnoise(p * 0.14) * 0.72 + vnoise(p * 0.51 + vec2(5.1, -3.4)) * 0.28;
	float micro_n = vnoise(p * 2.05 + vec2(-2.3, 8.7));
	float steep = clamp(1.0 - wn.y, 0.0, 1.0);

	// --- 1. Terrestrial coastal materials (grass / triplanar granite / gravel track / beach sand) ---
	vec2 turn = mat2(vec2(0.838, -0.546), vec2(0.546, 0.838)) * p;
	vec3 grass_a = texture(grass_tile, turn * 0.73).rgb;
	vec3 grass_b = texture(grass_tile, turn * 2.45 + vec2(7.2, -4.6)).rgb;
	vec3 olive_col = vec3(0.38, 0.48, 0.27);
	vec3 dry_straw = vec3(0.62, 0.59, 0.39);
	vec3 warm_loam = vec3(0.58, 0.50, 0.38);
	vec3 grass_tint = mix(olive_col, dry_straw, smoothstep(0.28, 0.76, macro_n));
	grass_tint = mix(grass_tint, warm_loam, smoothstep(0.62, 0.88, micro_n) * 0.40);
	vec3 turf = mix(grass_a, grass_b, 0.37) * grass_tint;

	vec3 land_rock = triplanar_rgb(land_rock_tile, world_point, wn, 0.26) * vec3(0.86, 0.85, 0.81);
	vec3 beach_sand = texture(sand_tile, p * 0.62).rgb * mix(vec3(0.95, 0.89, 0.78), vec3(0.87, 0.81, 0.71), micro_n * 0.45);
	vec3 gravel = texture(trail_tile, turn * 0.88).rgb * vec3(0.86, 0.82, 0.75);

	float h_above = world_point.y - waterline;
	float coast_jitter = (macro_n - 0.5) * 0.52 + (micro_n - 0.5) * 0.16;
	float beach_band = 1.0 - smoothstep(0.28, 1.65, h_above + coast_jitter);
	float rock_w = clamp(max(m.r, smoothstep(0.18, 0.42, steep + (macro_n - 0.5) * 0.10)), 0.0, 1.0);
	float grass_w = clamp(m.g * (1.0 - beach_band * 0.85) * (1.0 - rock_w * 0.85), 0.0, 1.0);

	vec3 dry_col = mix(beach_sand, turf, grass_w);
	dry_col = mix(dry_col, land_rock, rock_w * (1.0 - beach_band * 0.42));
	dry_col = mix(dry_col, gravel, m.b * 0.90);

	// Tidal shoreline wetness & rain darkening on dry land
	float wet_edge = 0.12 + 0.065 * sin(p.y * 0.85 + TIME * 1.44);
	float shore_wet = 1.0 - smoothstep(wet_edge, wet_edge + 0.55, h_above);
	float wet = clamp(max(shore_wet, rain_wetness * 0.76), 0.0, 1.0);
	dry_col *= mix(1.0, 0.56, wet);
	float dry_rough = mix(mix(0.92, 0.84, beach_band), 0.44, wet);

	// --- 2. Underwater Reef Canyon materials (rotated world sand + triplanar stone + relief bump) ---
	vec2 sand_uv = world_point.xz * 0.16;
	vec2 sed_uv = vec2(dot(world_point.xz, vec2(0.42, 0.21)), dot(world_point.xz, vec2(-0.21, 0.42)));
	vec3 uw_sand = texture(reef_sand, sand_uv).rgb;
	vec2 uw_sand_rel = texture(reef_sand_relief, sand_uv).rg;
	float uw_sed = texture(reef_sand_relief, sed_uv).r;

	vec3 uw_stone = triplanar_rgb(reef_stone, world_point, wn, 0.28);
	vec2 uw_stone_rel = triplanar_rg(reef_stone_relief, world_point, wn, 0.28);

	// Steep underwater ledges and headland slopes show triplanar reef rock; flat pockets show sand!
	float uw_rock_w = clamp(max(smoothstep(0.16, 0.40, steep + (macro_n - 0.5) * 0.12), m.r * 0.82), 0.0, 1.0);
	vec3 uw_base = mix(uw_sand, uw_stone, uw_rock_w);
	float sorting = sin(world_point.x * 0.48 + world_point.z * 0.29) * cos(world_point.z * 0.63 - world_point.x * 0.11);
	uw_base *= mix(vec3(0.80, 0.83, 0.82), vec3(1.07, 1.04, 1.00),
		smoothstep(-0.70, 0.75, sorting + (uw_sed - 0.5) * 0.65));

	float uw_h = mix((mix(uw_sand_rel.r, uw_sed, 0.27) - 0.5) * 0.052, (uw_stone_rel.r - 0.5) * 0.12, uw_rock_w);
	float uw_rough = mix(mix(0.71, 0.94, uw_sand_rel.g), mix(0.56, 0.92, uw_stone_rel.g), uw_rock_w);

	// Screen-space micro-relief normal perturbation (matches reef_substrate.gdshader)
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

	// Seamless transition across waterline (-0.85m submerged to +0.20m dry swash)
	float sub_w = 1.0 - smoothstep(-0.85, 0.20, h_above);
	vec3 base_albedo = mix(dry_col, uw_base, sub_w);
	float focus = reef_sunlight(world_point, wn);
	vec3 trans = mix(vec3(1.0), reef_water_transmission(world_point), sub_w);
	float contrast = mix(0.0, mix(0.84, 0.72, uw_rock_w), sub_w);

	ALBEDO = base_albedo * trans * (0.97 + focus * contrast);
	ROUGHNESS = mix(dry_rough, uw_rough, sub_w);
	SPECULAR = mix(mix(0.28, 0.44, wet), 0.24, sub_w);
}
