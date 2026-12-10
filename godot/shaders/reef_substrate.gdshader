shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"
uniform sampler2D substrate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 material_tint = vec3(1.0);
uniform bool stone = false;
uniform bool recovered_optics = true;
uniform bool triplanar_stone = true;
uniform float stone_world_scale = 0.28;
varying vec3 world_point;
varying vec3 world_normal;

vec3 sample_triplanar_color(sampler2D tex, vec3 wp, vec3 wn, float sc) {
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= max(w.x + w.y + w.z, 1e-5);
	vec3 cx = texture(tex, wp.zy * sc).rgb;
	vec3 cy = texture(tex, wp.xz * sc).rgb;
	vec3 cz = texture(tex, wp.xy * sc).rgb;
	return cx * w.x + cy * w.y + cz * w.z;
}

vec2 sample_triplanar_rg(sampler2D tex, vec3 wp, vec3 wn, float sc) {
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= max(w.x + w.y + w.z, 1e-5);
	vec2 cx = texture(tex, wp.zy * sc).rg;
	vec2 cy = texture(tex, wp.xz * sc).rg;
	vec2 cz = texture(tex, wp.xy * sc).rg;
	return cx * w.x + cy * w.y + cz * w.z;
}

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 wn = normalize(world_normal);
	bool use_tri = stone && triplanar_stone;
	vec3 base = use_tri
		? sample_triplanar_color(substrate, world_point, wn, stone_world_scale)
		: texture(substrate, UV).rgb;
	float focus = reef_sunlight(world_point, wn);
	float roughness = 0.82;
	float a01_uw = a01_art_weight * (1.0 - smoothstep(11.0, 22.0, max(waterline - world_point.y, 0.0))) * smoothstep(0.0, 0.25, solar_weight);
	if (recovered_optics) {
		// The archive packs linear height and roughness in R and G.
		vec2 physical = use_tri
			? sample_triplanar_rg(relief, world_point, wn, stone_world_scale)
			: texture(relief, UV).rg;
		// Use the same historical texture in a second, rotated world-space
		// projection on the bed. Break up stripes following the mesh UVs.
		vec2 sediment_uv = vec2(dot(world_point.xz, vec2(0.42, 0.21)),
			dot(world_point.xz, vec2(-0.21, 0.42)));
		float sediment = stone ? physical.r : texture(relief, sediment_uv).r;
		float sand_ripple = 0.0;
		if (!stone && a01_uw > 0.001) {
			float r_coord = world_point.x * 3.8 + world_point.z * 1.65 + sin(world_point.z * 0.55) * 1.4;
			sand_ripple = (sin(r_coord) * 0.65 + sin(r_coord * 2.1 + 1.2) * 0.25) * 0.022 * a01_uw;
		}
		float height = (mix(physical.r, sediment, 0.27) - 0.5) * (stone ? 0.115 : 0.048) + sand_ripple;
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 n = normalize(NORMAL);
		vec3 r1 = cross(dpdy, n);
		vec3 r2 = cross(n, dpdx);
		float determinant = dot(dpdx, r1);
		if (abs(determinant) > 1e-9) {
			vec3 gradient = sign(determinant) * (dFdx(height) * r1 + dFdy(height) * r2);
			NORMAL = normalize(abs(determinant) * n - gradient);
		}
		roughness = stone ? mix(0.54, 0.92, physical.g) : mix(0.71, 0.94, physical.g);
		base *= material_tint;
		float sorting = sin(world_point.x * 0.48 + world_point.z * 0.29)
			* cos(world_point.z * 0.63 - world_point.x * 0.11);
		base *= mix(vec3(0.78, 0.81, 0.80), vec3(1.08, 1.05, 1.00),
			smoothstep(-0.70, 0.75, sorting + (sediment - 0.5) * 0.7));
		if (a01_uw > 0.001) {
			// Ground reef limestone with subtle marine olive-ochre biofilm & upward sunlit warmth vs crevice shadow (shallow daytime ONLY)
			vec3 bio = stone
				? mix(vec3(0.68, 0.74, 0.67), vec3(0.95, 0.91, 0.82), smoothstep(-0.15, 0.85, wn.y))
				: mix(vec3(0.84, 0.90, 0.90), vec3(0.96, 0.94, 0.88), smoothstep(-0.4, 0.6, sorting));
			base *= mix(vec3(1.0), bio, a01_uw);
		}
	}
	// Native lights still supply the light energy and cast the rock shadows.
	vec3 cam_w = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float base_light = mix(0.96, stone ? 0.84 : 0.80, a01_uw);
	float contrast = recovered_optics ? (stone ? mix(0.73, 1.05, a01_uw) : mix(0.86, 1.32, a01_uw)) : 0.0;
	ALBEDO = base * reef_water_transmission(world_point) * reef_s2b_view_attenuation(world_point, cam_w) * (base_light + focus * contrast);
	EMISSION = reef_s2b_column_inscatter(world_point, cam_w);
	ROUGHNESS = roughness;
	SPECULAR = 0.24;
}
