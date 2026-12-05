shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"

uniform sampler2D scan_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_relief : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world_point;
varying vec3 world_normal;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	// Keep the scan's paint distribution and reproduce the old metre-scale
	// timber grain in Reef Canyon coordinates (Godot X/Z are rotated).
	vec3 p = vec3(world_point.z, world_point.y, -world_point.x);
	vec3 n_world = normalize(world_normal);
	vec3 weight = pow(abs(vec3(n_world.z, n_world.y, -n_world.x)), vec3(5.0));
	weight /= max(dot(weight, vec3(1.0)), 0.001);
	vec2 side_uv = vec2(p.y * 0.61 + p.x * 0.07, p.z * 0.48 + 0.27);
	vec2 deck_uv = vec2(p.x * 0.66 + 0.26, p.z * 0.48 + 0.84);
	vec2 end_uv = vec2(p.y * 0.61 + 0.11, p.x * 0.48 + 0.48);
	vec3 wood = texture(detail_color, side_uv).rgb * weight.x
		+ texture(detail_color, deck_uv).rgb * weight.y
		+ texture(detail_color, end_uv).rgb * weight.z;
	vec2 relief = texture(detail_relief, side_uv).rg * weight.x
		+ texture(detail_relief, deck_uv).rg * weight.y
		+ texture(detail_relief, end_uv).rg * weight.z;
	vec3 paint = texture(scan_color, UV).rgb;
	float finish = dot(paint, vec3(0.211, 0.715, 0.074));
	float height = (relief.r - 0.5) * 0.024;
	vec3 n = normalize(NORMAL);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float determinant = dot(dx, r1);
	if (abs(determinant) > 1e-9) {
		NORMAL = normalize(abs(determinant) * n - sign(determinant) * (dFdx(height) * r1 + dFdy(height) * r2));
	}
	vec3 base = wood * vec3(1.13, 1.02, 0.92) * (0.80 + 0.60 * sqrt(finish))
		+ 0.14 * paint + vec3(0.035, 0.033, 0.024);
	ALBEDO = base * reef_water_transmission(world_point) * (0.96 + 0.73 * reef_sunlight(world_point, n_world));
	ROUGHNESS = mix(0.48, 0.94, relief.g);
	SPECULAR = 0.24;
}
