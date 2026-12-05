shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.61;
uniform float specular_val : hint_range(0.0, 1.0) = 0.28;

varying vec3 world_point;
varying vec3 world_normal;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb * COLOR.rgb;
	float sub = smoothstep(waterline + 0.06, waterline - 0.06, world_point.y);
	vec3 trans = mix(vec3(1.0), reef_water_transmission(world_point), sub);
	float caustic = reef_sunlight(world_point, normalize(world_normal)) * sub;
	ALBEDO = base * trans * (1.0 + caustic * 0.42);
	ROUGHNESS = roughness_val;
	SPECULAR = specular_val;
}
