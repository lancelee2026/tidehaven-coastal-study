shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"
uniform sampler2D substrate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 material_tint = vec3(1.0);
uniform bool stone = false;
uniform bool recovered_optics = true;
varying vec3 world_point;
varying vec3 world_normal;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 base = texture(substrate, UV).rgb;
	float focus = reef_sunlight(world_point, normalize(world_normal));
	float roughness = 0.82;
	if (recovered_optics) {
		// The archive packs linear height and roughness in R and G.
		vec2 physical = texture(relief, UV).rg;
		float height = (physical.r - 0.5) * (stone ? 0.089 : 0.031);
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 n = normalize(NORMAL);
		vec3 r1 = cross(dpdy, n);
		vec3 r2 = cross(n, dpdx);
		float determinant = dot(dpdx, r1);
		if (abs(determinant) > 1e-9) {
			vec3 gradient = sign(determinant) * (dFdx(height) * r1 + dFdy(height) * r2);
			NORMAL = normalize(abs(determinant) * n - gradient);
		}
		roughness = stone ? mix(0.54, 0.92, physical.g) : mix(0.71, 0.94, physical.g);
		base *= material_tint;
		// Keep sediment organic over a wider traverse without altering its relief or scale.
		float bank = 0.5 + 0.5 * sin(world_point.x * 0.53 + sin(world_point.z * 0.79) * 1.2);
		base *= mix(0.93, 1.07, bank);
	}
	// Native lights still supply the light energy and cast the rock shadows.
	float contrast = recovered_optics ? (stone ? 0.79 : 1.02) : 0.0;
	ALBEDO = base * reef_water_transmission(world_point) * (0.87 + focus * contrast);
	ROUGHNESS = roughness;
	SPECULAR = 0.24;
}
