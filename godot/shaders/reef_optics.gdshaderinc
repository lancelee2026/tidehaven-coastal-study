// Shared water-column lighting. The 8 x 6 atlas is the archived Reef Canyon
// periodic refraction bake. Guard bands keep adjacent frame tiles out of the sample.
uniform sampler2D focus_atlas : filter_linear, repeat_disable;
uniform float waterline = 0.034;
uniform float solar_weight = 1.0;
uniform vec3 sun_direction = vec3(0.49, 0.59, 0.63);
// SEA-ART-A01 opt-in shallow-reef optical depth & caustic richness (0.0 when OFF; deep 26m wreck preserved!)
uniform float a01_art_weight = 0.0;

float reef_focus_frame(vec2 footprint, float frame) {
	vec2 tile = vec2(mod(frame, 8.0), floor(frame / 8.0));
	return textureLod(focus_atlas, (tile * 128.0 + 3.0 + fract(footprint) * 122.0) / vec2(1024.0, 768.0), 0.0).r;
}

// Water bends the air-side sunlight towards the surface normal. Keep this
// downwelling path separate from the camera-to-surface fog in ReefWater.
vec3 reef_refracted_sun() {
	return -refract(-normalize(sun_direction), vec3(0.0, 1.0, 0.0), 1.0 / 1.333);
}

float reef_sunlight(vec3 point, vec3 normal) {
	if (point.y >= waterline || solar_weight < 0.005) {
		return 0.0;
	}
	float depth = waterline - point.y;
	vec3 sun = reef_refracted_sun();
	vec2 footprint = point.xz + sun.xz * depth / max(sun.y, 0.28);
	vec2 uv = mat2(vec2(0.91, 0.42), vec2(-0.42, 0.91)) * footprint * 0.104;
	uv += vec2(sin(footprint.y * 0.23 + footprint.x * 0.12), cos(footprint.x * 0.21 - footprint.y * 0.08)) * 0.073;
	float frame = mod(TIME * (48.0 / 7.1), 48.0);
	float a = floor(frame);
	float focus = mix(reef_focus_frame(uv, a), reef_focus_frame(uv, mod(a + 1.0, 48.0)), fract(frame));
	float footprint_width = max(length(dFdx(uv)), length(dFdy(uv)));
	float resolved = 1.0 - smoothstep(0.015, 0.068, footprint_width);
	float angular = 0.14 + 0.86 * max(dot(normal, sun), 0.0);
	// Defocus with depth; distant and steep surfaces receive the wider,
	// lower-contrast part of the footprint instead of a full-bright grid.
	float defocus = exp(-depth * 0.081);
	float base_caustic = smoothstep(0.34, 0.79, focus) * resolved * defocus * angular * solar_weight;
	if (a01_art_weight > 0.001) {
		// Richer dual-scale sunlit caustics in shallow water (0..10m), fading cleanly into 26m deep wreck darkness
		vec2 uv2 = mat2(vec2(0.74, -0.67), vec2(0.67, 0.74)) * footprint * 0.165;
		float frame2 = mod(TIME * (48.0 / 6.3) + 17.0, 48.0);
		float a2 = floor(frame2);
		float focus2 = mix(reef_focus_frame(uv2, a2), reef_focus_frame(uv2, mod(a2 + 1.0, 48.0)), fract(frame2));
		float combined = clamp(focus * 0.72 + focus2 * 0.46, 0.0, 1.0);
		float shallow_defocus = exp(-depth * 0.095);
		float rich_caustic = smoothstep(0.24, 0.72, combined) * resolved * shallow_defocus * angular * solar_weight;
		float shallow_band = 1.0 - smoothstep(10.0, 21.0, depth);
		return mix(base_caustic, max(base_caustic, rich_caustic * 1.65), a01_art_weight * shallow_band);
	}
	return base_caustic;
}

vec3 reef_water_transmission(vec3 point) {
	float depth = max(waterline - point.y, 0.0);
	float downwelling_path = depth / max(reef_refracted_sun().y, 0.75);
	vec3 daylight = exp(-downwelling_path * vec3(0.032, 0.017, 0.010));
	if (a01_art_weight > 0.001) {
		// Realistic shallow-water red attenuation so 2..9m sand & rocks sit naturally INSIDE aquamarine water
		// instead of looking like dry beach props, while converging smoothly by 22..26m deep wreck water!
		float shallow_band = 1.0 - smoothstep(11.0, 22.0, depth);
		vec3 a01_daylight = exp(-downwelling_path * vec3(0.185, 0.052, 0.025)) * vec3(0.78, 0.96, 1.04);
		daylight = mix(daylight, a01_daylight, a01_art_weight * shallow_band);
	}
	// The headlamp is already below the surface. Its direct light must
	// not be attenuated by the full depth of the target a second time.
	return mix(vec3(1.0), daylight, smoothstep(0.0, 0.25, solar_weight));
}

// S2-B B1: Wavelength-selective Beer-Lambert camera-to-surface attenuation (bluetime@72c124f engine.ts underwater())
// Eliminates dry "land-model feel" underwater while preserving 26m deep wreck & night flashlight contracts.
vec3 reef_s2b_view_attenuation(vec3 point, vec3 cam_pos) {
	if (a01_art_weight < 0.001 || cam_pos.y >= waterline - 0.04 || point.y >= waterline) {
		return vec3(1.0);
	}
	float depth = max(waterline - point.y, 0.0);
	float shallow_gate = (1.0 - smoothstep(12.0, 22.0, depth)) * smoothstep(0.0, 0.25, solar_weight);
	float view_d = length(point - cam_pos);
	vec3 tr = exp(-view_d * vec3(0.072, 0.024, 0.013));
	return mix(vec3(1.0), tr, a01_art_weight * shallow_gate);
}

vec3 reef_s2b_column_inscatter(vec3 point, vec3 cam_pos) {
	if (a01_art_weight < 0.001 || cam_pos.y >= waterline - 0.04 || point.y >= waterline) {
		return vec3(0.0);
	}
	float depth = max(waterline - point.y, 0.0);
	float shallow_gate = (1.0 - smoothstep(12.0, 22.0, depth)) * smoothstep(0.0, 0.25, solar_weight);
	vec3 ray = point - cam_pos;
	float view_d = length(ray);
	vec3 rdir = ray / max(view_d, 0.001);
	float up = clamp(rdir.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 wl = mix(vec3(0.006, 0.055, 0.092), vec3(0.045, 0.26, 0.34), pow(up, 1.65));
	float fade = 1.0 - exp(-view_d * 0.042);
	return wl * fade * 0.38 * a01_art_weight * shallow_gate;
}
