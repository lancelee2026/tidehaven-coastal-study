shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// TE-G03 Coastal Ground Tri-Blend PBR Shader (inheriting A8 ground-material.js).
// Replaces raw blurry cove.glb Ground map with natural Mediterranean olive-grass,
// winding coastal gravel footpath, warm beach sand, animated wet shoreline, and
// rain wetness darkening + specular gloss — fully PBR lit with real Godot shadows!

uniform sampler2D base_map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_tile : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_tile : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D trail_tile : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_light : filter_linear_mipmap, repeat_disable;

uniform float rain_wetness = 0.0;
uniform float has_base_map = 1.0;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(v_world.x, -v_world.z);
	// Winding coastal footpath from porch steps toward shore (A8 exact curve)
	float u = clamp((-p.y - 1.6) / 10.4, 0.0, 1.0);
	float path = abs(p.x - (-6.45 + 9.1 * u * u * (3.0 - 2.0 * u))) + max(0.0, p.y + 1.8) + max(0.0, -12.5 - p.y);
	float exposed = 1.0 - smoothstep(0.38, 1.02, path);

	// Coastline sand transition
	float coast = 1.0 - smoothstep(0.36, 1.55, v_world.y + 0.09 * sin(p.x * 2.8 + p.y * 1.3));

	// Rotated detail UVs to avoid grid tiling
	vec2 turn = mat2(vec2(0.838, -0.546), vec2(0.546, 0.838)) * p;
	vec3 grass_a = texture(grass_tile, turn * 0.73).rgb;
	vec3 litter = texture(grass_tile, turn * 2.48 + vec2(7.2, -4.6)).rgb;
	float dry = 0.5 + 0.29 * sin(p.x * 0.86 + p.y * 0.48) + 0.19 * sin(p.y * 1.60 - p.x * 0.43);
	// Natural sun-kissed Mediterranean olive-green palette (anti-neon, anti-lime!)
	vec3 grass_tint = mix(vec3(0.52, 0.60, 0.37), vec3(0.76, 0.72, 0.50), clamp(dry, 0.0, 1.0));
	vec3 grass = mix(grass_a, litter, 0.28) * grass_tint;

	vec3 sand = texture(sand_tile, p * 0.63).rgb * vec3(0.96, 0.91, 0.82);
	vec3 gravel = texture(trail_tile, turn * 0.88).rgb * vec3(0.92, 0.89, 0.84);
	vec3 detail_col = mix(mix(grass, gravel, exposed), sand, coast);

	// Blend base cove ground softly in far distance, crisp detail near player
	vec3 cam_w = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float near = 1.0 - smoothstep(9.0, 34.0, distance(cam_w, v_world));
	vec3 base_col = has_base_map > 0.5 ? texture(base_map, UV).rgb : detail_col;
	// Desaturate any legacy over-saturated green in base_map
	float base_luma = dot(base_col, vec3(0.299, 0.587, 0.114));
	base_col = mix(vec3(base_luma), base_col, 0.55) * vec3(0.94, 0.92, 0.84);

	vec3 albedo = mix(base_col, detail_col, mix(0.58, 0.90, near));

	// Animated coastal wet shoreline + rainstorm wetness
	float wet_edge = 0.115 + 0.068 * sin(p.y * 0.85 + TIME * 1.44);
	float shore_wet = 1.0 - smoothstep(wet_edge, wet_edge + 0.52, v_world.y);
	float wet = clamp(max(shore_wet, rain_wetness * 0.78), 0.0, 1.0);
	albedo *= mix(1.0, 0.56, wet);

	// Contact AO from A8.7 ground-light.png (g channel = plant/rock contact occlusion)
	vec2 light_uv = clamp(vec2((v_world.x + 34.0) / 68.0, (-v_world.z + 38.0) / 109.0), vec2(0.0), vec2(1.0));
	float contact_ao = mix(0.62, 1.0, texture(ground_light, light_uv).g);

	ALBEDO = albedo;
	AO = contact_ao;
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = mix(mix(0.92, 0.82, coast), 0.24, wet);
	SPECULAR = mix(0.35, 0.65, wet);
	NORMAL_MAP = texture(sand_normal, p * 0.92).rgb;
	NORMAL_MAP_DEPTH = mix(0.28, 0.58, coast) * near;
}
