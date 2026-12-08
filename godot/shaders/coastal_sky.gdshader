shader_type sky;

// TE-G06 Layered Coastal Sky Shader (blends physical EXR sky radiance with organic sunlit/overcast/night clouds
// and sea-sky horizon atmospheric cohesion, preserving calibrated SDFGI sky bounce!).

uniform sampler2D base_panorama : filter_linear, source_color, hint_default_black;
uniform vec3 sun_direction = vec3(0.49, 0.59, 0.63);
uniform float cloud_coverage = 0.42; // 0.38 day, 0.82 overcast, 0.68 night
uniform float cloud_density = 0.72;
uniform vec3 cloud_lit_color = vec3(1.05, 0.99, 0.92);
uniform vec3 cloud_shadow_color = vec3(0.56, 0.65, 0.76);
uniform vec3 horizon_haze_color = vec3(0.76, 0.83, 0.88);
uniform float horizon_haze_strength = 0.34;
uniform float sky_energy = 1.0;
// SEA-ART-A01 opt-in daytime coastal azure clarity (0.0 when OFF or overcast/night)
uniform float a01_art_weight = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += a * noise2(p);
		p = rot * p * 2.06 + vec2(13.4, -7.2);
		a *= 0.48;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 base_col = texture(base_panorama, SKY_COORDS).rgb;

	// Soft horizon atmospheric mist for sea-sky cohesion
	float up = clamp(dir.y, 0.0, 1.0);
	float horiz = pow(1.0 - up, 5.0);
	if (a01_art_weight > 0.001) {
		// Lift muted steel-grey daytime EXR toward crisp sunlit Pacific/Mediterranean coastal azure
		vec3 sdir_a = normalize(sun_direction);
		float sun_dot = max(dot(dir, sdir_a), 0.0);
		vec3 azure_zenith = vec3(0.038, 0.24, 0.68);
		vec3 azure_mid = vec3(0.14, 0.48, 0.86);
		vec3 azure_horiz = vec3(0.56, 0.82, 0.94);
		vec3 ideal_sky = mix(azure_mid, azure_zenith, smoothstep(0.06, 0.58, up));
		ideal_sky = mix(ideal_sky, azure_horiz, pow(1.0 - up, 3.6));
		// Warm sunlit atmospheric Mie glow around sun azimuth
		ideal_sky += vec3(1.0, 0.93, 0.78) * pow(sun_dot, 8.0) * 0.26;
		ideal_sky += vec3(1.0, 0.97, 0.88) * pow(sun_dot, 64.0) * 0.52;
		float lum = max(dot(base_col, vec3(0.299, 0.587, 0.114)), 0.12);
		vec3 lifted = mix(base_col, ideal_sky * clamp(lum * 1.42, 0.78, 1.38), 0.88 * a01_art_weight);
		base_col = mix(base_col, lifted, smoothstep(-0.04, 0.05, dir.y));
	}
	vec3 col = mix(base_col, horizon_haze_color, horiz * horizon_haze_strength);

	// Layered drifting coastal clouds above horizon
	if (dir.y > 0.015 && cloud_coverage > 0.01) {
		vec2 dome_uv = dir.xz / (dir.y + 0.21);
		vec2 drift = vec2(TIME * 0.006, TIME * 0.0028);
		vec2 bank_uv = dome_uv * vec2(0.68, 0.96) + drift + vec2(3.1, 7.6);
		float n_main = fbm(bank_uv);
		float n_detail = fbm(dome_uv * 1.72 - drift * 0.45 + vec2(6.3, 1.4));
		float shape = mix(n_main, n_detail, 0.27);

		float thresh = mix(0.62, 0.29, clamp(cloud_coverage, 0.0, 1.0));
		float cloud_mask = smoothstep(thresh, thresh + 0.16, shape);
		// Fade gracefully near horizon to avoid hard cutoff band
		float horizon_fade = smoothstep(0.008, 0.085, dir.y);
		cloud_mask *= horizon_fade * cloud_density;

		// Soft directional silver-lining & cloud-base shading toward sun
		vec3 sdir = normalize(sun_direction);
		float sun_align = clamp(dot(dir, sdir) * 0.5 + 0.5, 0.0, 1.0);
		float lit_sample = fbm(bank_uv + sdir.xz * 0.19);
		float self_shade = clamp((n_main - lit_sample) * 3.0 + 0.49, 0.0, 1.0);
		vec3 c_col = mix(cloud_shadow_color, cloud_lit_color, clamp(self_shade * 0.72 + pow(sun_align, 3.0) * 0.45, 0.0, 1.0));
		// Blend distant clouds slightly into horizon haze
		c_col = mix(c_col, horizon_haze_color, horiz * 0.45);
		col = mix(col, c_col, clamp(cloud_mask, 0.0, 0.92));
	}

	COLOR = col * sky_energy;
}
