shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"

uniform bool plate_mode = false;
uniform float la03_coral_mode = 0.0;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.84;
uniform float specular_val : hint_range(0.0, 1.0) = 0.16;

varying vec3 world_point;
varying vec3 world_normal;
varying vec3 local_point;
varying vec3 inst_tint;
varying vec3 colony_seed;

// Smooth 3D value noise for seamless domain-warped brain coral meanders (ZERO UV seams!)
float hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash3(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash3(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash3(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash3(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash3(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash3(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash3(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash3(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

void vertex() {
	local_point = VERTEX;
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	inst_tint = (INSTANCE_CUSTOM.r > 0.01) ? INSTANCE_CUSTOM.rgb : vec3(1.0);
	// Per-colony stable seed from instance origin (eliminates floor(world_point*0.5) mid-coral grid seams!)
	vec3 orig = MODEL_MATRIX[3].xyz;
	colony_seed = vec3(
		fract(sin(dot(orig, vec3(12.9898, 78.233, 37.719))) * 43758.5453) * 19.3,
		fract(sin(dot(orig, vec3(39.346, 11.135, 83.155))) * 24634.6345) * 17.7,
		fract(sin(dot(orig, vec3(73.156, 52.235, 9.151))) * 15973.5177) * 21.1
	);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 p = local_point;
	vec3 base;
	float h_relief = 0.0;
	float out_rough = roughness_val;
	float out_spec = specular_val;

	if (la03_coral_mode > 0.001) {
		if (!plate_mode) {
			// LIFE-ART-03: Dense, plush biological Diploria / Platygyra brain coral convolutions (zero grid seams, zero dark ink outlines!)
			vec3 s_off = colony_seed;
			vec3 w1 = vec3(
				noise3(p * 5.2 + s_off),
				noise3(p * 5.2 + s_off + vec3(7.1, 2.3, 4.7)),
				noise3(p * 5.2 + s_off + vec3(2.9, 8.4, 1.5))
			) - 0.5;
			vec3 w2 = vec3(
				noise3(p * 11.4 + w1 * 1.8 + s_off),
				noise3(p * 11.4 + w1 * 1.8 + s_off + vec3(4.3, 1.9, 6.2)),
				noise3(p * 11.4 + w1 * 1.8 + s_off + vec3(6.8, 5.1, 3.3))
			) - 0.5;
			vec3 q = p * 46.0 + w1 * 4.2 + w2 * 1.55 + s_off * 0.5;
			// True 50/50 rounded ridge & sulcus profile (no thin black-line cartoon contours!)
			float gyr = dot(sin(q), cos(q.yzx));
			float sulcus = abs(gyr);
			float ridge = smoothstep(0.14, 0.86, sulcus);
			float groove_ao = smoothstep(0.0, 0.58, sulcus);
			// Fine corallite septa striations running across ridge walls & crests
			float septa_wave = sin(dot(q, vec3(3.8, -3.4, 4.1)) + noise3(p * 42.0 + s_off) * 3.0);
			float septa = 0.5 + 0.5 * septa_wave;
			float aragonite = noise3(p * 64.0 + s_off * 1.3);
			float pore = noise3(p * 26.0 + s_off * 0.7);
			// Living stony coral pigmentation: warm mossy-olive/mustard-ochre/dusty-terracotta colonies (varied per instance!)
			float hue_var = fract(colony_seed.x * 0.37);
			float warm_var = fract(colony_seed.y * 0.53);
			vec3 valley_col = mix(vec3(0.088, 0.080, 0.042), vec3(0.118, 0.072, 0.048), hue_var);
			vec3 wall_col   = mix(vec3(0.225, 0.195, 0.095), vec3(0.285, 0.185, 0.115), hue_var);
			vec3 crown_col  = mix(vec3(0.325, 0.285, 0.155), vec3(0.395, 0.265, 0.165), hue_var);
			crown_col = mix(crown_col, vec3(0.275, 0.305, 0.155), warm_var * 0.45);
			base = mix(valley_col, wall_col, smoothstep(0.05, 0.55, ridge));
			base = mix(base, crown_col, smoothstep(0.45, 0.96, ridge) * (0.72 + 0.28 * septa));
			base *= mix(0.66, 1.04, groove_ao);
			float mottle = noise3(p * 4.0 + s_off * 0.6);
			base *= mix(vec3(0.86, 0.92, 0.82), vec3(1.12, 0.96, 0.82), mottle);
			base *= (0.86 + 0.18 * aragonite + 0.10 * pore);
			h_relief = ridge * 0.036 + septa * 0.014 * (0.25 + 0.75 * ridge) + aragonite * 0.005;
			out_rough = mix(0.95, 0.85, ridge);
			out_spec = 0.10;
		} else {
			// LIFE-ART-03: Tiered Montipora/Turbinaria plate coral using per-tier UV.x growth fraction (rich terracotta-ochre, no chalk-white!)
			float tier_r = clamp(UV.x, 0.0, 1.0);
			float flow_n = noise3(p * 11.5 + colony_seed);
			float rings = 0.5 + 0.5 * sin(tier_r * 34.0 + flow_n * 3.8);
			float verrucae = noise3(p * 42.0 + colony_seed * 1.1);
			float micro_p = noise3(p * 74.0 + colony_seed * 0.7);
			float rim = smoothstep(0.82, 0.99, tier_r);
			float hue_var = fract(colony_seed.y * 0.41);
			vec3 inner_col = mix(vec3(0.165, 0.095, 0.068), vec3(0.155, 0.125, 0.068), hue_var);
			vec3 mid_col   = mix(vec3(0.285, 0.165, 0.102), vec3(0.275, 0.205, 0.108), hue_var);
			vec3 rim_col   = mix(vec3(0.445, 0.325, 0.205), vec3(0.425, 0.355, 0.215), hue_var);
			base = mix(inner_col, mid_col, 0.28 + 0.72 * rings);
			base = mix(base, rim_col, rim * 0.75);
			base *= (0.82 + 0.24 * verrucae + 0.10 * micro_p);
			h_relief = rings * 0.020 + verrucae * 0.016 + micro_p * 0.004;
			out_rough = mix(0.90, 0.80, rim);
			out_spec = 0.12;
		}
	} else if (!plate_mode) {
		// 3D seamless domain-warped labyrinthine Diploria / Goniastrea brain coral grooves
		vec3 seed_off = floor(world_point * 0.5) * 1.37;
		vec3 w1 = vec3(
			noise3(p * 3.8 + seed_off),
			noise3(p * 3.8 + seed_off + vec3(7.1, 2.3, 4.7)),
			noise3(p * 3.8 + seed_off + vec3(2.9, 8.4, 1.5))
		) - 0.5;
		vec3 w2 = vec3(
			noise3(p * 8.2 + w1 * 2.0 + seed_off),
			noise3(p * 8.2 + w1 * 2.0 + seed_off + vec3(4.3, 1.9, 6.2)),
			noise3(p * 8.2 + w1 * 2.0 + seed_off + vec3(6.8, 5.1, 3.3))
		) - 0.5;
		vec3 q = p * 17.5 + w1 * 5.2 + w2 * 2.1;
		// Smooth sinuous ridge/valley network (meandering brain coral sulci)
		float wave_a = sin(q.x + cos(q.y * 1.15) * 1.35 + sin(q.z * 0.92) * 1.1);
		float wave_b = sin(q.z * 0.85 - sin(q.x * 1.08) * 1.2 + cos(q.y * 0.95));
		float labyrinth = abs(mix(wave_a, wave_b, 0.42));
		// Narrow crisp valleys (0) vs broad rounded corallite ridges (1)
		float ridge = smoothstep(0.14, 0.72, labyrinth);
		// Fine radial corallite septa striations running across ridge walls
		float septa = 0.5 + 0.5 * sin(dot(q, vec3(3.4, -2.9, 3.1)) + noise3(p * 26.0) * 3.0);
		float pore = noise3(p * 36.0 + seed_off);

		// Authentic shallow-reef calcareous pigmentation (rich warm ochre/olive-amber ridges, mossy-brown grooves)
		vec3 valley_col = vec3(0.11, 0.095, 0.055);
		vec3 wall_col   = vec3(0.36, 0.29, 0.14);
		vec3 crown_col  = vec3(0.56, 0.44, 0.22);
		base = mix(valley_col, wall_col, smoothstep(0.05, 0.55, ridge));
		base = mix(base, crown_col, smoothstep(0.48, 0.95, ridge) * (0.72 + 0.28 * septa));
		// Subtle warm ochre / rosy-tan organic colony mottling
		float blotch = noise3(p * 2.6 + seed_off * 0.5);
		base *= mix(vec3(0.86, 0.92, 0.82), vec3(1.12, 0.96, 0.80), blotch);
		base *= (0.86 + 0.22 * pore);
		h_relief = ridge * 0.055 + septa * 0.012 + pore * 0.006;
	} else {
		// Tiered calcareous Montipora / Turbinaria plate coral: concentric growth rings + warm cream growing rim
		float rad = length(p.xz);
		float rings = 0.5 + 0.5 * sin(rad * 42.0 + noise3(p * 9.0) * 3.2);
		float bumps = noise3(p * 32.0);
		float rim = smoothstep(0.30, 0.56, rad);
		vec3 inner_col = vec3(0.28, 0.16, 0.11);
		vec3 mid_col   = vec3(0.44, 0.25, 0.16);
		vec3 rim_col   = vec3(0.64, 0.50, 0.34);
		base = mix(inner_col, mid_col, 0.35 + 0.65 * rings);
		base = mix(base, rim_col, rim * 0.65);
		base *= (0.86 + 0.22 * bumps);
		h_relief = rings * 0.024 + bumps * 0.014;
	}

	// Screen-space derivative micro-normal relief (100% tangent-free, zero UV seam artifacts!)
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 nn = normalize(NORMAL);
	vec3 r1 = cross(dpdy, nn);
	vec3 r2 = cross(nn, dpdx);
	float det = dot(dpdx, r1);
	if (abs(det) > 1e-9) {
		vec3 grad = sign(det) * (dFdx(h_relief) * r1 + dFdy(h_relief) * r2);
		NORMAL = normalize(abs(det) * nn - grad);
	}

	float sub = smoothstep(waterline + 0.06, waterline - 0.06, world_point.y);
	vec3 trans = mix(vec3(1.0), reef_water_transmission(world_point), sub);
	float caustic = reef_sunlight(world_point, n) * sub;
	float up_ao = mix(0.56, 1.08, clamp(n.y * 0.5 + 0.5, 0.0, 1.0));
	ALBEDO = base * inst_tint * up_ao * trans * (1.0 + caustic * mix(0.45, 0.68, a01_art_weight));
	ROUGHNESS = out_rough;
	SPECULAR = out_spec;
}
