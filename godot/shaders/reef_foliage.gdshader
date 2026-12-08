shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"
uniform sampler2D tissue : source_color, filter_linear_mipmap, repeat_disable;
uniform bool broad_frond = false;
uniform float blade_height = 0.65;
varying vec3 world_point;
varying vec3 world_normal;
varying float growth;
varying float tuft;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float height = clamp(VERTEX.y / blade_height, 0.0, 1.0);
	tuft = fract(sin(dot(origin.xz, vec2(13.17, 37.31))) * 43758.54);
	float surge = sin(TIME * 0.76 + dot(origin.xz, vec2(0.16, 0.10)));
	float phase = TIME * 0.93 + tuft * 6.283;
	vec2 sway = vec2(sin(phase + height * 1.8), cos(phase * 0.86 + height * 2.4));
	float sway_scale = broad_frond ? 0.18 : mix(0.09, 0.14, a01_art_weight);
	VERTEX.xz += (vec2(surge, surge * 0.4) * 0.68 + sway * 0.32) * height * height * sway_scale;
	if (a01_art_weight > 0.001 && !broad_frond) {
		// Gentle traveling S-wave ripple along flexible seagrass blades
		float wave = sin(TIME * 1.45 + origin.x * 0.42 + origin.z * 0.31 - height * 3.1 + tuft * 6.283);
		VERTEX.xz += vec2(wave * 0.045, wave * 0.024) * height * a01_art_weight;
	}
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	growth = height;
}

void fragment() {
	float rib = pow(1.0 - abs(UV.x * 2.0 - 1.0), 5.0);
	float veins = pow(0.5 + 0.5 * sin(UV.x * 48.0 + UV.y * 9.0), 7.0);
	vec3 pigment = mix(vec3(0.027, 0.060, 0.015), vec3(0.091, 0.173, 0.044), growth);
	if (a01_art_weight > 0.001 && !broad_frond) {
		// Living coastal eelgrass/seagrass gradient: shaded olive-teal root -> luminous sunlit olive-emerald tip
		vec3 a01_pig = mix(vec3(0.042, 0.092, 0.048), vec3(0.165, 0.275, 0.092), pow(growth, 0.82));
		pigment = mix(pigment, a01_pig, a01_art_weight);
	}
	if (broad_frond) {
		vec3 leaf = texture(tissue, mix(vec2(0.024), vec2(0.963), UV)).rgb;
		pigment = mix(pigment * vec3(1.20, 0.93, 0.72), leaf * vec3(0.66, 0.83, 0.49), 0.49);
	}
	pigment *= mix(vec3(0.80, 0.91, 1.02), vec3(1.21, 1.08, 0.77), tuft);
	float root_ao = mix(1.0, mix(0.46, 1.06, smoothstep(0.0, 0.36, growth)), a01_art_weight);
	float caustic = reef_sunlight(world_point, normalize(world_normal));
	vec3 color = pigment * root_ao * reef_water_transmission(world_point)
		* (mix(0.59, 0.95, growth) + rib * 0.28 + veins * 0.08 + caustic * mix(0.43, 0.68, a01_art_weight));
	ALBEDO = color;
	BACKLIGHT = color * mix(mix(0.02, 0.24, growth), mix(0.08, 0.56, growth), a01_art_weight);
	ROUGHNESS = mix(0.84, mix(0.64, 0.52, a01_art_weight), growth);
	SPECULAR = mix(0.24, 0.34, a01_art_weight);
}
