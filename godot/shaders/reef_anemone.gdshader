shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"

uniform float sim_time = 0.0;
uniform float organic_polish : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_point;
varying vec3 world_normal;
varying float crown_reach;
varying vec3 local_pos;

void vertex() {
	// Exact anemoneMotion from bluetime/apps/blue-hour/studies/reef-canyon/anemones.ts
	vec3 p = VERTEX;
	float reach = smoothstep(0.076, 0.232, p.y);
	crown_reach = reach;
	float site = MODEL_MATRIX[3].x * 0.13 + MODEL_MATRIX[3].z * 0.055;
	float lag = p.x * 7.0 + p.z * 5.0 + p.y * 10.0;
	float tide = sin(sim_time * 1.33 + site - lag * 0.18);
	p.x += reach * reach * (0.032 * tide + 0.008 * sin(sim_time * 2.3 + lag));
	p.z += reach * reach * (0.023 * cos(sim_time * 1.01 + site + lag * 0.32));
	p.y += reach * 0.010 * sin(sim_time * 1.76 + lag * 0.54 + site);
	VERTEX = p;
	local_pos = p;
	world_point = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	// Vertex colors authored in sRGB palette space; convert to linear for Godot Forward+
	vec3 col = pow(max(COLOR.rgb, vec3(0.001)), vec3(2.2));
	// Opt-in G26 organic tissue micro-mottle & matte depth (zero change when organic_polish == 0)
	if (organic_polish > 0.01) {
		float mottle = 0.86 + 0.24 * sin(local_pos.x * 58.0 + local_pos.z * 49.0) * cos(local_pos.y * 72.0);
		float depth_shade = mix(0.76, 1.02, crown_reach);
		col = mix(col, col * mottle * depth_shade, organic_polish);
	}
	float sub = smoothstep(waterline + 0.06, waterline - 0.06, world_point.y);
	vec3 trans = mix(vec3(1.0), reef_water_transmission(world_point), sub);
	float caustic = reef_sunlight(world_point, normalize(world_normal)) * sub;
	// Subtle fleshy subsurface glow on swollen bubble tips under sunlit water
	vec3 sun = reef_refracted_sun();
	float back_glow = pow(max(0.0, dot(normalize(world_normal), sun) * 0.5 + 0.5), 2.0) * crown_reach * mix(0.14, 0.09, organic_polish) * solar_weight;
	ALBEDO = col * trans * (1.0 + caustic * 0.42 + back_glow);
	ROUGHNESS = mix(mix(0.68, 0.46, crown_reach), mix(0.86, 0.64, crown_reach), organic_polish);
	SPECULAR = mix(0.30, 0.16, organic_polish);
}
