shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx;

// TE-G03 Realistic Rainy Window Glass Shader (public reusable glazing shader).
// - Clear sunny day (rain_amount = 0): crisp transparent architectural Fresnel glass, ZERO streaks!
// - Overcast / Rainstorm (rain_amount > 0): fine physically scaled (4-10 mm) refractive water beads
//   + gravity-driven sliding drops that wipe vertical clearing lanes through mist & static beads,
//   catching crisp warm indoor glints without milky blobs or giant specular orbs.

uniform float rain_amount = 0.0;
uniform float mist_amount = 0.0;
uniform vec3 glass_tint = vec3(0.84, 0.90, 0.94);
uniform vec3 interior_glow = vec3(1.0, 0.78, 0.52);
uniform float interior_glow_strength = 0.0;

varying vec3 v_world;
varying vec3 v_world_normal;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.xx + p3.yz) * p3.zy);
}

// Each cell holds a repeatable reservoir and a moving head. Keep the
// elapsed time since a patch was swept, even once the head has shed.
vec4 rain_layer(vec2 uv, float t, float scale) {
	vec2 st = uv * vec2(scale * 1.6, 0.58 + 0.028 * scale);
	vec2 cell = floor(st);
	vec2 local = fract(st) - 0.5;
	float seed = hash12(cell * 17.3 + scale);
	float cycle = fract(t * mix(0.29, 0.56, seed) + seed * 6.283);
	float fall = clamp((cycle - 0.16) / 0.66, 0.0, 1.0);
	float accelerated = fall * (0.43 + 0.57 * fall);
	float head_y = mix(0.55, -0.60, accelerated);
	float bend = sin(st.y * 5.3 + seed * 19.0) * 0.041;
	float lane = (hash12(cell + 4.1) - 0.5) * 0.60 + bend;
	float offset = local.x - lane;
	float bead_y = mix(-0.27, 0.35, hash12(cell + 2.9));
	float absorbed = 1.0 - smoothstep(-0.024, 0.033, head_y - bead_y);
	float radius = sqrt(0.065 * 0.065 + 0.051 * 0.051 * absorbed);
	float live = smoothstep(0.16, 0.25, cycle) * (1.0 - smoothstep(0.75, 0.83, cycle));
	vec2 head = vec2(offset, (local.y - head_y) * 5.4);
	float distance_to_head = length(head);
	float body = (1.0 - smoothstep(radius * 0.23, radius, distance_to_head)) * live;
	float rim = smoothstep(radius * 0.30, radius * 0.72, distance_to_head) * body;

	float travel = clamp((0.55 - local.y) / 1.15, 0.0, 1.0);
	float cross_at = 0.16 + 0.66 * ((sqrt(0.43 * 0.43 + 2.28 * travel) - 0.43) / 1.14);
	float age = fract(cycle - cross_at);
	float track_width = mix(radius * 0.58, radius * 0.24, smoothstep(0.0, 0.35, age));
	float track = (1.0 - smoothstep(track_width * 0.35, track_width, abs(offset)))
		* (1.0 - smoothstep(0.03, 0.57, age));
	float bead = (1.0 - smoothstep(0.018, 0.048, length(vec2(offset, (local.y - bead_y) * 5.4))))
		* (1.0 - absorbed * smoothstep(0.0, 0.9, live));
	bead *= (1.0 - track);
	vec2 ripple = head * body * 13.0 + vec2(offset * track * 4.4, 0.0);
	return vec4(ripple, clamp(rim * 1.35 + body * 0.21 + bead * 0.23, 0.0, 1.0), max(track, body));
}

float static_droplets(vec2 uv, float scale, out vec2 nrm_out) {
	vec2 st = uv * scale;
	vec2 id = floor(st);
	vec2 gv = fract(st) - 0.5;
	vec2 h = hash22(id + scale * 3.1);
	vec2 off = (h - 0.5) * 0.66;
	vec2 d = gv - off;
	float rad = mix(0.045, 0.125, h.x * h.y);
	float r = length(d);
	float body = smoothstep(rad, rad * 0.35, r) * step(0.36, h.x);
	float rim = smoothstep(rad, rad * 0.65, r) * smoothstep(rad * 0.25, rad * 0.65, r) * step(0.36, h.x);
	nrm_out = d * body * 8.0;
	return clamp(rim * 0.9 + body * 0.28, 0.0, 1.0);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 an = abs(v_world_normal);
	vec2 pane_uv = an.x > an.z ? vec2(v_world.z, v_world.y) : vec2(v_world.x, v_world.y);

	float rain = clamp(rain_amount, 0.0, 1.0);
	vec2 rain_nrm = vec2(0.0);
	float glint_mask = 0.0;
	float trail_clear = 0.0;

	if (rain > 0.01) {
		vec4 l0 = rain_layer(pane_uv + vec2(0.42, 0.19), TIME * 0.92, 4.6); // Slower heavy gravity rivulets
		vec4 l1 = rain_layer(pane_uv, TIME * 0.78, 7.4);
		vec4 l2 = rain_layer(pane_uv + vec2(1.37, 0.61), TIME * 0.62, 11.8);
		trail_clear = clamp(max(l0.w * 0.95, max(l1.w, l2.w * 0.85)), 0.0, 1.0);

		vec2 sn1;
		vec2 sn2;
		float s1 = static_droplets(pane_uv, 32.0, sn1);
		float s2 = static_droplets(pane_uv + vec2(3.1, 1.7), 56.0, sn2);
		float static_keep = 1.0 - trail_clear * 0.92;
		float stat_g = clamp((s1 * 0.72 + s2 * 0.48) * static_keep, 0.0, 1.0);

		glint_mask = clamp((l0.z * 0.95 + l1.z + l2.z * 0.75 + stat_g) * rain, 0.0, 1.0);
		rain_nrm = (l0.xy * 0.88 + l1.xy + l2.xy * 0.72 + (sn1 + sn2 * 0.55) * static_keep) * rain;
	}

	vec3 n_pert = normalize(vec3(rain_nrm.x * 0.35, rain_nrm.y * 0.35, 1.0));
	NORMAL_MAP = n_pert * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = rain > 0.01 ? 0.58 : 0.0;

	float NoV = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - NoV, 4.5);

	// Delicate condensation mist between wet tracks (wiped crystal clear inside sliding trails!)
	float cond = mist_amount * rain * (1.0 - trail_clear * 0.88);
	// Wet streak edge visibility
	float streak_sheen = trail_clear * 0.14 * rain;

	// Dark crystal-clear glass with fine warm-silver raindrop rim glints (NO milky paint dots!)
	vec3 col = mix(glass_tint * 0.72, vec3(0.92, 0.95, 1.0), glint_mask * 0.65 + cond * 0.18);
	ALBEDO = col;
	EMISSION = interior_glow * interior_glow_strength * (0.012 * fresnel + 0.045 * glint_mask + 0.018 * streak_sheen);
	ROUGHNESS = mix(0.20, 0.35, cond * (1.0 - glint_mask));
	METALLIC = 0.0;
	SPECULAR = 0.15;

	float base_alpha = mix(0.07, 0.39, fresnel);
	float rain_alpha = glint_mask * 0.36 + cond * 0.14 + streak_sheen * 0.40;
	ALPHA = clamp(base_alpha + rain_alpha, 0.07, 0.58);
}
