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

// Returns vec4(normal_dx, normal_dy, rim_glint, trail_clear_mask)
vec4 rain_layer(vec2 uv, float t, float scale) {
	vec2 st = uv * vec2(scale * 1.6, scale * 0.48);
	vec2 id = floor(st);
	vec2 gv = fract(st) - 0.5;

	float n = hash12(id * 17.3 + scale);
	float speed = 0.42 + 0.52 * n;
	float drop_t = t * speed + n * 6.2831;

	// Staggered gravity slide: sticks via surface tension, then slides down
	float slide = floor(drop_t) + smoothstep(0.22, 0.92, fract(drop_t));
	float y_drop = 0.40 - 0.80 * fract(slide * 0.37 + n);

	float wiggle = sin(st.y * 7.0 + n * 19.0) * 0.07 * (1.0 - abs(gv.y) * 0.6);
	float x_drop = (hash12(id + 4.1) - 0.5) * 0.60 + wiggle;

	vec2 d = gv - vec2(x_drop, y_drop);
	d.y *= 1.95;
	// A pinned satellite is absorbed by the passing bead. The larger head
	// retains its mass for the rest of the slide and leaves a damp trail.
	float satellite_y = mix(-0.33, 0.25, hash12(id + 2.9));
	float merge_distance = y_drop - satellite_y;
	float visiting = smoothstep(-0.11, 0.02, merge_distance);
	float merged = (1.0 - visiting) * (1.0 - smoothstep(0.035, 0.27, -merge_distance));
	float r = length(d) / (1.0 + merged * 0.36);
	vec2 stuck = gv - vec2(x_drop, satellite_y);
	float pinned = (1.0 - smoothstep(0.026, 0.049, length(stuck * vec2(1.0, 2.0)))) * visiting;
	float drop_body = smoothstep(0.085, 0.025, r);
	// Crisp refractive crescent rim at the bottom-edge of a real water droplet
	float drop_rim = smoothstep(0.090, 0.055, r) * smoothstep(0.015, 0.055, r) * clamp(-d.y * 12.0 + 0.6, 0.15, 1.0);

	// Vertical clearing lane ABOVE the falling drop (merges static beads into a clear wet track!)
	float above = smoothstep(y_drop - 0.02, y_drop + 0.05, gv.y);
	float trail_x = abs(gv.x - x_drop);
	float trail_w = mix(0.036, 0.014, clamp((gv.y - y_drop) * 1.5, 0.0, 1.0));
	float trail_fade = 1.0 - smoothstep(0.0, 0.72, max(0.0, gv.y - y_drop));
	float trail = above * smoothstep(trail_w, trail_w * 0.20, trail_x) * trail_fade;

	// Tiny satellite beads left along the wet trail
	vec2 sat_uv = vec2((gv.x - x_drop) * 14.0, fract((gv.y - y_drop) * 11.0) - 0.5);
	float sat = above * trail_fade * smoothstep(0.20, 0.06, length(sat_uv)) * smoothstep(0.045, 0.008, trail_x);

	vec2 nrm = d * drop_body * 14.0 + vec2(gv.x - x_drop, 0.0) * trail * 4.5;
	float glint = clamp(drop_rim * 0.96 + drop_body * 0.31 + sat * 0.43 + pinned * 0.23, 0.0, 1.0);
	float clear_lane = clamp(trail * 0.95 + drop_body, 0.0, 1.0);
	return vec4(nrm, glint, clear_lane);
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
	NORMAL_MAP_DEPTH = rain > 0.01 ? 0.75 : 0.0;

	float NoV = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - NoV, 4.5);

	// Delicate condensation mist between wet tracks (wiped crystal clear inside sliding trails!)
	float cond = mist_amount * rain * (1.0 - trail_clear * 0.88);
	// Wet streak edge visibility
	float streak_sheen = trail_clear * 0.14 * rain;

	// Dark crystal-clear glass with fine warm-silver raindrop rim glints (NO milky paint dots!)
	vec3 col = mix(glass_tint * 0.72, vec3(0.92, 0.95, 1.0), glint_mask * 0.65 + cond * 0.18);
	ALBEDO = col;
	EMISSION = interior_glow * interior_glow_strength * (0.012 * fresnel + 0.15 * glint_mask + 0.035 * streak_sheen);
	ROUGHNESS = mix(0.14, 0.38, cond * (1.0 - glint_mask));
	METALLIC = 0.0;
	SPECULAR = 0.08;

	float base_alpha = mix(0.09, 0.30, fresnel);
	float rain_alpha = glint_mask * 0.36 + cond * 0.14 + streak_sheen * 0.40;
	ALPHA = clamp(base_alpha + rain_alpha, 0.07, 0.58);
}
