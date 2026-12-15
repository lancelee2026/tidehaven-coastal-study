shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"
uniform sampler2D tissue : source_color, filter_linear_mipmap, repeat_disable;
uniform bool broad_frond = false;
uniform float blade_height = 0.65;
uniform float a02_meadow_mode = 0.0;
uniform float la03_flora_mode = 0.0;
varying vec3 world_point;
varying vec3 world_normal;
varying float growth;
varying float tuft;
varying vec3 v_meta;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	v_meta = COLOR.rgb;
	tuft = fract(sin(dot(origin.xz, vec2(13.17, 37.31))) * 43758.54);
	float height = clamp(VERTEX.y / blade_height, 0.0, 1.0);

	if (la03_flora_mode > 0.001) {
		// LIFE-ART-03: Root-locked, per-blade phase-staggered marine eelgrass & Laminaria/Macrocystis kelp current flow
		float h_norm = clamp(v_meta.g, 0.0, 1.0);
		float blade_seed = v_meta.b;
		float root_lock = smoothstep(0.035, 0.18, h_norm);
		float flex_w = root_lock * pow(h_norm, broad_frond ? 1.55 : 1.72);
		vec3 w_approx = origin + VERTEX * 0.5;
		// Coherent low-frequency coastal ocean swell traveling across the reef
		vec2 curr_dir = vec2(0.927, 0.375);
		vec2 cross_dir = vec2(-0.375, 0.927);
		float swell_phase = TIME * 0.62 - dot(w_approx.xz, vec2(0.19, 0.12));
		float swell = 0.55 * sin(swell_phase) + 0.30 * sin(swell_phase * 1.63 + 1.1) + 0.18;
		// Per-blade / per-frond staggered traveling wave (eliminates synchronized broom-wag!)
		float b_phase = TIME * (broad_frond ? 0.95 : 1.28) + blade_seed * 6.28318 + tuft * 3.14159;
		float travel = sin(b_phase - h_norm * (broad_frond ? 2.8 : 3.6));
		float flutter = cos(b_phase * 0.78 + h_norm * 2.5 + blade_seed * 4.1);
		vec2 horiz = vec2(0.0);
		if (broad_frond) {
			// Kelp / Giant Kelp: stipe bends gently in wide arcs; ruffled blades trail & ripple flexibly
			float is_blade = 1.0 - smoothstep(0.40, 0.52, v_meta.r);
			float stipe_amp = min(0.42, blade_height * 0.095);
			float frond_amp = mix(0.05, 0.15, is_blade) * min(1.35, blade_height * 0.45);
			horiz = curr_dir * (swell * stipe_amp + travel * frond_amp * 0.75) * flex_w
				+ cross_dir * (flutter * frond_amp * 0.58 + 0.04 * sin(swell_phase * 0.85)) * flex_w;
		} else {
			// Marine eelgrass (Zostera/Posidonia): flowing low-frequency swell + soft independent ribbon flutter
			float grass_amp = mix(0.085, 0.135, clamp(blade_height / 0.72, 0.45, 1.1));
			horiz = curr_dir * (swell * grass_amp * 0.85 + travel * 0.042) * flex_w
				+ cross_dir * (flutter * 0.036 + travel * 0.020) * flex_w;
		}
		// Arc-length conservation: bent blades/fronds curve downward slightly instead of rubber-stretching
		float drop_y = min(max(0.0, VERTEX.y) * 0.24, dot(horiz, horiz) * (broad_frond ? 0.32 : 0.55));
		VERTEX.xz += horiz * la03_flora_mode;
		VERTEX.y -= drop_y * la03_flora_mode;
		// Tilt normal gently with current bend so underwater caustics shimmer organically
		vec3 bend_n = normalize(NORMAL + vec3(horiz.x, 0.0, horiz.y) * (broad_frond ? 0.85 : 1.35) * flex_w);
		world_normal = normalize(MODEL_NORMAL_MATRIX * mix(NORMAL, bend_n, la03_flora_mode));
		world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		growth = mix(height, h_norm, la03_flora_mode);
	} else {
		float surge = sin(TIME * 0.76 + dot(origin.xz, vec2(0.16, 0.10)));
		float phase = TIME * 0.93 + tuft * 6.283;
		vec2 sway = vec2(sin(phase + height * 1.8), cos(phase * 0.86 + height * 2.4));
		float sway_scale = broad_frond ? 0.18 : mix(0.09, 0.14, a01_art_weight);
		VERTEX.xz += (vec2(surge, surge * 0.4) * 0.68 + sway * 0.32) * height * height * sway_scale;
		if ((a01_art_weight > 0.001 || a02_meadow_mode > 0.001) && !broad_frond) {
			// Gentle traveling S-wave ripple along flexible seagrass blades
			float w_mix = max(a01_art_weight, a02_meadow_mode);
			float wave = sin(TIME * 1.45 + origin.x * 0.42 + origin.z * 0.31 - height * 3.1 + tuft * 6.283);
			VERTEX.xz += vec2(wave * 0.045, wave * 0.024) * height * w_mix;
		}
		world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
		growth = height;
	}
}

void fragment() {
	float rib = pow(1.0 - abs(UV.x * 2.0 - 1.0), 5.0);
	float veins = pow(0.5 + 0.5 * sin(UV.x * 48.0 + UV.y * 9.0), 7.0);
	if (la03_flora_mode > 0.001) {
		float edge_d = abs(UV.x * 2.0 - 1.0);
		float long_fiber = pow(0.5 + 0.5 * cos(UV.x * 31.4 + 0.18 * sin(UV.y * 22.0 + v_meta.b * 6.28)), 6.0);
		vec3 pigment;
		float leaf_h = 0.0;
		float rough_v = 0.66;
		float spec_v = 0.20;
		float back_w = 0.48;
		if (!broad_frond) {
			// Marine eelgrass (Zostera / Posidonia): deep translucent sea-olive, soft sandy-olive sheath, mature epiphyte tips
			float age = clamp(v_meta.r, 0.0, 1.0);
			float sheath = smoothstep(0.03, 0.22, growth);
			float old_tip = smoothstep(0.54, 0.98, growth) * smoothstep(0.35, 0.88, age);
			vec3 sheath_col = vec3(0.068, 0.088, 0.044); // soft muted sandy-olive base (no stark black cut)
			vec3 base_leaf = mix(vec3(0.032, 0.086, 0.028), vec3(0.132, 0.232, 0.056), pow(growth, 0.76));
			vec3 warm_leaf = mix(vec3(0.064, 0.102, 0.030), vec3(0.205, 0.238, 0.064), pow(growth, 0.80));
			pigment = mix(base_leaf, warm_leaf, smoothstep(0.25, 0.84, age));
			pigment = mix(pigment, vec3(0.228, 0.242, 0.068), old_tip * 0.52);
			pigment = mix(sheath_col, pigment, sheath);
			pigment *= (0.84 + 0.16 * rib + 0.10 * long_fiber) * (1.0 - 0.12 * pow(edge_d, 4.0));
			pigment *= mix(vec3(0.84, 0.92, 0.98), vec3(1.16, 1.06, 0.82), fract(tuft * 1.73 + v_meta.b * 0.61));
			leaf_h = (rib * 0.45 + long_fiber * 0.22) * 0.0022;
			rough_v = mix(0.74, 0.52, growth);
			spec_v = 0.20;
			back_w = mix(0.16, 0.68, growth);
		} else {
			// Marine Laminaria & Macrocystis kelp: tissue-textured amber-olive lamina, woody stipe, golden gas bladders
			vec3 photo = texture(tissue, mix(vec2(0.024), vec2(0.963), UV)).rgb;
			float pig_l = dot(photo, vec3(0.36, 0.52, 0.12));
			float edge_thin = smoothstep(0.66, 0.98, edge_d);
			float wave_vein = pow(0.5 + 0.5 * sin(UV.x * 62.0 + 0.7 * sin(UV.y * 16.0 + v_meta.b * 6.28)), 7.0);
			vec3 lamina = mix(vec3(0.078, 0.108, 0.024), vec3(0.255, 0.252, 0.052), clamp(pig_l * 1.16 + growth * 0.26, 0.0, 1.0));
			lamina = mix(lamina, photo * vec3(0.96, 1.08, 0.48) + vec3(0.042, 0.048, 0.014), 0.48);
			lamina += vec3(0.032, 0.042, 0.010) * rib + vec3(0.042, 0.048, 0.012) * edge_thin;
			lamina *= (0.84 + 0.16 * wave_vein + 0.10 * edge_thin);
			vec3 stipe_col = vec3(0.105, 0.112, 0.036) * (0.76 + 0.35 * growth);
			vec3 bladder_col = vec3(0.285, 0.275, 0.068);
			float is_stipe = smoothstep(0.42, 0.55, v_meta.r);
			float is_bladder = smoothstep(0.76, 0.88, v_meta.r);
			pigment = mix(lamina, stipe_col, is_stipe);
			pigment = mix(pigment, bladder_col, is_bladder);
			pigment *= mix(vec3(0.86, 0.93, 0.96), vec3(1.16, 1.05, 0.82), fract(tuft * 1.37 + v_meta.b * 0.47));
			leaf_h = (rib * 0.26 + wave_vein * 0.18 + pig_l * 0.42) * 0.0038 * (1.0 - is_stipe * 0.7);
			rough_v = mix(0.60, 0.40, growth * (1.0 - is_stipe * 0.5));
			spec_v = mix(0.24, 0.36, 1.0 - is_stipe);
			back_w = mix(0.68, 0.12, is_stipe) + is_bladder * 0.38;
		}
		// Subtle fiber / kelp rib normal relief (BlueTime plantMaterial style)
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 nn = normalize(NORMAL);
		vec3 r1 = cross(dpdy, nn);
		vec3 r2 = cross(nn, dpdx);
		float det = dot(dpdx, r1);
		if (abs(det) > 1e-9) {
			vec3 grad = sign(det) * (dFdx(leaf_h) * r1 + dFdy(leaf_h) * r2);
			NORMAL = normalize(abs(det) * nn - grad);
		}
		vec3 wn = normalize(world_normal);
		float root_ao = mix(0.72, 1.05, smoothstep(0.0, 0.28, growth));
		float caustic = reef_sunlight(world_point, wn);
		vec3 trans = reef_water_transmission(world_point);
		vec3 color = pigment * root_ao * trans * (mix(0.72, 1.04, growth) + caustic * mix(0.44, 0.66, a01_art_weight));
		float through = clamp(dot(-wn, normalize(sun_direction + vec3(0.0, 0.35, 0.0))), 0.0, 1.0);
		ALBEDO = color;
		BACKLIGHT = color * vec3(0.95, 1.10, 0.50) * back_w * (0.30 + 0.70 * through);
		ROUGHNESS = rough_v;
		SPECULAR = spec_v;
	} else {
		vec3 pigment = mix(vec3(0.027, 0.060, 0.015), vec3(0.091, 0.173, 0.044), growth);
		if (a01_art_weight > 0.001 && !broad_frond) {
			// Living coastal eelgrass/seagrass gradient: shaded olive-teal root -> luminous sunlit olive-emerald tip
			vec3 a01_pig = mix(vec3(0.042, 0.092, 0.048), vec3(0.165, 0.275, 0.092), pow(growth, 0.82));
			pigment = mix(pigment, a01_pig, a01_art_weight);
		}
		if (a02_meadow_mode > 0.001) {
			// Botanical Zostera/Posidonia seagrass & oceanic Laminaria kelp using Blender vertex-color metadata:
			// v_meta.r = blade age/warmth, v_meta.g = sheath-to-tip height AO
			float age = clamp(v_meta.r, 0.0, 1.0);
			float sheath = smoothstep(0.12, 0.38, v_meta.g);
			vec3 root_sheath = vec3(0.034, 0.058, 0.024);
			vec3 young_blade = mix(vec3(0.040, 0.108, 0.036), vec3(0.128, 0.238, 0.070), pow(growth, 0.80));
			vec3 aged_blade  = mix(vec3(0.072, 0.105, 0.032), vec3(0.215, 0.228, 0.072), pow(growth, 0.84));
			vec3 kelp_frond  = mix(vec3(0.068, 0.088, 0.026), vec3(0.210, 0.198, 0.056), pow(growth, 0.80));
			vec3 a02_col = broad_frond ? kelp_frond : mix(young_blade, aged_blade, smoothstep(0.32, 0.90, age));
			a02_col = mix(root_sheath, a02_col, sheath);
			pigment = mix(pigment, a02_col, a02_meadow_mode);
		} else if (broad_frond) {
			vec3 leaf = texture(tissue, mix(vec2(0.024), vec2(0.963), UV)).rgb;
			pigment = mix(pigment * vec3(1.20, 0.93, 0.72), leaf * vec3(0.66, 0.83, 0.49), 0.49);
		}
		pigment *= mix(vec3(0.80, 0.91, 1.02), vec3(1.21, 1.08, 0.77), tuft);
		float root_ao = mix(1.0, mix(0.46, 1.06, smoothstep(0.0, 0.36, growth)), max(a01_art_weight, a02_meadow_mode));
		float caustic = reef_sunlight(world_point, normalize(world_normal));
		vec3 color = pigment * root_ao * reef_water_transmission(world_point)
			* (mix(0.59, 0.95, growth) + rib * 0.28 + veins * 0.08 + caustic * mix(0.43, 0.68, a01_art_weight));
		ALBEDO = color;
		BACKLIGHT = color * mix(mix(0.02, 0.24, growth), mix(0.08, 0.56, growth), max(a01_art_weight, a02_meadow_mode));
		ROUGHNESS = mix(0.84, mix(0.64, 0.52, a01_art_weight), growth);
		SPECULAR = mix(0.24, 0.34, a01_art_weight);
	}
}
