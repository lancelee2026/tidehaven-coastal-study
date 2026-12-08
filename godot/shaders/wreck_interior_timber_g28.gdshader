shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// TE-G28-WRECK-INTERIOR-PRODUCTION
// Reuses the existing Poly Haven CC0 Weathered Peeling Timber (wreck-timber-color.webp,
// wreck-timber-relief.jpg) and shared reef_optics.gdshaderinc so the aft hold timbers
// match the Point Reyes photogrammetry hull seamlessly under live underwater optics.

#include "res://shaders/reef_optics.gdshaderinc"

uniform sampler2D detail_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float floor_y = -27.25;
uniform vec3 wood_tint : source_color = vec3(0.92, 0.85, 0.78);
uniform float a03_art_weight : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_point;
varying vec3 world_normal;
varying vec4 v_color;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_color = COLOR;
}

void fragment() {
	// Match reef_scanned_surface.gdshader triplanar projection axes for cohesive timber grain
	vec3 p = vec3(world_point.z, world_point.y, -world_point.x);
	vec3 n_world = normalize(world_normal);
	vec3 weight = pow(abs(vec3(n_world.z, n_world.y, -n_world.x)), vec3(5.0));
	weight /= max(dot(weight, vec3(1.0)), 0.001);

	vec2 side_uv = vec2(p.y * 0.61 + p.x * 0.07, p.z * 0.48 + 0.27);
	vec2 deck_uv = vec2(p.x * 0.66 + 0.26, p.z * 0.48 + 0.84);
	vec2 end_uv = vec2(p.y * 0.61 + 0.11, p.x * 0.48 + 0.48);

	vec3 wood = texture(detail_color, side_uv).rgb * weight.x
		+ texture(detail_color, deck_uv).rgb * weight.y
		+ texture(detail_color, end_uv).rgb * weight.z;
	vec2 relief = texture(detail_relief, side_uv).rg * weight.x
		+ texture(detail_relief, deck_uv).rg * weight.y
		+ texture(detail_relief, end_uv).rg * weight.z;

	// Subtle height-based silt & algae patina near the seabed floor + vertex AO tint
	float h_above_floor = clamp((world_point.y - floor_y) / 1.4, 0.0, 1.0);
	float silt_mix = (1.0 - smoothstep(0.0, 0.55, h_above_floor)) * clamp(n_world.y * 0.65 + 0.35, 0.0, 1.0);
	float moss_mix = smoothstep(0.15, 0.85, h_above_floor) * clamp(n_world.y * 0.5 + 0.25, 0.0, 1.0) * 0.24;

	float height = (relief.r - 0.5) * 0.026;
	vec3 n = normalize(NORMAL);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float determinant = dot(dx, r1);
	if (abs(determinant) > 1e-9) {
		NORMAL = normalize(abs(determinant) * n - sign(determinant) * (dFdx(height) * r1 + dFdy(height) * r2));
	}

	vec3 base = wood * wood_tint * v_color.rgb;
	if (a03_art_weight > 0.001) {
		// SEA-ART-A03 (G28-WRECK-INTERIOR-AV): Preserve rich waterlogged oak timber grain while
		// taming stark white peeling-paint peaks into dark sunken oak matching the Point Reyes hull.
		vec3 tamed = min(wood, vec3(0.46, 0.43, 0.37));
		vec3 oak_grain = pow(max(tamed, vec3(0.02)), vec3(1.16)) * vec3(1.08, 1.00, 0.88);
		float crevice_ao = mix(0.62, 1.08, smoothstep(0.18, 0.82, relief.r));
		vec3 a03_base = oak_grain * crevice_ao * v_color.rgb * 0.82;
		// Olive marine biofilm & fine seabed silt harmonization on upward & lower faces
		float bio_patina = clamp(n_world.y * 0.55 + 0.30, 0.0, 1.0) * smoothstep(0.06, 0.80, h_above_floor);
		a03_base = mix(a03_base, vec3(0.10, 0.15, 0.12), bio_patina * 0.36);
		a03_base = mix(a03_base, vec3(0.24, 0.25, 0.20), silt_mix * 0.48);
		base = mix(base, a03_base, a03_art_weight);
	}
	base = mix(base, vec3(0.11, 0.16, 0.12), moss_mix);
	base = mix(base, vec3(0.32, 0.31, 0.25), silt_mix * 0.38);
	base += vec3(0.025, 0.024, 0.018) * (1.0 - 0.80 * a03_art_weight);

	ALBEDO = base * reef_water_transmission(world_point) * (0.94 + 0.76 * reef_sunlight(world_point, n_world));
	ROUGHNESS = mix(mix(0.56, 0.95, relief.g), mix(0.74, 0.96, relief.g), a03_art_weight);
	SPECULAR = mix(0.20, 0.14, a03_art_weight);
}
