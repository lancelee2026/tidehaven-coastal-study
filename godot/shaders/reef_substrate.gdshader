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
		// Use the same historical texture in a second, rotated world-space
		// projection on the bed. Break up stripes following the mesh UVs.
		vec2 sediment_uv = vec2(dot(world_point.xz, vec2(0.42, 0.21)),
			dot(world_point.xz, vec2(-0.21, 0.42)));
		float sediment = stone ? physical.r : texture(relief, sediment_uv).r;
		float height = (mix(physical.r, sediment, 0.27) - 0.5) * (stone ? 0.115 : 0.048);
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
		float sorting = sin(world_point.x * 0.48 + world_point.z * 0.29)
			* cos(world_point.z * 0.63 - world_point.x * 0.11);
		base *= mix(vec3(0.78, 0.81, 0.80), vec3(1.08, 1.05, 1.00),
			smoothstep(-0.70, 0.75, sorting + (sediment - 0.5) * 0.7));
	}
	// Dry dunes grade from tidal sand to the HS meadow above the splash zone.
	if (!stone && world_point.y > waterline) {
		float cover = smoothstep(0.45, 2.25, world_point.y - waterline
			+ 0.24 * sin(world_point.z * 0.83 + world_point.x * 0.36));
		base = mix(base, vec3(0.250, 0.305, 0.112) * (0.78 + base.g), cover);
	}
	// Native lights still supply the light energy and cast the rock shadows.
	float contrast = recovered_optics ? (stone ? 0.73 : 0.86) : 0.0;
	ALBEDO = base * reef_water_transmission(world_point) * (0.96 + focus * contrast);
	ROUGHNESS = roughness;
	SPECULAR = 0.24;
}
