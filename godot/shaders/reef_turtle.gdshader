shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float swim_cycle = 0.0;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.52;
uniform float specular_val : hint_range(0.0, 1.0) = 0.32;

varying vec3 world_point;
varying vec3 world_normal;

vec3 rotate_x(vec3 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(v.x, c * v.y - s * v.z, s * v.y + c * v.z);
}

vec3 rotate_y(vec3 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(c * v.x + s * v.z, v.y, -s * v.x + c * v.z);
}

void vertex() {
	// COLOR encodes baked flipper weights from bluetime turtle-swim.ts:
	//   r = frontWeight, g = rearWeight, b = (side > 0 ? 1.0 : 0.0), a = flex
	float fw = COLOR.r;
	float rw = COLOR.g;
	float side = COLOR.b > 0.5 ? 1.0 : -1.0;
	float flex = COLOR.a;

	vec3 p = VERTEX;
	vec3 n = NORMAL;

	if (fw > 0.002) {
		vec3 pivot = vec3(0.49, -0.04, side * 0.49);
		float phase = fract(swim_cycle + (side < 0.0 ? 0.055 : 0.0));
		float power = smoothstep(0.09, 0.54, phase) - smoothstep(0.61, 1.0, phase);
		float lift = (-0.24 + 0.86 * power) * fw;
		float rake = (0.16 - 0.48 * power) * fw;
		float curl = (0.006 - 0.045 * power);

		p.y += curl * flex * flex;
		vec3 rel = p - pivot;
		rel = rotate_x(rel, side * lift);
		rel = rotate_y(rel, side * rake);
		p = rel + pivot;

		n.z -= side * n.y * curl * flex * 2.0 / 0.70;
		n = rotate_x(n, side * lift);
		n = rotate_y(n, side * rake);
		n = normalize(n);
	} else if (rw > 0.002) {
		vec3 pivot = vec3(-1.02, 0.24, side * 0.30);
		float phase = fract(swim_cycle + 0.26 + side * 0.08);
		float power = smoothstep(0.09, 0.54, phase) - smoothstep(0.61, 1.0, phase);
		float lift = (-0.13 + 0.28 * power) * rw;
		float rake = (0.06 - 0.23 * power) * rw;

		vec3 rel = p - pivot;
		rel = rotate_x(rel, side * lift);
		rel = rotate_y(rel, side * rake);
		p = rel + pivot;

		n = rotate_x(n, side * lift);
		n = rotate_y(n, side * rake);
		n = normalize(n);
	}

	VERTEX = p;
	NORMAL = n;
	world_point = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * n);
}

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	float sub = smoothstep(waterline + 0.06, waterline - 0.06, world_point.y);
	vec3 trans = mix(vec3(1.0), reef_water_transmission(world_point), sub);
	vec3 n = normalize(world_normal);
	float caustic = reef_sunlight(world_point, n) * sub;
	if (a01_art_weight > 0.001) {
		// Ground pale turtle belly with natural marine ambient tint & wet carapace depth
		float up_ao = mix(0.46, 1.04, clamp(n.y * 0.5 + 0.5, 0.0, 1.0));
		vec3 belly_tint = mix(vec3(0.62, 0.84, 0.90), vec3(1.0), smoothstep(-0.35, 0.25, n.y));
		base *= mix(vec3(1.0), belly_tint * up_ao, a01_art_weight);
	}
	ALBEDO = base * trans * (1.0 + caustic * mix(0.46, 0.62, a01_art_weight));
	ROUGHNESS = mix(roughness_val, 0.42, a01_art_weight);
	SPECULAR = mix(specular_val, 0.44, a01_art_weight);
}
