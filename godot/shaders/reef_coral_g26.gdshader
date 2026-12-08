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
	float caustic = reef_sunlight(world_point, n) * sub;
	// Subtle upward-facing warmth vs underside reef ambient depth
	float up_ao = mix(0.74, 1.04, clamp(n.y * 0.5 + 0.5, 0.0, 1.0));
	ALBEDO = base * up_ao * trans * (1.0 + caustic * 0.44);
	ROUGHNESS = roughness_val;
	SPECULAR = specular_val;
}
