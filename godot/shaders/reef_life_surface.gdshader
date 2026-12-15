shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"

uniform sampler2D body_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 base_factor = vec3(1.0);
uniform float normal_strength = 0.0;
uniform float roughness_val = 0.78;
uniform float metallic_val = 0.0;
uniform float specular_val = 0.35;

varying vec3 world_point;
varying vec3 world_normal;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 body = texture(body_color, UV).rgb * base_factor;
	float submerged = 1.0 - smoothstep(waterline - 0.06, waterline + 0.06, world_point.y);
	vec3 daylight = mix(vec3(1.0), reef_water_transmission(world_point), submerged);
	float focus = submerged * reef_sunlight(world_point, normalize(world_normal));
	// ReefWater already owns the camera-to-object water fog. Sample only downwelling sunlight here.
	ALBEDO = body * daylight * (1.0 + focus * 0.44);
	if (normal_strength > 0.0) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	ROUGHNESS = roughness_val;
	METALLIC = metallic_val;
	SPECULAR = specular_val;
}
