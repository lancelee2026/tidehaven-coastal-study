// Shared water-column lighting. The 8 x 6 atlas is the archived Reef Canyon
// periodic refraction bake. Guard bands keep adjacent frame tiles out of the sample.
uniform sampler2D focus_atlas : filter_linear, repeat_disable;
uniform float waterline = 0.034;
uniform float solar_weight = 1.0;
uniform vec3 sun_direction = vec3(0.49, 0.59, 0.63);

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
	return smoothstep(0.34, 0.79, focus) * resolved * defocus * angular * solar_weight;
}

vec3 reef_water_transmission(vec3 point) {
	float downwelling_path = max(waterline - point.y, 0.0) / max(reef_refracted_sun().y, 0.75);
	vec3 daylight = exp(-downwelling_path * vec3(0.032, 0.017, 0.010));
	// The headlamp is already below the surface. Its direct light must
	// not be attenuated by the full depth of the target a second time.
	return mix(vec3(1.0), daylight, smoothstep(0.0, 0.25, solar_weight));
}
