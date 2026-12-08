shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float sim_time = 0.0;
uniform float swim_amp = 0.20;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.38;
uniform float specular_val : hint_range(0.0, 1.0) = 0.46;

varying vec3 world_point;
varying vec3 world_normal;

void vertex() {
	// Exact reefFishStroke from bluetime/apps/blue-hour/studies/reef-canyon/sea-life.ts
	// Head faces +X, tail extends toward -X. INSTANCE_CUSTOM.x = phase, .y = freq
	float phase = INSTANCE_CUSTOM.x;
	float freq = INSTANCE_CUSTOM.y > 0.1 ? INSTANCE_CUSTOM.y : 10.0;
	vec3 p = VERTEX;
	float tail_w = pow(clamp(-p.x, 0.0, 1.0), 1.25);
	float wave = sin(sim_time * freq + phase + p.x * 9.0);
	p.z += wave * tail_w * swim_amp;
	// Slight pectoral/body roll with stroke
	p.y += cos(sim_time * freq + phase) * 0.014 * tail_w;
	VERTEX = p;
	world_point = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	if (tex.a < 0.45) {
		discard;
	}
	vec3 base = tex.rgb;
	float sub = smoothstep(waterline + 0.06, waterline - 0.06, world_point.y);
	vec3 trans = mix(vec3(1.0), reef_water_transmission(world_point), sub);
	vec3 n = normalize(world_normal);
	float caustic = reef_sunlight(world_point, n) * sub;
	ALBEDO = base * trans * (1.0 + caustic * 0.48);
	ROUGHNESS = roughness_val;
	SPECULAR = specular_val;
}
