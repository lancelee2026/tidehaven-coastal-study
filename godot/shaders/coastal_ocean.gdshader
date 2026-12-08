shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// TE-G03 Coastal Ocean Shader (inheriting A7 water-a7.js 5-wave oceanShape,
// ground-height.bin bathymetry, dual-layer wind-waves ripples, Beer-Lambert shallow-to-deep
// absorption, Fresnel sky reflection, and noise-broken organic shoreline foam).

uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform vec4 survey = vec4(-24.0, -24.0, 14.0, 26.0);
uniform float outside_bed_y = -5.0;
uniform float reef_seam_x = 10000.0;
uniform bool boat_wave_clock_enabled = false;
uniform float boat_wave_clock = 0.0;
uniform float boat_hull_y = 0.0;
uniform mat3 boat_hull_inverse;
uniform vec4 dry_hull = vec4(0.0);
uniform float waterline_y = 0.034;

uniform float swell = 1.0;
uniform float storm = 0.0;
uniform float sunlight = 1.0;
uniform float sea_roughness = 0.08;
uniform float fog_extinction = 0.0042;
uniform vec2 wind = vec2(-0.55, 0.25);
uniform vec3 sun_direction = vec3(0.49, 0.59, 0.63);
uniform vec3 sky_zenith = vec3(0.18, 0.37, 0.62);
uniform vec3 sky_horizon = vec3(0.62, 0.74, 0.80);
uniform vec3 sun_color = vec3(1.0, 0.90, 0.76);
uniform vec3 fog_color = vec3(0.56, 0.69, 0.76);

// TE-G24-COAST-LIFE opt-in localized nearshore surf & swash rhythm (OFF by default for full fallback compatibility)
uniform bool g24_surf_enabled = false;
uniform vec4 g24_cove_bounds = vec4(-14.0, -32.0, 26.0, 28.0);
// SEA-ART-A01 opt-in jewel-like coastal optical polish (0.0 when OFF or rain-night!)
uniform float a01_art_weight = 0.0;

varying vec3 v_world;
varying vec2 v_slope;

vec3 ocean_shape(vec2 p, float t) {
	vec2 along = normalize(wind + vec2(0.0001, 0.0));
	vec2 across = vec2(-along.y, along.x);
	vec2 dirs[5];
	dirs[0] = vec2(-0.970, 0.243);
	dirs[1] = vec2(-0.854, -0.520);
	dirs[2] = vec2(-0.574, 0.819);
	dirs[3] = normalize(along + 0.41 * across);
	dirs[4] = normalize(along - 0.63 * across);
	float k[5] = float[5](0.366, 0.588, 0.924, 1.47, 2.66);
	float a[5] = float[5](0.105, 0.059, 0.041, 0.020, 0.010);
	vec3 shape = vec3(0.0);
	float wlen = length(wind);
	for (int i = 0; i < 5; i++) {
		float gust = i > 2 ? (0.69 + 2.0 * wlen) : 1.0;
		float phase = k[i] * dot(dirs[i], p) - t * sqrt(9.81 * k[i]) * gust + float(i) * 1.87;
		shape.x += a[i] * sin(phase);
		shape.yz += a[i] * k[i] * cos(phase) * dirs[i];
	}
	return shape * swell;
}

float bed_height(vec2 world_xz) {
	vec2 point = vec2(world_xz.x, -world_xz.y);
	vec2 span = survey.zw - survey.xy;
	vec2 edge = min(point - survey.xy, survey.zw - point);
	float inside = min(edge.x, edge.y);
	if (inside < 0.0) {
		return outside_bed_y;
	}
	ivec2 sz = textureSize(heights, 0);
	vec2 g = clamp((point - survey.xy) / span * vec2(sz - ivec2(1)), vec2(0.0), vec2(sz - ivec2(1)) - vec2(0.001));
	ivec2 i = ivec2(g);
	vec2 f = fract(g);
	float a = texelFetch(heights, i, 0).r;
	float b = texelFetch(heights, i + ivec2(1, 0), 0).r;
	float c = texelFetch(heights, i + ivec2(1, 1), 0).r;
	float d = texelFetch(heights, i + ivec2(0, 1), 0).r;
	float h = a + (f.x >= f.y ? f.x * (b - a) + f.y * (c - b) : f.x * (c - d) + f.y * (d - a));
	return mix(outside_bed_y, h, smoothstep(0.0, 4.0, inside));
}

vec3 eval_sky_radiance(vec3 dir, float blur_amt) {
	float up = clamp(dir.y, 0.0, 1.0);
	float h_curve = pow(1.0 - up, mix(2.6, 1.4, clamp(blur_amt * 0.12, 0.0, 1.0)));
	vec3 col = mix(sky_zenith, sky_horizon, h_curve);
	float sun_dot = max(dot(dir, normalize(sun_direction)), 0.0);
	col += sun_color * sunlight * pow(sun_dot, mix(24.0, 5.0, clamp(blur_amt * 0.14, 0.0, 1.0))) * 0.42;
	return col;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 shape = ocean_shape(wp.xz, boat_wave_clock_enabled ? boat_wave_clock : TIME);
	vec3 cam_w = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float fade = 1.0 - smoothstep(65.0, 130.0, length(wp.xz - cam_w.xz));
	wp.y += shape.x * fade;
	v_slope = shape.yz * fade;
	v_world = wp;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz;
	if (dry_hull.w > 0.5) {
		if (boat_wave_clock_enabled) {
			vec3 local = boat_hull_inverse * (v_world - vec3(dry_hull.x, boat_hull_y, dry_hull.y));
			float span = abs(local.z) / 2.37;
			float section_y = local.y - 0.19 * span * span;
			float height = clamp((section_y + 0.24) / 0.73, 0.0, 1.0);
			float rib = (0.16 + 0.79 * pow(max(0.0, 1.0 - span * span), 0.68)) * (0.49 + 0.51 * height);
			if (span < 0.995 && section_y > -0.24 && section_y < 0.49 && abs(local.x) < rib - 0.006) { discard; }
		} else {
			vec2 delta = p - dry_hull.xy;
			float c = cos(dry_hull.z);
			float s = sin(dry_hull.z);
			vec2 local = vec2(dot(delta,vec2(c,-s)),dot(delta,vec2(s,c)));
			float span = abs(local.y)/2.37;
			float rib = (0.16 + 0.79 * pow(max(0.0,1.0-span*span),0.68))*0.68;
			if (span < 0.97 && abs(local.x) < rib) { discard; }
		}
	}
	vec3 cam_w = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 ray = v_world - cam_w;
	float dist = length(ray);
	vec3 view_dir = -normalize(ray);

	float depth = v_world.y - bed_height(p);
	if (depth < 0.002) {
		discard;
	}

	float detail = 1.0 - smoothstep(14.0, 78.0, dist);
	vec2 uv_r = p * 0.37 - TIME * wind * 0.41;
	vec2 uv_l = mat2(vec2(0.79, 0.61), vec2(-0.61, 0.79)) * p * 0.68 + TIME * wind * 0.137 + vec2(0.18, 0.21);
	vec2 uv_b = mat2(vec2(0.92, -0.392), vec2(0.392, 0.92)) * p * 0.068 - TIME * wind * 0.078;
	vec4 riffle = texture(ripples, uv_r);
	vec4 lace = texture(ripples, uv_l);
	vec4 bands = texture(ripples, uv_b);

	float band_fade = 1.0 - smoothstep(45.0, 155.0, dist);
	vec2 ripple_slope = ((riffle.rg - 0.5) * 0.25 + (lace.rg - 0.5) * 0.125) * detail;
	vec2 broad_slope = (bands.rg - 0.5) * 0.25 * band_fade;
	float footing = min(1.0, 0.46 + depth * 2.9);
	vec2 slope = v_slope + (ripple_slope + broad_slope) * (1.0 + 0.64 * storm) * footing;
	vec3 nrm = normalize(vec3(-slope.x, 1.0, -slope.y));

	float NoV = max(dot(nrm, view_dir), 0.0);
	float fresnel = 0.0204 + 0.9796 * pow(1.0 - NoV, 5.0);
	vec3 refl = reflect(-view_dir, nrm);
	float crest_shadow = mix(0.67, 1.0, smoothstep(-0.18, 0.045, refl.y));
	refl.y = abs(refl.y);
	float rough = sea_roughness + 0.19 * (1.0 - detail);
	vec3 reflection = eval_sky_radiance(refl, 1.0 + rough * 8.0) * crest_shadow;

	// Beer-Lambert shallow turquoise to deep coastal teal absorption
	float optical_path = max(depth, 0.0) / max(0.38, NoV);
	float a01_day = a01_art_weight * (1.0 - storm);
	vec3 shallow_base = mix(vec3(0.085, 0.245, 0.205), vec3(0.050, 0.44, 0.42), a01_day);
	vec3 deep_base = mix(vec3(0.014, 0.095, 0.132), vec3(0.005, 0.092, 0.255), a01_day);
	vec3 shallow_col = mix(shallow_base, vec3(0.006, 0.016, 0.024), storm);
	vec3 deep_col = mix(deep_base, vec3(0.002, 0.007, 0.013), storm);
	vec3 absorb = mix(vec3(0.90, 0.59, 0.43), vec3(0.70, 0.30, 0.21), a01_day);
	vec3 body = mix(deep_col, shallow_col, exp(-absorb * optical_path));
	body *= mix(0.90, 1.07, bands.b);
	vec3 sdir = normalize(sun_direction);
	if (a01_day > 0.001) {
		// Sunlit jewel emerald/aquamarine subsurface scatter through sunlit nearshore & swell crests
		float crest_sss = smoothstep(-0.02, 0.11, v_world.y - waterline_y) * (0.45 + 0.55 * pow(max(dot(view_dir, -sdir), 0.0), 3.0));
		float shallow_glow = exp(-depth * 0.42) * max(sdir.y, 0.25);
		body += vec3(0.03, 0.26, 0.24) * (crest_sss * 0.52 + shallow_glow * 0.22) * sunlight * a01_day;
	}
	float refl_mix = clamp(fresnel * mix(1.05, 0.74, a01_day), 0.0, mix(0.95, 0.84, a01_day));
	vec3 color = mix(body, reflection, refl_mix);

	// Bounded sun/moon glint lobe
	vec3 half_v = normalize(view_dir + sdir);
	float lobe = pow(max(dot(nrm, half_v), 0.0), mix(132.0, 38.0, rough));
	float sun_ndotl = max(0.0, dot(nrm, sdir));
	color += sun_color * sunlight * mix(0.58, 0.72, a01_day) * lobe * band_fade * sun_ndotl;
	if (a01_day > 0.001) {
		// Crisp sparkling sunlight facets dancing on nearshore ripples
		float sparkle = pow(max(dot(nrm, half_v), 0.0), 260.0);
		color += vec3(1.0, 0.96, 0.86) * sunlight * sparkle * 1.15 * detail * sun_ndotl * a01_day;
	}

	// Organic noise-broken shorebreak & swash lace foam (A7 + A8 shore refinement)
	// Broader swell opens and closes patches of breaking water across the graded shore.
	float front = (bands.b - 0.5) * 2.9 + (lace.b - 0.5) * 0.64;
	float phase = depth * 29.0 + TIME * 2.41 + front + p.y * 0.23;
	float breaking_swell = smoothstep(0.25, 0.77, bands.a * 0.66 + riffle.b * 0.34 + max(v_world.y - waterline_y, 0.0));
	float break_line = smoothstep(0.67, 0.98, cos(phase)) * smoothstep(0.012, 0.085, depth) * (1.0 - smoothstep(0.17, 0.43, depth));
	float wash = (1.0 - smoothstep(0.055, 0.36, depth)) * smoothstep(0.020, 0.13, depth);
	float broken = smoothstep(0.32, 0.76, 0.57 * riffle.b + 0.43 * lace.a + 0.26 * (bands.a - 0.5));
	float tendrils = 1.0 - smoothstep(0.025, 0.19, abs(riffle.a + 0.62 * lace.b - 0.79));
	float storm_foam = detail * (break_line * broken * 0.76 + wash * tendrils * broken * 0.38);
	float wind_crest = smoothstep(0.058, 0.12, v_world.y - waterline_y) * smoothstep(0.57, 0.79, riffle.b) * detail;
	storm_foam += wind_crest * (0.12 + 0.30 * storm) * smoothstep(0.4, 2.0, depth);

	float daylight_break = break_line * broken * (0.18 + 0.73 * breaking_swell);
	float wash_patches = smoothstep(0.34, 0.67, bands.a + 0.18 * lace.a);
	float daylight_wash = wash * tendrils * broken * wash_patches * 0.16;
	float daylight_crests = wind_crest * 0.045 * smoothstep(0.42, 1.8, depth);
	float foam = mix(detail * (daylight_break + daylight_wash) + daylight_crests, storm_foam, storm);

	float g24_local_mask = 0.0;
	if (g24_surf_enabled) {
		// Bounded home-cove spatial feather: zero effect on far sea or unrelated coastlines.
		float bx = smoothstep(g24_cove_bounds.x, g24_cove_bounds.x + 6.0, p.x) * (1.0 - smoothstep(g24_cove_bounds.z - 6.0, g24_cove_bounds.z, p.x));
		float bz = smoothstep(g24_cove_bounds.y, g24_cove_bounds.y + 6.0, p.y) * (1.0 - smoothstep(g24_cove_bounds.w - 6.0, g24_cove_bounds.w, p.y));
		float cove_mask = bx * bz * detail;
		g24_local_mask = cove_mask;
		if (cove_mask > 0.001) {
			float t_surf = boat_wave_clock_enabled ? boat_wave_clock : TIME;
			// Natural multi-set swell cadence so surf surges and ebbs organically rather than a static band.
			float set_env = 0.35 + 0.65 * (0.5 + 0.5 * sin(t_surf * 0.46 + p.y * 0.075 + bands.b * 2.4)) * (0.55 + 0.45 * sin(t_surf * 0.27 - p.y * 0.055 + bands.a * 1.8));
			float surge_shift = 0.065 * sin(t_surf * 0.92 + p.y * 0.13 + front * 0.65) * set_env;
			float d_swash = max(depth + surge_shift, 0.0);

			// Rolling shallow breaker train advancing toward shore
			float roll_phase = depth * 18.5 + t_surf * 2.10 + front * 1.15 + p.y * 0.19;
			float crest_train = smoothstep(0.54, 0.96, cos(roll_phase)) * smoothstep(0.055, 0.16, depth) * (1.0 - smoothstep(0.28, 0.68, depth));
			float breaker_lace = smoothstep(0.26, 0.72, 0.52 * riffle.b + 0.48 * lace.a + 0.22 * (bands.a - 0.5));
			float g24_breaker = crest_train * breaker_lace * (0.34 + 0.58 * set_env);

			// Advancing & retreating lacy swash sheet over shallow sand/reef edge
			float swash_band = smoothstep(0.008, 0.055, d_swash) * (1.0 - smoothstep(0.09, 0.30, d_swash));
			float swash_pulse = 0.30 + 0.70 * smoothstep(-0.35, 0.85, sin(t_surf * 0.92 + p.y * 0.13 + front * 0.70));
			float g24_swash = swash_band * tendrils * breaker_lace * swash_pulse * (0.28 + 0.38 * set_env);

			float g24_extra = cove_mask * (g24_breaker + g24_swash) * mix(1.0, 0.82, storm);
			foam = clamp(foam + g24_extra, 0.0, 0.92);
		}
	}

	vec3 foam_col = mix(mix(vec3(0.76, 0.81, 0.80), vec3(0.92, 0.96, 0.97), a01_day), vec3(0.14, 0.18, 0.21), storm);
	float foam_cap = 0.82;
	if (g24_local_mask > 0.0) {
		vec3 g24_foam_col = mix(mix(vec3(0.83, 0.87, 0.86), vec3(0.95, 0.98, 0.99), a01_day), vec3(0.16, 0.20, 0.23), storm);
		foam_col = mix(foam_col, g24_foam_col, g24_local_mask);
		foam_cap = mix(0.82, mix(0.86, 0.88, a01_day), g24_local_mask);
	}
	color = mix(color, foam_col, min(foam_cap, foam));

	float haze = 1.0 - exp(-fog_extinction * dist);
	color = mix(color, fog_color, clamp(haze, 0.0, 0.92));

	float below = smoothstep(0.04, 0.48, waterline_y - cam_w.y);
	// Snell's window. Outside the window the underside returns a moving blue reflection.
	float opening = max(0.0, dot(nrm, -view_dir));
	float sky_aperture = smoothstep(0.62, 0.73, opening);
	vec3 aperture_ray = normalize(vec3(-view_dir.x, abs(view_dir.y), -view_dir.z));
	vec3 internal_reflection = mix(vec3(0.014, 0.076, 0.095), vec3(0.049, 0.25, 0.28), bands.b * 0.65 + 0.20);
	if (a01_day > 0.001) {
		internal_reflection = mix(internal_reflection, mix(vec3(0.022, 0.14, 0.21), vec3(0.08, 0.42, 0.48), bands.b * 0.65 + 0.22), a01_day);
	}
	vec3 under_color = mix(internal_reflection, eval_sky_radiance(aperture_ray, 4.2), sky_aperture * 0.80);
	color = mix(color, under_color * mix(0.85, 0.29, storm), below * step(5.0, cam_w.x));
	float shore_alpha = smoothstep(0.004, 0.14, depth);
	if (a01_day > 0.001) {
		// Crystal-clear shallow edge letting sunlit sand & tidal pebbles show clearly through ankle-to-waist water
		float clear_shallow = smoothstep(0.004, 0.07, depth) * mix(0.36, 0.96, smoothstep(0.06, 1.55, depth));
		shore_alpha = mix(shore_alpha, clear_shallow, a01_day);
	}
	float reef_transparency = mix(1.0, mix(0.77, 0.74, a01_day), smoothstep(reef_seam_x, reef_seam_x + 12.0, v_world.x));
	ALPHA = clamp(max(shore_alpha * reef_transparency, foam * 0.90), 0.0, 0.97);
	ALBEDO = color;
}
