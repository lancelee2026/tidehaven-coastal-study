shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;

// TE-G03 Coastal Ocean Shader (inheriting A7 water-a7.js 5-wave oceanShape,
// ground-height.bin bathymetry, dual-layer wind-waves ripples, Beer-Lambert shallow-to-deep
// absorption, Fresnel sky reflection, and noise-broken organic shoreline foam).

uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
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
// SEA-ART-A03 opt-in nearshore rock-impact surf, cellular swash, dinghy meniscus & underwater TIR (0.0 when OFF!)
uniform float a03_surf_weight = 0.0;
uniform vec4 a03_cove_rocks[10];
uniform int a03_cove_rock_count = 0;
// TE-OCEAN-ENERGY-01 S2-B unified ocean optics & wave contract (0.0 when OFF or --no-ocean-s2b)
uniform float s2b_optics_weight = 0.0;
uniform float s2b_fft_weight = 0.0;
uniform int s2b_fft_cascades = 0;
uniform vec4 s2b_fft_map_scales[4];
uniform sampler2DArray s2b_fft_displacements : filter_linear, repeat_enable;
uniform sampler2DArray s2b_fft_normals : filter_linear, repeat_enable;

varying vec3 v_world;
varying vec2 v_slope;
varying float v_fft_height;
varying float v_fft_mask;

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

float _s2b_hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float _s2b_noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(_s2b_hash21(i), _s2b_hash21(i + vec2(1.0, 0.0)), f.x),
		mix(_s2b_hash21(i + vec2(0.0, 1.0)), _s2b_hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

// S2-B B1: Real sky + drifting cloud reflection matching coastal_sky.gdshader across day/overcast/rain-night
vec3 eval_s2b_sky_reflection(vec3 dir, float rough_amt, float t_clock) {
	vec3 d = normalize(vec3(dir.x, max(dir.y, 0.002), dir.z));
	float up = clamp(d.y, 0.0, 1.0);
	vec3 sdir = normalize(sun_direction);
	float sun_dot = max(dot(d, sdir), 0.0);

	// Day azure gradient -> overcast steel -> rain-night deep storm indigo
	vec3 day_z = vec3(0.055, 0.28, 0.72);
	vec3 day_m = vec3(0.18, 0.52, 0.86);
	vec3 day_h = vec3(0.58, 0.82, 0.94);
	vec3 day_sky = mix(day_m, day_z, smoothstep(0.06, 0.56, up));
	day_sky = mix(day_sky, day_h, pow(1.0 - up, 3.4));
	day_sky += sun_color * pow(sun_dot, 10.0) * 0.24 * sunlight;
	day_sky += sun_color * pow(sun_dot, 72.0) * 0.55 * sunlight;

	vec3 storm_sky = mix(sky_zenith, sky_horizon, pow(1.0 - up, 2.0));
	vec3 sky_col = mix(day_sky, storm_sky, clamp(storm * 0.95 + (1.0 - sunlight) * 0.55, 0.0, 1.0));

	// 2-octave drifting cumulus cloud reflection (softened by surface roughness)
	vec2 dome_uv = d.xz / (d.y + 0.22);
	vec2 drift = vec2(t_clock * 0.006, t_clock * 0.0028);
	float c1 = _s2b_noise2(dome_uv * vec2(0.68, 0.96) + drift + vec2(3.1, 7.6));
	float c2 = _s2b_noise2(dome_uv * 1.48 - drift * 0.45 + vec2(6.3, 1.4));
	float cloud_shape = c1 * 0.68 + c2 * 0.32;
	float c_cov = mix(0.36, 0.72, storm);
	float c_thresh = mix(0.61, 0.33, c_cov);
	float c_mask = smoothstep(c_thresh, c_thresh + 0.18 + rough_amt * 0.25, cloud_shape) * smoothstep(0.012, 0.10, d.y);
	vec3 cloud_lit = mix(vec3(1.12, 1.09, 1.03), vec3(0.16, 0.22, 0.30), storm);
	vec3 cloud_shd = mix(vec3(0.52, 0.68, 0.84), vec3(0.07, 0.11, 0.17), storm);
	vec3 cloud_col = mix(cloud_shd, cloud_lit, smoothstep(0.25, 0.78, c1 + sun_dot * 0.22));
	sky_col = mix(sky_col, cloud_col, c_mask * mix(0.74, 0.52, storm) * (1.0 - clamp(rough_amt * 0.55, 0.0, 0.45)));
	return sky_col;
}

// bluetime@72c124f directional underwater in-scatter gradient (waterLight)
vec3 eval_s2b_water_light(vec3 ray, float storm_w, float sun_w) {
	float up = clamp(ray.y * 0.5 + 0.5, 0.0, 1.0);
	float mu = max(dot(ray, normalize(sun_direction)), 0.0);
	vec3 day_wl = mix(vec3(0.005, 0.052, 0.095), vec3(0.052, 0.34, 0.43), pow(up, 1.65)) + vec3(0.14, 0.20, 0.19) * pow(mu, 28.0) * sun_w;
	vec3 storm_wl = mix(vec3(0.003, 0.016, 0.028), vec3(0.015, 0.058, 0.082), pow(up, 1.6));
	return mix(day_wl, storm_wl, clamp(storm_w, 0.0, 1.0));
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t_w = boat_wave_clock_enabled ? boat_wave_clock : TIME;
	vec3 shape = ocean_shape(wp.xz, t_w);
	vec3 cam_w = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float cam_dist = length(wp.xz - cam_w.xz);
	float fade = s2b_optics_weight > 0.001
		? (1.0 - smoothstep(140.0, 290.0, cam_dist))
		: (1.0 - smoothstep(65.0, 130.0, cam_dist));
	float v_bed = bed_height(wp.xz);
	float v_depth = waterline_y - v_bed;
	float shore_calm = s2b_optics_weight > 0.001 ? smoothstep(0.04, 0.90, v_depth) : 1.0;
	wp.y += shape.x * fade * shore_calm;
	v_slope = shape.yz * fade * shore_calm;

	v_fft_height = 0.0;
	v_fft_mask = 0.0;
	if (s2b_fft_weight > 0.001 && s2b_fft_cascades > 0) {
		float fft_shore = smoothstep(0.90, 6.2, v_depth) * smoothstep(14.0, 52.0, wp.x);
		float fft_boat = mix(1.0, smoothstep(2.4, 6.4, length(wp.xz - dry_hull.xy)), step(0.5, dry_hull.w));
		float fft_dist = 1.0 - smoothstep(95.0, 205.0, cam_dist);
		float fft_m = fft_shore * fft_boat * fft_dist * s2b_fft_weight;
		if (fft_m > 0.001) {
			vec3 fft_disp = vec3(0.0);
			int nc = min(s2b_fft_cascades, 4);
			for (int i = 0; i < nc; i++) {
				vec4 sc = s2b_fft_map_scales[i];
				fft_disp += texture(s2b_fft_displacements, vec3(wp.xz * sc.xy, float(i))).xyz * sc.z;
			}
			vec3 bounded = vec3(fft_disp.x * 0.26, fft_disp.y, fft_disp.z * 0.26) * fft_m;
			wp += bounded;
			v_fft_height = bounded.y;
			v_fft_mask = fft_m;
		}
	}

	v_world = wp;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world.xz;
	float a03_hull_collar = 0.0;
	if (dry_hull.w > 0.5) {
		if (boat_wave_clock_enabled) {
			vec3 local = boat_hull_inverse * (v_world - vec3(dry_hull.x, boat_hull_y, dry_hull.y));
			float span = abs(local.z) / 2.37;
			float section_y = local.y - 0.19 * span * span;
			float height = clamp((section_y + 0.24) / 0.73, 0.0, 1.0);
			float rib = (0.16 + 0.79 * pow(max(0.0, 1.0 - span * span), 0.68)) * (0.49 + 0.51 * height);
			if (span < 0.995 && section_y > -0.24 && section_y < 0.49 && abs(local.x) < rib - 0.006) { discard; }
			if (a03_surf_weight > 0.001 && span < 1.18 && section_y > -0.30 && section_y < 0.45) {
				float rib_edge = (0.16 + 0.79 * pow(max(0.0, 1.0 - min(span, 1.0) * min(span, 1.0)), 0.68)) * (0.49 + 0.51 * height);
				float dx_h = max(0.0, abs(local.x) - rib_edge);
				float dz_h = max(0.0, abs(local.z) - 2.34);
				float h_gap = length(vec2(dx_h, dz_h));
				a03_hull_collar = (1.0 - smoothstep(0.02, 0.46, h_gap)) * a03_surf_weight;
			}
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

	vec2 fft_slope = vec2(0.0);
	float fft_jacobian_foam = 0.0;
	if (s2b_fft_weight > 0.001 && s2b_fft_cascades > 0) {
		int nc = min(s2b_fft_cascades, 4);
		for (int i = 0; i < nc; i++) {
			vec4 sc = s2b_fft_map_scales[i];
			vec4 nf = texture(s2b_fft_normals, vec3(p * sc.xy, float(i)));
			fft_slope += nf.xy * sc.w;
			fft_jacobian_foam += max(nf.w, 0.0);
		}
		float fft_n_fade = mix(0.22, 1.0, exp(-dist * 0.0082));
		float fft_n_shore = smoothstep(0.18, 2.2, depth);
		fft_slope *= fft_n_fade * fft_n_shore * s2b_fft_weight;
		fft_jacobian_foam *= fft_n_shore * exp(-dist * 0.0045) * s2b_fft_weight;
	}

	float legacy_slope_mix = mix(1.0, 0.58, s2b_fft_weight * smoothstep(0.5, 3.0, depth));
	vec2 slope = v_slope + (ripple_slope + broad_slope) * (1.0 + 0.64 * storm) * footing * legacy_slope_mix + fft_slope;
	vec3 nrm = normalize(vec3(-slope.x, 1.0, -slope.y));

	float NoV = max(dot(nrm, view_dir), 0.0);
	float fresnel = 0.0204 + 0.9796 * pow(1.0 - NoV, 5.0);
	vec3 refl = reflect(-view_dir, nrm);
	float crest_shadow = mix(0.67, 1.0, smoothstep(-0.18, 0.045, refl.y));
	refl.y = abs(refl.y);
	float rough = sea_roughness + 0.19 * (1.0 - detail);
	float t_opt = boat_wave_clock_enabled ? boat_wave_clock : TIME;
	vec3 reflection = eval_sky_radiance(refl, 1.0 + rough * 8.0) * crest_shadow;
	if (s2b_optics_weight > 0.001) {
		vec3 s2b_refl = eval_s2b_sky_reflection(refl, rough, t_opt) * mix(0.76, 1.0, smoothstep(-0.16, 0.05, refl.y));
		reflection = mix(reflection, s2b_refl, s2b_optics_weight);
	}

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

	// S2-B B1: Real screen-depth seabed refraction & Beer-Lambert optical transmission (eliminates plastic membrane feel)
	float s2b_edge_depth = depth;
	bool s2b_used_refraction = false;
	float s2b_below_pre = smoothstep(-0.025, 0.14, v_world.y - cam_w.y);
	if (s2b_optics_weight > 0.001 && s2b_below_pre < 0.95) {
		float raw_d = texture(depth_tex, SCREEN_UV).r;
		float frag_z = -VERTEX.z;
		bool hit_sky = (raw_d <= 0.00002);
		float scene_z = frag_z + 28.0;
		if (!hit_sky) {
			vec4 vs = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_d, 1.0);
			scene_z = -vs.z / max(abs(vs.w), 0.0001);
		}
		float base_ray_depth = max(scene_z - frag_z, 0.0);
		float refract_strength = clamp(0.018 * smoothstep(0.04, 1.4, base_ray_depth) * (1.0 - smoothstep(18.0, 58.0, dist)), 0.0, 0.022);
		vec2 ref_uv = clamp(SCREEN_UV + vec2(slope.x, -slope.y) * refract_strength, vec2(0.003), vec2(0.997));
		float ref_raw_d = texture(depth_tex, ref_uv).r;
		float ref_z = scene_z;
		bool ref_valid = false;
		if (ref_raw_d > 0.00002) {
			vec4 rvs = INV_PROJECTION_MATRIX * vec4(ref_uv * 2.0 - 1.0, ref_raw_d, 1.0);
			float rz = -rvs.z / max(abs(rvs.w), 0.0001);
			if (rz > frag_z + 0.015) {
				ref_z = rz;
				ref_valid = true;
			}
		}
		vec2 final_uv = ref_valid ? ref_uv : SCREEN_UV;
		float water_ray_len = ref_valid ? max(ref_z - frag_z, 0.0) : base_ray_depth;
		float vert_depth_est = max(water_ray_len * max(abs(view_dir.y), 0.25), 0.0);
		s2b_edge_depth = hit_sky ? depth : min(depth, max(vert_depth_est, 0.004));
		if (!hit_sky && water_ray_len < 36.0) {
			vec3 seabed_rgb = texture(screen_tex, final_uv).rgb;
			vec3 sigma_day = vec3(0.46, 0.145, 0.088);
			vec3 sigma_storm = vec3(0.68, 0.34, 0.25);
			vec3 sigma = mix(sigma_day, sigma_storm, storm);
			vec3 trans = exp(-water_ray_len * sigma);
			// Volume scatter deepens from sunlit turquoise in shallows to rich coastal sapphire-teal in depth
			vec3 vol_shallow = mix(vec3(0.028, 0.23, 0.26), vec3(0.006, 0.018, 0.028), storm);
			vec3 vol_deep = mix(vec3(0.008, 0.095, 0.165), vec3(0.003, 0.010, 0.018), storm);
			vec3 vol_scatter = mix(vol_shallow, vol_deep, 1.0 - exp(-water_ray_len * 0.14));
			vol_scatter *= mix(0.88, 1.10, bands.b);
			// Wave-face trough self-shading (bluetime surface-view.ts 1 - 0.18*face + 3D FFT trough depth)
			float trough_shade = clamp(1.0 - 0.22 * max(-dot(slope, normalize(sdir.xz + vec2(0.001))), 0.0) + clamp(v_fft_height * 0.42, -0.16, 0.16), 0.70, 1.12);
			vec3 s2b_body = (seabed_rgb * trans + vol_scatter * (1.0 - trans)) * trough_shade;
			if (sunlight > 0.05) {
				float crest_h = smoothstep(-0.015, 0.18, (v_world.y - waterline_y) + v_fft_height * 0.65);
				float back_lit = pow(max(dot(view_dir, -sdir), 0.0), 3.0);
				s2b_body += vec3(0.026, 0.25, 0.24) * crest_h * (0.38 + 0.68 * back_lit) * sunlight * (1.0 - storm);
			}
			body = mix(body, s2b_body, s2b_optics_weight);
			s2b_used_refraction = true;
		} else {
			// Open-sea far horizon: rich 3D FFT deep-water volume, dark wave troughs & sunlit emerald crests
			float trough_shade = clamp(1.0 - 0.26 * max(-dot(slope, normalize(sdir.xz + vec2(0.001))), 0.0) + clamp(v_fft_height * 0.48, -0.22, 0.20), 0.64, 1.14);
			vec3 open_body = mix(vec3(0.006, 0.075, 0.145), vec3(0.018, 0.195, 0.255), smoothstep(0.18, 0.86, bands.b * 0.55 + clamp(v_fft_height * 1.4 + 0.45, 0.0, 1.0) * 0.45));
			if (sunlight > 0.05) {
				float open_crest = smoothstep(0.04, 0.34, v_fft_height + (v_world.y - waterline_y) * 0.6);
				float open_back = pow(max(dot(view_dir, -sdir), 0.0), 3.0);
				open_body += vec3(0.018, 0.24, 0.23) * open_crest * (0.32 + 0.72 * open_back) * sunlight * (1.0 - storm);
			}
			open_body = mix(open_body, vec3(0.003, 0.009, 0.016), storm) * trough_shade;
			body = mix(body, open_body, s2b_optics_weight);
			s2b_used_refraction = true;
		}
	}

	float refl_mix = clamp(fresnel * mix(1.05, 0.74, a01_day), 0.0, mix(0.95, 0.84, a01_day));
	if (s2b_optics_weight > 0.001) {
		float s2b_fresnel = 0.032 + 0.968 * pow(1.0 - NoV, 4.6);
		float s2b_rmix = mix(0.08, 0.86, s2b_fresnel) * mix(1.0, 0.85, storm);
		refl_mix = mix(refl_mix, s2b_rmix, s2b_optics_weight);
	}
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
			if (a03_surf_weight > 0.001) {
				// SEA-ART-A03 (OUT-05): Real dynamic nearshore surf inside bounded cove_mask:
				// 1) Multi-scale cellular foam lace web (airy bubble cells & filaments, not flat white fill)
				vec2 adv_uv1 = p * 0.58 + vec2(t_surf * 0.11, -t_surf * 0.05) + (bands.rg - 0.5) * 0.35;
				vec2 adv_uv2 = mat2(vec2(0.84, -0.54), vec2(0.54, 0.84)) * p * 1.18 - vec2(t_surf * 0.07, t_surf * 0.09);
				vec4 cell_a = texture(ripples, adv_uv1);
				vec4 cell_b = texture(ripples, adv_uv2);
				float cell_net = 1.0 - smoothstep(0.06, 0.28, abs(cell_a.b * 0.62 + cell_b.a * 0.38 - 0.52));
				float fine_bubbles = smoothstep(0.38, 0.80, cell_a.a * 0.55 + cell_b.b * 0.45);
				float airy_lace = clamp(cell_net * 0.72 + fine_bubbles * 0.42, 0.0, 1.0);

				// 2) Asymmetric advancing shorebreak surge lip + slow-draining lacy backwash dissipation
				float swash_cycle = fract(t_surf * 0.165 + p.y * 0.022 + bands.b * 0.28);
				float runup = smoothstep(0.0, 0.34, swash_cycle) * (1.0 - smoothstep(0.46, 0.96, swash_cycle));
				float drain_decay = smoothstep(0.24, 0.42, swash_cycle) * (1.0 - smoothstep(0.48, 0.98, swash_cycle));
				float d_edge = max(depth + 0.085 * runup * set_env - 0.025, 0.0);
				// Break shoreline lip organically into natural irregular wave-tongue patches (not a continuous stripe)
				float shore_breakup = smoothstep(0.20, 0.80, bands.a * 0.58 + cell_a.b * 0.42);
				float leading_lip = exp(-pow((d_edge - 0.024) / 0.020, 2.0)) * smoothstep(0.06, 0.36, runup) * (0.28 + 0.72 * shore_breakup) * (0.45 + 0.55 * fine_bubbles);
				float trailing_sheet = smoothstep(0.018, 0.072, d_edge) * (1.0 - smoothstep(0.11, 0.42, d_edge)) * drain_decay * airy_lace * (0.35 + 0.65 * shore_breakup) * (0.45 + 0.45 * set_env);

				// S2-B B3: Crisp lacy shoreline swash & slope-coupled shoaling (eliminates blurry cloudy shore band)
				if (s2b_optics_weight > 0.001) {
					vec2 b_eps = vec2(0.35, 0.0);
					float b_gx = bed_height(p + b_eps.xy) - bed_height(p - b_eps.xy);
					float b_gz = bed_height(p + b_eps.yx) - bed_height(p - b_eps.yx);
					float bed_slope = clamp(length(vec2(b_gx, b_gz)) * 1.4, 0.15, 1.0);
					// Irregular along-shore wave tongues + delicate open-cell lace veins showing refracted sand inside
					float tongue_n = _s2b_noise2(vec2(p.y * 0.24, t_surf * 0.08)) * 0.14 + _s2b_noise2(vec2(p.y * 0.62, p.x * 0.35 - t_surf * 0.14)) * 0.06;
					float s2b_d = max(depth + (0.095 * runup * set_env + tongue_n - 0.075), 0.0);
					vec4 lace_hi = texture(ripples, p * 2.15 + vec2(t_surf * 0.14 * (0.5 - runup), -t_surf * 0.06));
					float fine_veins = 1.0 - smoothstep(0.035, 0.16, abs(cell_a.b * 0.55 + lace_hi.a * 0.45 - 0.54));
					float micro_beads = smoothstep(0.52, 0.88, lace_hi.b * 0.6 + cell_b.b * 0.4);
					float crisp_lace = clamp(fine_veins * 0.85 + micro_beads * 0.45, 0.0, 1.0);
					float s2b_lip = exp(-pow((s2b_d - 0.022) / 0.014, 2.0)) * smoothstep(0.05, 0.32, runup) * (0.35 + 0.65 * shore_breakup) * (0.55 + 0.45 * micro_beads) * (0.65 + 0.55 * bed_slope);
					float s2b_backwash = smoothstep(0.015, 0.065, s2b_d) * (1.0 - smoothstep(0.10, 0.44, s2b_d)) * drain_decay * crisp_lace * (0.32 + 0.68 * shore_breakup);
					leading_lip = mix(leading_lip, s2b_lip * 1.15, s2b_optics_weight);
					trailing_sheet = mix(trailing_sheet, s2b_backwash * 0.88, s2b_optics_weight);
					airy_lace = mix(airy_lace, crisp_lace, s2b_optics_weight * 0.75);
				}

				// 3) Rolling nearshore wave-crest foam curl (sunlit translucent day / energetic storm night)
				float crest_height = smoothstep(0.022, 0.095, v_world.y - waterline_y + 0.03 * storm);
				float rolling_lip = smoothstep(0.58, 0.95, cos(roll_phase)) * smoothstep(0.09, 0.26, depth) * (1.0 - smoothstep(0.45, 1.35, depth));
				float crest_curl = (rolling_lip * (0.42 + 0.58 * crest_height) + crest_height * 0.45 * storm) * airy_lace * (0.38 + 0.62 * set_env);

				// 4) Real rock-contact impact foam collars around live waterline cove boulders
				float rock_foam = 0.0;
				int r_count = min(a03_cove_rock_count, 10);
				for (int ri = 0; ri < 10; ri++) {
					if (ri >= r_count) { break; }
					vec4 rk = a03_cove_rocks[ri];
					vec2 r_vec = p - rk.xy;
					float r_len = length(r_vec);
					float rd = r_len - rk.z;
					if (rd > -0.40 && rd < 2.35) {
						if (s2b_optics_weight > 0.001) {
							// S2-B B3: Asymmetric seaward-biased wave-strike foam (synced to rock_splash_s2b, zero circular ring!)
							float w_period = mix(4.65, 3.35, storm);
							float w_phase = rk.x * 0.366 - rk.y * 0.092 + float(ri) * 1.17;
							float cycle_u = mod(t_surf + w_phase * 0.72, w_period) / w_period;
							float strike = smoothstep(0.0, 0.09, cycle_u) * (1.0 - smoothstep(0.24, 0.76, cycle_u));
							vec2 r_dir = r_vec / max(r_len, 0.001);
							// Incoming swell arrives from seaward (+X) -> stronger surge on seaward & flank faces
							float seaward_bias = clamp(0.42 + 0.58 * dot(r_dir, vec2(0.92, -0.25)), 0.18, 1.0);
							float irregular_rd = rd + (cell_a.b - 0.5) * 0.28 + (bands.a - 0.5) * 0.22;
							float splash_collar = exp(-pow(max(irregular_rd + 0.03, 0.0) / mix(0.20, 0.34, strike), 2.0)) * (0.32 + 0.68 * strike) * seaward_bias;
							float frothy_trail = (1.0 - smoothstep(0.04, mix(0.75, 1.45, strike), max(irregular_rd, 0.0))) * airy_lace * (0.28 + 0.72 * strike) * seaward_bias;
							rock_foam = max(rock_foam, (splash_collar * (0.55 + 0.45 * fine_bubbles) + frothy_trail * 0.72) * smoothstep(0.005, 0.075, depth));
						} else {
							float impact_wave = 0.5 + 0.5 * sin(t_surf * 1.48 - rk.x * 0.36 + rk.w + front * 0.55);
							float impact_pulse = pow(impact_wave, 1.5);
							float tight_collar = exp(-pow(max(rd + 0.04, 0.0) / mix(0.24, 0.36, storm), 2.0)) * (0.56 + 0.44 * impact_pulse);
							float ring_r = 0.14 + impact_wave * mix(0.88, 1.32, storm);
							float radial_ring = exp(-pow((rd - ring_r) / 0.25, 2.0)) * (1.0 - smoothstep(0.60, 1.75, rd)) * airy_lace * (0.45 + 0.55 * impact_pulse);
							float rock_apron = (1.0 - smoothstep(0.06, 1.30, max(rd, 0.0))) * airy_lace * 0.38;
							rock_foam = max(rock_foam, (tight_collar * (0.68 + 0.32 * fine_bubbles) + radial_ring + rock_apron) * smoothstep(0.005, 0.075, depth));
						}
					}
				}

				float a03_surf = (leading_lip * 0.66 + trailing_sheet * 0.60 + crest_curl * 0.52 + rock_foam * mix(0.95, 1.15, storm)) * mix(1.0, 1.18, storm);
				float aerated_halo = cove_mask * clamp(crest_curl * 0.55 + rock_foam * 0.45 + trailing_sheet * 0.35, 0.0, 1.0) * (1.0 - storm) * a03_surf_weight;
				color = mix(color, vec3(0.22, 0.62, 0.60) * mix(0.6, 1.0, sunlight), aerated_halo * 0.28);
				g24_extra = mix(g24_extra, cove_mask * a03_surf, a03_surf_weight);
			}
			foam = clamp(foam + g24_extra, 0.0, mix(0.92, 0.94, a03_surf_weight));
		}
	}

	// SEA-ART-A03 (G22-HULL-WATER-EDGE): Localized dinghy waterline contact meniscus & lap foam
	if (a03_hull_collar > 0.001) {
		float t_hull = boat_wave_clock_enabled ? boat_wave_clock : TIME;
		float hull_lap = 0.55 + 0.45 * sin(t_hull * 2.3 + p.x * 2.1 + p.y * 1.9 + riffle.b * 3.0);
		float hull_foam = a03_hull_collar * (0.34 + 0.44 * hull_lap) * smoothstep(0.24, 0.78, riffle.b * 0.6 + lace.a * 0.4);
		color *= mix(1.0, 0.78, a03_hull_collar * (1.0 - hull_foam));
		foam = clamp(foam + hull_foam * 0.58, 0.0, 0.94);
	}

	// S2-B B3: Physically driven open-sea FFT Jacobian & steep-crest whitecaps (lacy wind-drifted streaks, zero tiled dots)
	if (s2b_fft_weight > 0.001 && (fft_jacobian_foam > 0.001 || v_fft_height > 0.05)) {
		vec2 wc_drift = vec2(-t_opt * 0.12, t_opt * 0.04);
		vec4 wc_a = texture(ripples, p * 0.42 + wc_drift);
		vec4 wc_b = texture(ripples, mat2(vec2(0.86, -0.51), vec2(0.51, 0.86)) * p * 0.96 - wc_drift * 0.7);
		float wc_lace = 1.0 - smoothstep(0.05, 0.24, abs(wc_a.b * 0.58 + wc_b.a * 0.42 - 0.53));
		float wc_bubbles = smoothstep(0.30, 0.82, wc_a.a * 0.55 + wc_b.b * 0.45);
		float wc_pattern = clamp(wc_lace * 0.72 + wc_bubbles * 0.48, 0.0, 1.0);
		float crest_steep = smoothstep(mix(0.14, 0.07, storm), mix(0.34, 0.22, storm), v_fft_height) * smoothstep(0.14, 0.45, length(fft_slope));
		float jac_energy = smoothstep(mix(0.26, 0.12, storm), mix(0.95, 0.58, storm), fft_jacobian_foam + crest_steep * 0.55);
		float open_wc = jac_energy * wc_pattern * (0.58 + 0.42 * bands.a) * smoothstep(2.0, 7.0, depth) * (1.0 - smoothstep(130.0, 260.0, dist));
		// Subtle aerated turquoise water halo beneath active open-sea whitecaps
		color = mix(color, vec3(0.14, 0.48, 0.52) * mix(0.65, 1.0, sunlight), open_wc * 0.34 * (1.0 - storm));
		foam = clamp(foam + open_wc * mix(0.76, 0.95, storm), 0.0, 0.95);
	}

	vec3 foam_col = mix(mix(vec3(0.76, 0.81, 0.80), vec3(0.92, 0.96, 0.97), a01_day), vec3(0.14, 0.18, 0.21), storm);
	float foam_cap = 0.82;
	if (g24_local_mask > 0.0) {
		vec3 a03_storm_foam = mix(vec3(0.16, 0.20, 0.23), vec3(0.26, 0.33, 0.38), a03_surf_weight);
		vec3 a03_day_foam = mix(vec3(0.95, 0.98, 0.99), vec3(0.96, 0.985, 0.995), a03_surf_weight);
		vec3 g24_foam_col = mix(mix(vec3(0.83, 0.87, 0.86), a03_day_foam, a01_day), a03_storm_foam, storm);
		foam_col = mix(foam_col, g24_foam_col, g24_local_mask);
		foam_cap = mix(0.82, mix(0.86, mix(0.88, 0.90, a03_surf_weight), a01_day), g24_local_mask);
	}
	color = mix(color, foam_col, min(foam_cap, foam));

	float haze = 1.0 - exp(-fog_extinction * dist);
	vec3 far_fog = fog_color;
	if (s2b_optics_weight > 0.001) {
		vec3 horiz_ray = normalize(vec3(ray.x, max(0.010, ray.y), ray.z));
		vec3 horiz_sky = eval_s2b_sky_reflection(horiz_ray, 0.18, t_opt);
		vec3 marine_horiz = mix(vec3(0.34, 0.58, 0.74), vec3(0.045, 0.075, 0.115), storm);
		float far_edge = smoothstep(185.0, 415.0, dist);
		far_fog = mix(fog_color, mix(marine_horiz, horiz_sky, 0.48), s2b_optics_weight * mix(0.35, 1.0, far_edge));
		haze = max(haze * mix(1.0, 0.72, s2b_optics_weight), far_edge * 0.92 * s2b_optics_weight);
	}
	color = mix(color, far_fog, clamp(haze, 0.0, mix(0.92, 0.94, s2b_optics_weight)));

	float below = smoothstep(0.04, 0.48, waterline_y - cam_w.y);
	if (s2b_optics_weight > 0.001) {
		// Wave-coupled continuous waterline meniscus (adapting bluetime lensWaterline semantics to actual wave height)
		below = mix(below, smoothstep(-0.025, 0.14, v_world.y - cam_w.y), s2b_optics_weight);
	}
	// Snell's window. Outside the window the underside returns a moving blue reflection.
	float opening = max(0.0, dot(nrm, -view_dir));
	float sky_aperture = smoothstep(0.62, 0.73, opening);
	vec3 aperture_ray = normalize(vec3(-view_dir.x, abs(view_dir.y), -view_dir.z));
	vec3 internal_reflection = mix(vec3(0.014, 0.076, 0.095), vec3(0.049, 0.25, 0.28), bands.b * 0.65 + 0.20);
	if (a01_day > 0.001) {
		internal_reflection = mix(internal_reflection, mix(vec3(0.022, 0.14, 0.21), vec3(0.08, 0.42, 0.48), bands.b * 0.65 + 0.22), a01_day);
	}
	vec3 under_color = mix(internal_reflection, eval_sky_radiance(aperture_ray, 4.2), sky_aperture * 0.80);
	float s2b_snell_cap = sky_aperture;
	if (s2b_optics_weight > 0.001 && below > 0.001) {
		// S2-B-R01 (OP-11): Live moving JONSWAP FFT + base swell + un-warped capillary ripples
		// driving physical Snell's window refraction + moving TIR wave facets (zero oil-film marbling, zero dot-grid)
		float uw_mip = clamp(log2(max(length(fwidth(p)) * 1.55, 1.0)), 0.0, 2.2);
		float cap_fade = 1.0 - smoothstep(6.0, 26.0, dist);
		vec2 cap_a = textureLod(ripples, p * 0.44 - vec2(t_opt * 0.42, -t_opt * 0.25), uw_mip).rg - 0.5;
		vec2 cap_b = textureLod(ripples, mat2(vec2(0.81, -0.58), vec2(0.58, 0.81)) * p * 0.76 + vec2(t_opt * 0.29, t_opt * 0.34), uw_mip + 0.3).rg - 0.5;
		vec2 uw_fft = fft_slope * 1.25;
		if (s2b_fft_weight > 0.001 && s2b_fft_cascades > 0 && depth <= 2.2) {
			// Ensure shallow reef underside (<2.2m depth) still receives live moving FFT wave slopes
			vec2 shallow_fft = vec2(0.0);
			int nc_u = min(s2b_fft_cascades, 2);
			for (int i = 0; i < nc_u; i++) {
				vec4 sc_u = s2b_fft_map_scales[i];
				shallow_fft += textureLod(s2b_fft_normals, vec3(p * sc_u.xy, float(i)), uw_mip * 0.65).xy * sc_u.w;
			}
			uw_fft = mix(shallow_fft * 0.95, uw_fft, smoothstep(0.25, 2.2, depth));
		}
		vec2 uw_slope = uw_fft + v_slope * 1.65 + (cap_a * 0.30 + cap_b * 0.20) * cap_fade;
		vec3 uw_n = normalize(vec3(-uw_slope.x, 1.0, -uw_slope.y));
		vec3 up_v = normalize(ray); // underwater camera -> water surface
		float cos_i = clamp(dot(up_v, uw_n), 0.0, 1.0);
		// Physical Snell critical angle (water n=1.333 -> air n=1.0: cos_c = 0.661)
		s2b_snell_cap = smoothstep(0.54, 0.73, cos_i);
		vec3 refr_air = refract(up_v, -uw_n, 1.333);
		vec3 inward = length(refr_air) > 0.01
			? normalize(vec3(refr_air.x, max(0.04, abs(refr_air.y)), refr_air.z))
			: normalize(vec3(up_v.x - uw_slope.x * 0.55, max(0.05, up_v.y * 0.72 + 0.18), up_v.z - uw_slope.y * 0.55));
		// Luminous refracted sky + clouds + dancing solar flare inside Snell's window
		vec3 sdir_u = normalize(sun_direction);
		float sun_refr = max(dot(inward, sdir_u), 0.0);
		vec3 sky_thru = eval_s2b_sky_reflection(inward, 0.08, t_opt) * mix(vec3(0.46, 0.88, 0.98), vec3(0.32, 0.52, 0.62), storm);
		sky_thru += sun_color * sunlight * (pow(sun_refr, 10.0) * 0.36 + pow(sun_refr, 64.0) * 1.15);
		// Moving wave-crest illumination & liquid-mercury Snell rim highlight
		float uw_facet = clamp(0.74 + dot(uw_slope, vec2(0.85, 0.52)) * 1.15 + (v_world.y - waterline_y) * 2.4, 0.42, 1.48);
		float snell_rim = smoothstep(0.46, 0.64, cos_i) * (1.0 - smoothstep(0.67, 0.84, cos_i));
		vec3 rim_glow = mix(vec3(0.18, 0.68, 0.76), vec3(0.06, 0.18, 0.24), storm) * snell_rim * (0.55 + 0.65 * uw_facet);
		// Dynamic Total Internal Reflection outside Snell's window (reflects underwater light off moving wave troughs)
		vec3 tir_dir = reflect(up_v, -uw_n);
		vec3 tir_base = eval_s2b_water_light(vec3(tir_dir.x, -abs(tir_dir.y) * 0.65, tir_dir.z), storm, sunlight);
		float tir_crest = smoothstep(-0.22, 0.32, dot(uw_slope, sdir_u.xz) + (v_world.y - waterline_y) * 2.2);
		vec3 s2b_tir = mix(tir_base * 0.52, mix(vec3(0.032, 0.26, 0.36), vec3(0.014, 0.068, 0.098), storm), tir_crest * 0.72) * uw_facet;
		vec3 s2b_trans = mix(eval_s2b_water_light(inward, storm, sunlight) * 1.15, sky_thru, 0.76) * mix(0.85, 1.15, clamp(uw_facet * 0.72, 0.0, 1.0));
		vec3 s2b_under = mix(s2b_tir, s2b_trans, s2b_snell_cap) + rim_glow;
		// Distance attenuation underwater so far surface blends softly into water column
		float uw_dist_fade = exp(-dist * 0.015);
		s2b_under = mix(eval_s2b_water_light(up_v, storm, sunlight), s2b_under, uw_dist_fade);
		under_color = mix(under_color, s2b_under, s2b_optics_weight);
	}
	color = mix(color, under_color * mix(0.85, 0.29, storm), below * step(5.0, cam_w.x));
	float shore_alpha = smoothstep(0.004, 0.14, depth);
	if (a01_day > 0.001) {
		// Crystal-clear shallow edge letting sunlit sand & tidal pebbles show clearly through ankle-to-waist water
		float clear_shallow = smoothstep(0.004, 0.07, depth) * mix(0.36, 0.96, smoothstep(0.06, 1.55, depth));
		shore_alpha = mix(shore_alpha, clear_shallow, a01_day);
	}
	float reef_transparency = mix(1.0, mix(0.77, 0.74, a01_day), smoothstep(reef_seam_x, reef_seam_x + 12.0, v_world.x));
	float base_alpha = clamp(max(shore_alpha * reef_transparency, foam * 0.90), 0.0, 0.97);
	if (s2b_optics_weight > 0.001 && s2b_used_refraction) {
		// Screen-refracted water already composites seabed optically -> feather only at extreme wet-sand shoreline
		float s2b_alpha = clamp(max(smoothstep(0.002, 0.055, s2b_edge_depth), foam * 0.92), 0.0, 0.995);
		base_alpha = mix(base_alpha, s2b_alpha, s2b_optics_weight);
	}
	// SEA-ART-A03 / S2-B: Physically accurate total internal reflection outside Snell's window when submerged
	float tir_alpha = mix(0.992, 0.84, s2b_snell_cap);
	ALPHA = mix(base_alpha, tir_alpha, below * max(a03_surf_weight, s2b_optics_weight) * step(5.0, cam_w.x));
	ALBEDO = color;
}
