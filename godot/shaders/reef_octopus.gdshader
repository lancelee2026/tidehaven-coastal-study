shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"

uniform float sim_time = 0.0;
uniform float breath = 0.0;
uniform float compress = 0.0;
uniform float glide = 0.0;
uniform float jet = 0.0;
uniform float turn_flex = 0.0;
uniform float flow_phase = 0.0;
uniform float camouflage = 0.25;
uniform bool is_features = false;

varying vec3 skin_point;
varying vec3 world_point;
varying vec3 world_normal;

float skin_hash(vec2 p) {
	vec3 q = fract(vec3(p.x, p.y, p.x) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float pigment_field(vec2 p) {
	vec2 a = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(skin_hash(a), skin_hash(a + vec2(1.0, 0.0)), f.x),
		mix(skin_hash(a + vec2(0.0, 1.0)), skin_hash(a + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	skin_point = VERTEX;

	if (!is_features) {
		float arm_weight = COLOR.a;
		if (arm_weight > 0.002) {
			float arm_idx = floor(UV.x * 8.0 + 0.5);
			float u = clamp(UV.y, 0.0, 1.0);
			vec2 out_dir = UV2;
			vec2 perp_dir = vec2(-out_dir.y, out_dir.x);

			// Crawling / exploratory arm reach when resting or returning
			float cycle = sim_time * (0.24 + 0.028 * arm_idx) + arm_idx * 0.618;
			float sand = (1.0 - glide) * (1.0 - 0.65 * compress);
			float lift = pow(max(0.0, sin(3.14159 * fract(cycle - 0.23 * u))), 2.0);
			float stroke = sin(6.28318 * fract(cycle - 0.18 * u));

			// Retreating jet-propulsion wake stream (arms trail behind +Z while mantle leads -Z)
			float wake_phase = flow_phase * 0.72 + arm_idx * 0.81 - u * (4.7 + 0.71 * sin(arm_idx));
			float wake_pulse = sin(wake_phase);

			vec3 delta = vec3(0.0);
			// Natural organic curl along distal arms + crawling reach & side sway
			float curl_side = mod(arm_idx, 2.0) < 0.5 ? 1.0 : -1.0;
			float rest_curl = curl_side * (0.11 * u * u + 0.045 * sin(u * 5.0 + arm_idx * 1.7) * u);
			delta.xz += out_dir * (0.055 * sand * lift * u - (0.14 + 0.12 * compress) * u * u);
			delta.xz += perp_dir * (rest_curl * (1.0 - glide) + 0.052 * sand * stroke * u * u);
			delta.y += sand * (lift * 0.052 * sin(3.14159 * u) + 0.016 * u * sin(arm_idx + cycle * 6.28));

			// Retreating streamlined wake trailing backward (+Z)
			vec3 wake_target = vec3(
				p.x * (0.38 + 0.25 * (1.0 - u)) + (0.075 * u * wake_pulse - 0.08 * turn_flex * u),
				p.y * 0.72 + 0.055 * u + 0.042 * sin(wake_phase - 0.8) * sin(3.14159 * u),
				max(p.z, 0.04) + 0.26 * u + 0.05 * u * jet
			);
			vec3 sand_pos = p + delta;
			vec3 posed = mix(sand_pos, wake_target, smoothstep(0.08, 0.88, glide));
			// Prevent arms dipping below local seabed floor
			posed.y = max(posed.y, 0.008);
			p = mix(p, posed, arm_weight);
		}
	}

	// Exact mantle ventilation & jet compression from bluetime octopus.ts bendBody()
	float mantle = smoothstep(0.012, 0.24, -p.z) * smoothstep(0.037, 0.160, p.y);
	float neck = smoothstep(0.040, 0.37, -p.z) * smoothstep(0.046, 0.16, p.y);
	float width = 1.0 + mantle * (0.10 + 0.073 * breath + compress * 0.075 - glide * (0.03 + 0.20 * jet));
	float height = 1.0 + mantle * (0.097 * breath - compress * 0.17 + glide * (0.16 - 0.29 * jet));
	float bend = turn_flex * neck;

	p.x = p.x * width - 0.095 * bend;
	p.y = p.y * height + mantle * (-0.062 + glide * 0.056) + p.x * bend * 0.105;
	p.z -= mantle * (0.041 + glide * (0.027 + 0.087 * jet));
	n = normalize(vec3(n.x / width, n.y / height, n.z - 0.25 * bend * n.x));

	VERTEX = p;
	NORMAL = n;
	world_point = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * n);
}

void fragment() {
	vec3 col = COLOR.rgb;
	float rough = is_features ? 0.45 : 0.78;

	if (!is_features) {
		// Exact chromatophores() dermal pattern from bluetime octopus.ts
		vec2 skin_uv = vec2(skin_point.x + skin_point.y * 0.61, skin_point.z - skin_point.y * 0.44);
		float cloud = pigment_field(skin_uv * 6.0);
		float cells = pigment_field(skin_uv * 26.0 + vec2(cloud * 2.4, 0.76));
		float grain = pigment_field(skin_uv * 64.0 + vec2(0.31, 0.57));
		float freckles = smoothstep(0.52, 0.86, cells);
		float light_flesh = smoothstep(0.18, 0.79, cloud + 0.35 * (cells - 0.5));
		float base_pigment = dot(col, vec3(0.30, 0.57, 0.13));
		col = mix(vec3(base_pigment * 1.13, base_pigment * 1.07, base_pigment * 0.93), col, 0.60);
		float amber = pigment_field(skin_uv * 52.0 + cells * 1.6);
		float islands = smoothstep(0.45, 0.65, cloud + 0.64 * (cells - 0.5) + 0.23 * (amber - 0.5));
		float stipple = pigment_field(skin_uv * 79.0 + cloud);
		vec3 flesh = mix(vec3(0.47, 0.40, 0.37), vec3(1.85, 1.78, 1.48), islands);
		flesh *= mix(0.75, 1.18, smoothstep(0.32, 0.68, stipple));
		flesh += vec3(0.72, 0.70, 0.60) * smoothstep(0.64, 0.82, amber) * smoothstep(0.37, 0.66, cells);
		flesh *= mix(1.0, 0.71, freckles) * (0.94 + 0.13 * grain);
		vec3 sand = mix(vec3(0.72, 0.84, 0.69), vec3(1.25, 1.31, 1.02), light_flesh);
		col *= mix(flesh, sand, camouflage * 0.55);
		rough = clamp(0.79 + 0.10 * freckles - 0.054 * light_flesh, 0.67, 0.95);
	}

	float sub = smoothstep(waterline + 0.06, waterline - 0.06, world_point.y);
	vec3 trans = mix(vec3(1.0), reef_water_transmission(world_point), sub);
	float caustic = reef_sunlight(world_point, normalize(world_normal)) * sub;
	ALBEDO = col * trans * (1.0 + caustic * 0.42);
	ROUGHNESS = rough;
	SPECULAR = is_features ? 0.55 : 0.24;
}
