shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"
uniform sampler2D tissue : source_color, filter_linear_mipmap, repeat_disable;
uniform bool broad_frond = false;
uniform float blade_height = 0.65;
varying vec3 world_point;
varying vec3 world_normal;
varying float growth;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float height = clamp(VERTEX.y / blade_height, 0.0, 1.0);
	float phase = TIME * 0.87 + dot(origin.xz, vec2(0.22, 0.29));
	vec2 sway = vec2(sin(phase + height * 1.8), cos(phase * 0.86 + height * 2.4));
	VERTEX.xz += sway * height * height * (broad_frond ? 0.16 : 0.064);
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	growth = height;
}

void fragment() {
	float rib = pow(1.0 - abs(UV.x * 2.0 - 1.0), 5.0);
	float veins = pow(0.5 + 0.5 * sin(UV.x * 48.0 + UV.y * 9.0), 7.0);
	vec3 pigment = mix(vec3(0.027, 0.060, 0.015), vec3(0.091, 0.173, 0.044), growth);
	if (broad_frond) {
		vec3 leaf = texture(tissue, mix(vec2(0.024), vec2(0.963), UV)).rgb;
		pigment = mix(pigment * vec3(1.20, 0.93, 0.72), leaf * vec3(0.66, 0.83, 0.49), 0.49);
	}
	vec3 color = pigment * reef_water_transmission(world_point)
		* (0.70 + rib * 0.28 + veins * 0.08 + reef_sunlight(world_point, normalize(world_normal)) * 0.43);
	ALBEDO = color;
	BACKLIGHT = color * mix(0.02, 0.24, growth);
	ROUGHNESS = mix(0.84, 0.64, growth);
	SPECULAR = 0.24;
}
