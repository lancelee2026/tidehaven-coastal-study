shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float sim_time = 0.0;

varying vec3 world_point;
varying vec3 world_normal;
varying float bed_clip_y;

void vertex() {
	// Exact eelMotion from bluetime/apps/blue-hour/studies/reef-canyon/reef-discoveries.ts
	vec3 p = VERTEX;
	float height = clamp(p.y / 0.58, 0.0, 1.0);
	vec3 root = MODEL_MATRIX[3].xyz;
	float phase = root.x * 0.29 + root.z * 0.19;
	p.x += sin(sim_time * 1.78 + phase - height * 1.8) * height * height * 0.092;
	p.z += cos(sim_time * 1.22 + phase - height) * height * height * 0.035;
	VERTEX = p;
	world_point = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// INSTANCE_CUSTOM.x carries exact local seabed Y so retracting eels vanish cleanly below sand
	bed_clip_y = INSTANCE_CUSTOM.x;
}

void fragment() {
	if (bed_clip_y < 100.0 && world_point.y < bed_clip_y - 0.015) {
		discard;
	}
	vec3 base = texture(albedo_tex, UV).rgb * COLOR.rgb;
	float sub = smoothstep(waterline + 0.06, waterline - 0.06, world_point.y);
	vec3 trans = mix(vec3(1.0), reef_water_transmission(world_point), sub);
	float caustic = reef_sunlight(world_point, normalize(world_normal)) * sub;
	ALBEDO = base * trans * (1.0 + caustic * 0.42);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 0.35;
	ROUGHNESS = 0.44;
	SPECULAR = 0.30;
}
