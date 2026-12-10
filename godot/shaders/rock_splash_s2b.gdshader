shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// TE-OCEAN-ENERGY-01 · S2-B B3: Wave-contact-triggered ballistic rock impact droplets & water-curtain splashes.
// Single MultiMeshInstance3D draw call; zero continuous humidifier mist.
// INSTANCE_CUSTOM = (wave_phase_rad, vy_init, v_out_speed, droplet_seed)
// COLOR           = (dir_x * 0.5 + 0.5, dir_z * 0.5 + 0.5, size_m, is_curtain)

uniform float sim_time = 0.0;
uniform float storm = 0.0;
uniform float solar_weight = 1.0;

varying vec2 v_uv;
varying float v_alpha;
varying float v_seed;
varying float v_curtain;
varying float v_life;

void vertex() {
	float phase_rad = INSTANCE_CUSTOM.x;
	float vy_base = INSTANCE_CUSTOM.y;
	float vout_base = INSTANCE_CUSTOM.z;
	float seed = INSTANCE_CUSTOM.w;

	vec2 out_dir = normalize(vec2(COLOR.r * 2.0 - 1.0, COLOR.g * 2.0 - 1.0) + vec2(0.0001, 0.0));
	float base_size = COLOR.b;
	float is_curtain = COLOR.a;

	// Staggered per-boulder wave-strike cadence (period ~4.5s calm, ~3.4s storm)
	// Synced to incoming ocean wave phase so boulders NEVER splash in unison!
	float period = mix(4.65, 3.35, storm);
	float local_t = mod(sim_time + phase_rad * 0.72, period);
	// Slight per-droplet launch jitter within the 0.16s wave-impact strike window
	float launch_delay = fract(seed * 19.37) * 0.16;
	float t = local_t - launch_delay;

	float energy = mix(0.86, 1.34, storm);
	float vy = vy_base * energy;
	float vout = vout_base * energy;
	float gravity = 9.81;
	float flight_t = clamp((vy + sqrt(vy * vy + 2.0 * gravity * 0.14)) / gravity, 0.35, 1.15);

	vec3 origin = MODEL_MATRIX[3].xyz;
	if (t < 0.0 || t > flight_t) {
		// Completely inactive between wave strikes (ZERO continuous mist!)
		VERTEX = vec3(0.0);
		v_alpha = 0.0;
		v_uv = vec2(0.0);
		v_seed = seed;
		v_curtain = is_curtain;
		v_life = 1.0;
	} else {
		float u = t / flight_t;
		// Real ballistic trajectory: rises briskly, arcs over, falls right back to sea
		vec3 vel = vec3(out_dir.x * vout, vy - gravity * t, out_dir.y * vout);
		vec3 world_pos = origin + vec3(
			out_dir.x * vout * t,
			vy * t - 0.5 * gravity * t * t,
			out_dir.y * vout * t
		);

		// Orient quad along instantaneous ballistic velocity vector (streak along flight path)
		vec3 cam_pos = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		vec3 to_cam = normalize(cam_pos - world_pos);
		vec3 vel_dir = normalize(vel + vec3(0.0, 0.001, 0.0));
		vec3 side = normalize(cross(to_cam, vel_dir) + vec3(0.0001, 0.0, 0.0));
		vec3 up_axis = normalize(cross(side, to_cam));

		float speed_stretch = clamp(length(vel) * 0.24, 0.75, 2.15);
		float width = base_size * mix(0.55, 1.05, sin(u * 3.14159)) * mix(1.0, 1.25, storm);
		float height = width * mix(speed_stretch, 1.35, is_curtain);

		vec2 q = UV * 2.0 - 1.0;
		vec3 world_vert = world_pos + side * (q.x * width) + up_axis * (q.y * height);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(world_vert, 1.0)).xyz;

		float env = smoothstep(0.0, 0.09, u) * (1.0 - smoothstep(0.68, 1.0, u));
		v_alpha = env * mix(0.86, 0.62, is_curtain);
		v_uv = q;
		v_seed = seed;
		v_curtain = is_curtain;
		v_life = u;
	}
}

void fragment() {
	if (v_alpha < 0.01) {
		discard;
	}
	float mask = 0.0;
	if (v_curtain > 0.5) {
		// Shredded bursting water-curtain sheet breaking into droplets as it falls
		float r = length(vec2(v_uv.x * 1.15, v_uv.y * 0.92));
		if (r >= 1.0) {
			discard;
		}
		float shred = sin(v_uv.x * 14.0 + v_seed * 23.0) * cos(v_uv.y * 11.0 - v_seed * 17.0) * 0.5 + 0.5;
		float breakup = smoothstep(mix(0.24, 0.56, v_life), 0.88, shred);
		float core = pow(max(0.0, 1.0 - r), 1.45);
		mask = core * (0.38 + 0.62 * breakup);
	} else {
		// Crisp multi-bead ballistic water droplet cluster (ZERO blurry fog blob!)
		vec2 p1 = v_uv - vec2(0.0, 0.14);
		vec2 p2 = v_uv - vec2(sin(v_seed * 31.0) * 0.34, -0.22);
		vec2 p3 = v_uv - vec2(cos(v_seed * 47.0) * 0.36, 0.28);
		float d1 = 1.0 - smoothstep(0.18, 0.42, length(vec2(p1.x * 1.35, p1.y * 0.78)));
		float d2 = 1.0 - smoothstep(0.12, 0.30, length(p2));
		float d3 = 1.0 - smoothstep(0.10, 0.26, length(p3));
		mask = clamp(max(d1, max(d2 * 0.85, d3 * 0.75)), 0.0, 1.0);
	}

	if (mask < 0.04) {
		discard;
	}
	// Sunlit sparkling white-aqua water droplets in day, muted moonlit spray at rain-night
	vec3 day_col = mix(vec3(0.84, 0.93, 0.96), vec3(0.99, 0.995, 1.0), solar_weight * (0.65 + 0.35 * mask));
	vec3 night_col = vec3(0.16, 0.22, 0.28);
	ALBEDO = mix(day_col, night_col, storm);
	ALPHA = clamp(mask * v_alpha * mix(0.84, 0.58, storm), 0.0, mix(0.86, 0.55, storm));
}
