shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// SEA-ART-A03 (G28-WRECK-INTERIOR-AV): True 26 m deep-water optics shader for wreck barnacles,
// silt mounds & nautical interior props (chest hardware, rope, crate, lantern, jars).
// Eliminates glowing chalk-white StandardMaterial3D barnacles & matte-gray props by routing
// everything through shared reef_optics.gdshaderinc Beer-Lambert attenuation + subtle caustics.

#include "res://shaders/reef_optics.gdshaderinc"

uniform vec3 base_albedo : source_color = vec3(0.45, 0.43, 0.38);
uniform float use_vertex_color : hint_range(0.0, 1.0) = 0.0;
uniform float roughness_val : hint_range(0.05, 1.0) = 0.86;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform float floor_y = -27.28;
uniform float silt_amount : hint_range(0.0, 1.0) = 0.35;

varying vec3 world_point;
varying vec3 world_normal;
varying vec4 v_col;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_col = COLOR;
}

void fragment() {
	vec3 n_w = normalize(world_normal);
	vec3 albedo = mix(base_albedo, v_col.rgb * base_albedo, use_vertex_color);

	// Organic seabed silt dusting on upward-facing surfaces + olive bio-patina near seabed
	float h_floor = clamp((world_point.y - floor_y) / 1.5, 0.0, 1.0);
	float up_face = clamp(n_w.y * 0.65 + 0.35, 0.0, 1.0);
	float silt_mask = (1.0 - smoothstep(0.0, 0.65, h_floor)) * up_face * silt_amount;
	float micro_grain = 0.90 + 0.10 * sin(world_point.x * 19.0 + world_point.z * 17.0) * cos(world_point.y * 23.0);
	albedo *= micro_grain;
	albedo = mix(albedo, vec3(0.32, 0.33, 0.28), silt_mask);
	albedo = mix(albedo, vec3(0.14, 0.20, 0.16), up_face * 0.14);

	ALBEDO = albedo * reef_water_transmission(world_point) * (0.90 + 0.72 * reef_sunlight(world_point, n_w));
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;
	SPECULAR = 0.18;
}
