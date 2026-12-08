shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint_color = vec3(1.0, 1.0, 1.0);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.84;
uniform float specular_val : hint_range(0.0, 1.0) = 0.16;
uniform bool flip_v = false;

varying vec3 world_point;
varying vec3 world_normal;
varying vec3 inst_tint;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// Per-instance subtle natural tinting via INSTANCE_CUSTOM (when > 0)
	inst_tint = (INSTANCE_CUSTOM.r > 0.01) ? INSTANCE_CUSTOM.rgb : vec3(1.0);
}

void fragment() {
	vec2 uv = flip_v ? vec2(UV.x, 1.0 - UV.y) : UV;
	vec3 tex = texture(albedo_tex, uv).rgb;
	vec3 base = tex * tint_color * inst_tint;
	float sub = smoothstep(waterline + 0.06, waterline - 0.06, world_point.y);
	vec3 trans = mix(vec3(1.0), reef_water_transmission(world_point), sub);
	vec3 n = normalize(world_normal);
	if (a01_art_weight > 0.001) {
		// Calcareous polyp micro-relief bump + organic world-space pigment modulation softening UV seams
		float luma = dot(tex, vec3(0.299, 0.587, 0.114));
		float ridge = sin(world_point.x * 34.0 + world_point.z * 26.0) * cos(world_point.y * 38.0 - world_point.x * 19.0);
		float h_cal = (luma * 0.036 + ridge * 0.007) * a01_art_weight;
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 nn = normalize(NORMAL);
		vec3 r1 = cross(dpdy, nn);
		vec3 r2 = cross(nn, dpdx);
		float det = dot(dpdx, r1);
		if (abs(det) > 1e-9) {
			vec3 grad = sign(det) * (dFdx(h_cal) * r1 + dFdy(h_cal) * r2);
			NORMAL = normalize(abs(det) * nn - grad);
		}
		// Subtle organic crevice darkening & warm sunlit polyp tips (removes washed-out plastic cutout feel)
		float organic = 0.5 + 0.5 * sin(world_point.x * 5.2 + world_point.z * 4.7) * cos(world_point.y * 6.4);
		float crevice = smoothstep(0.18, 0.72, luma);
		base *= mix(vec3(1.0), mix(vec3(0.68, 0.66, 0.64), vec3(1.08, 1.02, 0.94), crevice) * mix(0.88, 1.06, organic), a01_art_weight);
	}
	float caustic = reef_sunlight(world_point, n) * sub;
	// Subtle upward-facing warmth vs underside reef ambient depth
	float up_ao = mix(mix(0.74, 0.62, a01_art_weight), 1.06, clamp(n.y * 0.5 + 0.5, 0.0, 1.0));
	ALBEDO = base * up_ao * trans * (1.0 + caustic * mix(0.44, 0.64, a01_art_weight));
	ROUGHNESS = roughness_val;
	SPECULAR = specular_val;
}
