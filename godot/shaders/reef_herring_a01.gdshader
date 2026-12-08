shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// SEA-ART-A01 dedicated underwater silver-blue herring shader:
// Preserves pacific-herring.glb blend-shape swimming while applying real reef_optics
// water-column transmission, counter-shading, iridescent wet flank sheen, and caustics
// (eliminating the chalk-white unattenuated herring look!).

#include "res://shaders/reef_optics.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;

varying vec3 world_point;
varying vec3 world_normal;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 tex = texture(albedo_tex, UV).rgb;
	vec3 n = normalize(world_normal);
	float sub = smoothstep(waterline + 0.06, waterline - 0.06, world_point.y);
	vec3 trans = mix(vec3(1.0), reef_water_transmission(world_point), sub);
	// Counter-shaded oceanic pelagic palette: blue-teal dorsal, muted silvery-aqua flank, grounded belly
	vec3 dorsal = vec3(0.26, 0.46, 0.58);
	vec3 flank = vec3(0.62, 0.74, 0.78);
	vec3 base = tex * mix(flank * 0.72, mix(flank, dorsal, smoothstep(0.15, 0.75, n.y)), smoothstep(-0.65, 0.25, n.y));
	vec3 view_dir = normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz - world_point);
	float glint = pow(1.0 - max(dot(n, view_dir), 0.0), 2.8);
	float caustic = reef_sunlight(world_point, n) * sub;
	ALBEDO = (base + vec3(0.12, 0.26, 0.34) * glint * 0.45) * trans * (0.94 + caustic * 0.60);
	METALLIC = 0.24;
	ROUGHNESS = 0.26;
	SPECULAR = 0.68;
}
