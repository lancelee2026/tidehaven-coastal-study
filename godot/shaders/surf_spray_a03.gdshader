shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// SEA-ART-A03 (OUT-05): Lightweight wave-synced sea-spray mist wisps at cove waterline boulders.
// Single MultiMeshInstance3D draw call; zero impact when --sea-art-a03 is OFF.
// INSTANCE_CUSTOM = (phase_offset, rise_height, spread_scale, seed)

uniform float sim_time = 0.0;
uniform float storm = 0.0;
uniform float solar_weight = 1.0;

varying vec2 v_uv;
varying float v_alpha;
varying float v_seed;

void vertex() {
	float phase_off = INSTANCE_CUSTOM.x;
	float rise_h = INSTANCE_CUSTOM.y;
	float spread = INSTANCE_CUSTOM.z;
	float seed = INSTANCE_CUSTOM.w;

	// Synced to the same 1.48 rad/s cove rock wave impact cadence as coastal_ocean.gdshader!
	float cycle = fract(sim_time * (0.236 + 0.04 * storm) + phase_off * 0.15915 + seed * 0.11);
	// Quick energetic spray lift on wave strike (0.0..0.28), soft lingering misty drift & settle (0.28..0.85)
	float lift = sin(clamp(cycle / 0.72, 0.0, 1.0) * 3.14159);
	float burst_env = smoothstep(0.0, 0.12, cycle) * (1.0 - smoothstep(0.32, 0.80, cycle));

	vec3 origin = MODEL_MATRIX[3].xyz;
	float wind_drift = cycle * mix(0.28, 0.62, storm);
	vec3 world_center = origin + vec3(
		-wind_drift * 0.75 + sin(seed * 17.0) * 0.18 * cycle,
		lift * rise_h * mix(0.85, 1.38, storm),
		cos(seed * 13.0) * 0.22 * cycle
	);

	float quad_scale = spread * (0.55 + 0.65 * clamp(cycle / 0.65, 0.0, 1.0)) * mix(1.0, 1.28, storm);
	vec2 q = UV * 2.0 - 1.0;
	vec3 cam_right = vec3(VIEW_MATRIX[0][0], VIEW_MATRIX[1][0], VIEW_MATRIX[2][0]);
	vec3 cam_up = vec3(VIEW_MATRIX[0][1], VIEW_MATRIX[1][1], VIEW_MATRIX[2][1]);
	vec3 world_vert = world_center + (cam_right * q.x + cam_up * q.y) * quad_scale;

	VERTEX = (inverse(MODEL_MATRIX) * vec4(world_vert, 1.0)).xyz;
	v_uv = q;
	v_seed = seed;
	v_alpha = burst_env * mix(0.22, 0.34, storm);
}

void fragment() {
	if (v_alpha < 0.004) {
		discard;
	}
	float r = length(v_uv);
	if (r >= 1.0) {
		discard;
	}
	// Soft wispy sea-mist cluster (never hard geometric quads or solid opaque clouds)
	float ang = atan(v_uv.y, v_uv.x + 0.0001);
	float wisp = 0.62 + 0.24 * sin(ang * 3.0 + v_seed * 9.0) + 0.14 * cos(ang * 5.0 - v_seed * 6.0);
	float mist = pow(max(0.0, 1.0 - r / clamp(wisp, 0.55, 1.05)), 2.2);
	float droplets = smoothstep(0.55, 0.92, sin(v_uv.x * 16.0 + v_seed * 11.0) * cos(v_uv.y * 15.0 - v_seed * 7.0) * 0.5 + 0.5) * 0.28;
	vec3 day_col = mix(vec3(0.82, 0.90, 0.92), vec3(0.97, 0.99, 1.0), solar_weight);
	vec3 night_col = vec3(0.09, 0.13, 0.17);
	ALBEDO = mix(day_col, night_col, storm);
	ALPHA = clamp((mist + droplets * mist) * v_alpha * mix(1.0, 0.62, storm), 0.0, mix(0.38, 0.20, storm));
}
