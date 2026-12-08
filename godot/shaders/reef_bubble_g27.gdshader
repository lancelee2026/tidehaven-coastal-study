shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform float sim_time = 0.0;
uniform float waterline = 0.034;
uniform float solar_weight = 1.0;
uniform vec3 sun_direction = vec3(0.49, 0.59, 0.63);
uniform vec3 eye_pos = vec3(0.0);
uniform float a03_art_weight : hint_range(0.0, 1.0) = 0.0;

varying vec2 quad_uv;
varying float bubble_alpha;
varying float phase_v;
varying float flattening_v;
varying float shape_v;
varying vec3 up_in_view;
varying vec3 sun_in_view;

void vertex() {
	// Exact port of bluetime@72c124f6 DiverBubbles (surface-bubbles.ts):
	// INSTANCE_CUSTOM = (birth_time, radius, seed, flow_x)
	// COLOR           = (flow_z, 0.0, 0.0, 1.0)
	// MODEL_MATRIX[3] = bubble spawn world origin
	float birth = INSTANCE_CUSTOM.x;
	float base_radius = INSTANCE_CUSTOM.y;
	float seed = INSTANCE_CUSTOM.z;
	vec2 flow = vec2(INSTANCE_CUSTOM.w, COLOR.r);

	float age = sim_time - birth;
	float lifetime = 2.9 + seed * 2.1;

	quad_uv = UV * 2.0 - 1.0;

	if (birth < 0.0 || age < 0.0 || age >= lifetime) {
		bubble_alpha = 0.0;
		phase_v = 0.0;
		flattening_v = 0.0;
		shape_v = 0.0;
		up_in_view = vec3(0.0, 1.0, 0.0);
		sun_in_view = vec3(0.0, 1.0, 0.0);
		VERTEX = vec3(0.0);
	} else {
		float t = age / lifetime;
		float life = smoothstep(0.0, 0.075, age) * (1.0 - smoothstep(0.58, 1.0, t));
		float radius = base_radius * (1.0 + 0.16 * t);
		float large = smoothstep(0.009, 0.042, radius);
		float eddy = seed * 39.0 + age * mix(8.0, 4.2, large);
		float opening = 1.0 - exp(-age * 1.75);

		vec2 swirl = vec2(sin(eddy) + 0.32 * sin(eddy * 0.46), cos(eddy * 0.82 + seed));
		vec2 drift = vec2(0.085, -0.055) * age + flow * opening + swirl * (0.025 + 0.093 * large) * opening;
		float rise = age * (0.34 + 0.34 * large + seed * 0.13) + 0.13 * opening;

		vec3 origin = MODEL_MATRIX[3].xyz;
		vec3 world_center = origin + vec3(drift.x, rise, drift.y);

		// Terminate smoothly as bubbles reach the water surface
		float surface_fade = 1.0 - smoothstep(waterline - 0.26, waterline, world_center.y);
		float dist_eye = length(world_center - eye_pos);
		// Fade out right against camera lens so bubbles never block center vision
		float near_fade = smoothstep(0.20, 0.42, dist_eye);
		float far_fade = 1.0 - smoothstep(10.0, 19.0, dist_eye);
		bubble_alpha = life * surface_fade * near_fade * far_fade;

		phase_v = eddy;
		flattening_v = -large * (0.24 + 0.16 * cos(eddy * 0.88));
		shape_v = large;

		mat3 view_rot = mat3(VIEW_MATRIX);
		up_in_view = normalize(view_rot * vec3(0.12, 1.0, -0.09));
		sun_in_view = normalize(view_rot * normalize(sun_direction));

		// Camera-facing billboard quad scaled by physical bubble radius (with visual margin for wobble)
		float quad_rad = max(radius * 1.32, 0.0045);
		vec3 cam_right = vec3(VIEW_MATRIX[0][0], VIEW_MATRIX[1][0], VIEW_MATRIX[2][0]);
		vec3 cam_up = vec3(VIEW_MATRIX[0][1], VIEW_MATRIX[1][1], VIEW_MATRIX[2][1]);
		vec3 world_vert = world_center + (cam_right * quad_uv.x + cam_up * quad_uv.y) * quad_rad;

		// Convert world position back into instance local space for Godot transform pipeline
		VERTEX = (inverse(MODEL_MATRIX) * vec4(world_vert, 1.0)).xyz;
	}
}

void fragment() {
	if (bubble_alpha < 0.005) {
		discard;
	}
	vec2 p = quad_uv * 1.18;
	vec2 up_2d = up_in_view.xy + vec2(0.0001, 0.0002);
	up_2d *= inversesqrt(max(dot(up_2d, up_2d), 0.014));
	p -= up_2d * dot(up_2d, p) * flattening_v;

	float angle = atan(p.y, p.x + 0.0001);
	float wobble = 0.085 * sin(angle * 2.0 - phase_v)
		+ 0.048 * sin(angle * 3.0 + phase_v * 0.67)
		+ 0.027 * sin(angle * 5.0 - phase_v * 0.38);
	float ripple = mix(0.014, wobble, shape_v);
	float radius = length(p) / (1.0 + ripple);
	if (radius >= 1.0) {
		discard;
	}

	float facing = sqrt(max(0.0, 1.0 - radius * radius));
	vec3 normal = normalize(vec3(p, facing));
	vec3 mirror = reflect(vec3(0.0, 0.0, -1.0), normal);

	// Snell's Law total internal reflection (water->air eta = 1.333)
	const float eta = 1.333;
	float fresnel = 0.0204 + 0.9796 * pow(1.0 - facing, 5.0);
	float internally_reflected = smoothstep(1.0 / eta - 0.16, 1.0 / eta - 0.05, radius);
	float overhead = smoothstep(-0.41, 0.93, dot(mirror, up_in_view));
	float sun = max(0.0, dot(mirror, sun_in_view));
	float shard = (pow(sun, 22.0) + 0.32 * pow(sun, 8.0)) * mix(0.25, 1.0, solar_weight);
	float edge_flicker = 0.63 + 0.37 * sin(angle * 3.0 + phase_v * 0.72);
	float rim = smoothstep(0.70, 0.96, radius) * (1.0 - smoothstep(0.96, 1.0, radius));
	float dark_band = exp(-pow((radius - 0.79) * 14.0, 2.0)) * (1.0 - overhead);

	vec3 silver = mix(vec3(0.62, 0.88, 0.92), vec3(0.46, 0.76, 0.82), a03_art_weight);
	vec3 bounced = mix(vec3(0.012, 0.068, 0.088), silver, overhead * mix(1.0, 0.78, a03_art_weight));
	bounced = mix(bounced, vec3(0.020, 0.105, 0.120), dark_band * 0.65);
	bounced += vec3(0.86, 0.98, 1.0) * shard * mix(1.0, 0.56, a03_art_weight);

	float alpha = 0.024 + internally_reflected * (0.11 + mix(0.49, 0.32, a03_art_weight) * overhead)
		+ fresnel * 0.15 + rim * mix(0.20, 0.16, a03_art_weight) * edge_flicker + shard * mix(0.52, 0.34, a03_art_weight)
		+ dark_band * 0.16 + (1.0 - shape_v) * overhead * 0.11;

	ALBEDO = bounced;
	ALPHA = bubble_alpha * min(mix(0.90, 0.72, a03_art_weight), alpha) * (1.0 - smoothstep(0.91, 1.0, radius));
}
