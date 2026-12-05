shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix, diffuse_lambert, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"

// Faithful Godot port of bluetime@72c124f moon-jellies.ts bell pulsation & tissue optics.
uniform float phase : hint_range(0.0, 1.0) = 0.25;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

varying vec3 world_point;
varying vec3 world_normal;
varying vec2 body_uv;
varying float tissue_kind;
varying float stroke;

void vertex() {
	body_uv = UV;
	// Tissue kind is packed in COLOR.r * 5.0 (0.0=outer bell, 0.49=inner bell,
	// 1.0/1.32=gonads, 2.0=oral arms, 3.0=marginal tentacles, 4.0=radial canals).
	tissue_kind = COLOR.r * 5.0;
	vec3 p = VERTEX;
	float wave = 6.2831853 * (TIME * (0.37 + phase * 0.055) + phase);
	stroke = pow(0.5 + 0.5 * cos(wave), 3.1);
	float radial = clamp(length(VERTEX.xz) / 0.30, 0.0, 1.0);
	p.xz *= 1.0 - 0.225 * stroke * radial;
	p.y -= 0.042 * stroke * radial * radial;
	p.y += 0.012 * stroke * (1.0 - radial);
	float trailing = max(0.0, -VERTEX.y);
	p.x += sin(wave - 18.0 * trailing + phase * 11.0) * trailing * 0.19;
	p.z += cos(wave * 0.83 - 13.0 * trailing) * trailing * 0.11;
	VERTEX = p;
	world_point = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n_view = normalize(NORMAL);
	vec3 v_view = normalize(VIEW);
	float facing = abs(dot(n_view, v_view));
	float rim = pow(1.0 - facing, 2.1);
	vec3 to_sun_view = normalize((VIEW_MATRIX * vec4(normalize(sun_direction), 0.0)).xyz);
	float light = 0.39 + 0.61 * abs(dot(n_view, to_sun_view));
	float radius = body_uv.y;

	vec3 color;
	float alpha;
	if (tissue_kind < 0.6) {
		float radial_phase = body_uv.x * 100.531 + sin(body_uv.y * 17.0 + body_uv.x * 25.1327) * 0.23;
		float web = pow(0.5 + 0.5 * cos(radial_phase), 8.0) * smoothstep(0.29, 0.63, radius) * 0.18;
		float edge = smoothstep(0.87, 0.99, radius);
		float granule = 0.5 + 0.5 * sin(body_uv.x * 338.0 + sin(radius * 153.0) * 2.0) * sin(radius * 170.4);
		color = mix(vec3(0.18, 0.42, 0.48), vec3(0.66, 0.82, 0.80), pow(rim, 0.72) * 0.69 + edge * 0.14 + web * 0.16);
		alpha = (0.055 + rim * 0.38 + edge * 0.14 + web * 0.14 + granule * 0.028) * (1.0 - 0.28 * step(0.15, tissue_kind));
	} else if (tissue_kind < 1.6) {
		float folds = 0.5 + 0.5 * sin(body_uv.y * 73.0 + body_uv.x * 9.0 + sin(body_uv.y * 109.0) * 2.0);
		color = mix(vec3(0.42, 0.18, 0.26), vec3(0.80, 0.50, 0.44), light * 0.55 + folds * 0.25);
		alpha = 0.44 + folds * 0.20 + rim * 0.10;
	} else if (tissue_kind < 2.8) {
		float ruffle = pow(0.5 + 0.5 * cos(body_uv.x * 18.0 + body_uv.y * 20.0), 2.0);
		color = mix(vec3(0.18, 0.44, 0.45), vec3(0.76, 0.80, 0.62), ruffle * 0.52 + rim * 0.26);
		alpha = 0.22 + ruffle * 0.28 + rim * 0.16;
	} else {
		color = mix(vec3(0.32, 0.56, 0.56), vec3(0.74, 0.84, 0.76), light * 0.74 + rim * 0.19);
		alpha = (tissue_kind > 3.5 ? 0.18 : 0.48) * (1.0 - 0.45 * body_uv.y);
	}

	float dist_to_eye = length(world_point - CAMERA_POSITION_WORLD);
	float haze = 1.0 - smoothstep(20.0, 46.0, dist_to_eye);
	float below_surface = smoothstep(waterline - 0.04, waterline - 0.22, world_point.y);
	vec3 trans = reef_water_transmission(world_point);
	float caustic = reef_sunlight(world_point, normalize(world_normal));
	vec3 lit = color * trans * (0.72 + 0.28 * light + caustic * 0.34);

	ALBEDO = lit * 0.62;
	EMISSION = lit * (0.08 + 0.46 * solar_weight + caustic * 0.22) * haze * below_surface;
	ROUGHNESS = 0.28;
	SPECULAR = 0.42;
	ALPHA = clamp(alpha * fade * haze * below_surface, 0.0, 0.90);
}
