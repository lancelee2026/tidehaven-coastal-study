shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// TE-G06 Coastal Ground Multi-Layer PBR Shader:
// Eliminates flat "green carpet" hillside by blending Mediterranean dry coastal grass,
// rocky hillside limestone/loam on steeper slopes, winding gravel trail, warm beach sand,
// organic grass-to-sand transition patches, and wet tidal shoreline.

uniform sampler2D base_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D trail_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_light : filter_linear_mipmap, repeat_disable;

uniform float rain_wetness = 0.0;
uniform float has_base_map = 1.0;
uniform float reef_seam_x = 10000.0;
// SEA-ART-A01 opt-in warm coastal sand & glossy wet-sand swash sheen (0.0 when OFF)
uniform float a01_art_weight = 0.0;

varying vec3 v_world;
varying vec3 v_wnormal;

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

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (v_world.x > reef_seam_x && v_world.y < 0.06 && v_world.z > -71.0 && v_world.z < 38.0) { discard; }
	vec2 p = vec2(v_world.x, -v_world.z);
	// Organic macro & micro terrain variation noise (breaks up any flat carpet uniformity!)
	float macro_n = vnoise(p * 0.15) * 0.73 + vnoise(p * 0.57 + vec2(5.1, -3.4)) * 0.27;
	float micro_n = vnoise(p * 2.15 + vec2(-2.3, 8.7));

	// Winding coastal footpath from porch steps toward shore
	float u = clamp((-p.y - 1.6) / 10.4, 0.0, 1.0);
	float path = abs(p.x - (-6.45 + 9.1 * u * u * (3.0 - 2.0 * u))) + max(0.0, p.y + 1.8) + max(0.0, -12.5 - p.y);
	float exposed = 1.0 - smoothstep(0.32, 1.08 + (micro_n - 0.5) * 0.25, path);

	// Organic scalloped grass-to-sand beach transition (replaces straight height band!)
	float coast_jitter = (macro_n - 0.5) * 0.58 + (micro_n - 0.5) * 0.18;
	float coast = 1.0 - smoothstep(0.32, 1.72, v_world.y + coast_jitter);

	// Exposed coastal soil/rock on steeper hillside slopes
	float steepness = clamp(1.0 - v_wnormal.y, 0.0, 1.0);
	float slope_rock = smoothstep(0.14, 0.38, steepness + (macro_n - 0.5) * 0.10) * (1.0 - coast * 0.75);

	vec2 turn = mat2(vec2(0.838, -0.546), vec2(0.546, 0.838)) * p;
	vec3 grass_a = texture(grass_tile, turn * 0.73).rgb;
	vec3 litter = texture(grass_tile, turn * 2.48 + vec2(7.2, -4.6)).rgb;
	// Mediterranean coastal palette: olive-thyme tufts + sun-cured dry straw + warm soil patches
	vec3 olive_col = vec3(0.38, 0.48, 0.27);
	vec3 dry_straw = vec3(0.62, 0.59, 0.39);
	vec3 warm_loam = vec3(0.58, 0.50, 0.38);
	vec3 grass_tint = mix(olive_col, dry_straw, smoothstep(0.28, 0.76, macro_n));
	grass_tint = mix(grass_tint, warm_loam, smoothstep(0.62, 0.88, micro_n) * 0.42);
	vec3 grass = mix(grass_a, litter, 0.37) * grass_tint;
	grass = mix(grass, grass * 0.59 + warm_loam * 0.055, smoothstep(0.54, 0.78, macro_n + (micro_n - 0.5) * 0.18));

	vec3 sand = texture(sand_tile, p * 0.63).rgb * mix(vec3(0.95, 0.89, 0.78), vec3(0.88, 0.82, 0.72), micro_n * 0.45);
	if (a01_art_weight > 0.001) {
		sand *= mix(vec3(1.0), vec3(1.07, 1.04, 0.96), a01_art_weight * (1.0 - rain_wetness));
	}
	vec3 gravel = texture(trail_tile, turn * 0.92).rgb * vec3(0.86, 0.82, 0.75);
	vec3 rock_soil = texture(trail_tile, turn * 0.58 + vec2(3.1, 1.9)).rgb * vec3(0.66, 0.61, 0.54);

	vec3 detail_col = mix(grass, rock_soil, slope_rock * 0.78);
	detail_col = mix(detail_col, gravel, exposed * 0.92);
	detail_col = mix(detail_col, sand, coast);

	vec3 cam_w = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float near = 1.0 - smoothstep(10.0, 38.0, distance(cam_w, v_world));
	vec3 base_col = has_base_map > 0.5 ? texture(base_map, UV).rgb : detail_col;
	float base_luma = dot(base_col, vec3(0.299, 0.587, 0.114));
	base_col = mix(vec3(base_luma), base_col, 0.48) * vec3(0.92, 0.89, 0.80);

	vec3 albedo = mix(base_col, detail_col, mix(0.64, 0.94, near));

	// Animated coastal wet shoreline + rainstorm wetness
	float wet_edge = 0.12 + 0.072 * sin(p.y * 0.85 + TIME * 1.44);
	float shore_wet = 1.0 - smoothstep(wet_edge, wet_edge + 0.56, v_world.y);
	float wet = clamp(max(shore_wet, rain_wetness * 0.78), 0.0, 1.0);
	albedo *= mix(1.0, mix(0.54, 0.50, a01_art_weight * shore_wet), wet);

	// Contact AO from A8.7 ground-light.png
	vec2 light_uv = clamp(vec2((v_world.x + 34.0) / 68.0, (-v_world.z + 38.0) / 109.0), vec2(0.0), vec2(1.0));
	float contact_ao = mix(0.60, 1.0, texture(ground_light, light_uv).g);

	ALBEDO = albedo;
	AO = contact_ao;
	AO_LIGHT_AFFECT = 0.48;
	float swash_gloss = shore_wet * a01_art_weight * (1.0 - rain_wetness * 0.5);
	ROUGHNESS = mix(mix(mix(0.93, 0.84, coast), 0.43, wet), 0.19, swash_gloss);
	SPECULAR = mix(mix(0.30, 0.45, wet), 0.68, swash_gloss);
	NORMAL_MAP = texture(sand_normal, p * mix(1.05, 0.85, coast)).rgb;
	NORMAL_MAP_DEPTH = mix(0.36, 0.62, max(coast, slope_rock)) * near;
}
