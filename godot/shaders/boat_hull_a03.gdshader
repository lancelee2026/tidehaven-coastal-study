shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// SEA-ART-A03 (G22-HULL-WATER-EDGE): World-space wet waterline & weathered marine paint shader
// applied strictly to the moored clinker dinghy hull when --sea-art-a03 is ON.
// Zero changes to hull collision, steering, cargo, or coastal_ocean dry_hull cutout contract.

uniform vec3 base_albedo : source_color = vec3(0.11, 0.21, 0.19);
uniform float waterline_y = 0.034;
uniform float base_roughness : hint_range(0.1, 1.0) = 0.64;
uniform sampler2D wood_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float plank_normal_scale : hint_range(0.0, 1.0) = 0.32;

varying vec3 world_point;
varying vec3 world_normal;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float h_above = world_point.y - waterline_y;

	// Subtle organic waterline wave-wash ripple variation along hull length
	float wash_var = 0.024 * sin(world_point.x * 3.8 + world_point.z * 3.4) + 0.012 * cos(world_point.x * 9.2 - world_point.z * 7.8);
	float h_wet = h_above + wash_var;

	// 1) Wet darkened submerged/splash hull band (below waterline + 0.14 m)
	float wet_band = 1.0 - smoothstep(-0.02, 0.16, h_wet);
	// 2) Subtle olive-brown tidal algae / marine waterline scum ring right along the waterline
	float algae_band = exp(-pow((h_wet - 0.015) / 0.055, 2.0)) * (0.55 + 0.45 * sin(world_point.x * 11.0 + world_point.z * 8.5));
	// 3) Soft sun-dried salt spray & subtle coastal weathering just above splash line
	float salt_mist = exp(-pow((h_wet - 0.17) / 0.075, 2.0)) * (0.45 + 0.55 * cos(world_point.x * 14.0 - world_point.z * 10.0));

	vec3 col = base_albedo;
	// Subtle weathered marine patina on dry upper planks
	col = mix(col, col * vec3(1.06, 1.05, 1.02) + vec3(0.015, 0.018, 0.016), smoothstep(0.18, 0.42, h_wet) * 0.25);
	// Dried sea-salt bloom above splash zone
	col = mix(col, vec3(0.42, 0.46, 0.45), salt_mist * 0.14);
	// Marine waterline algae/bio-stain
	col = mix(col, vec3(0.075, 0.115, 0.068), algae_band * 0.48);
	// Water-soaked darkening right along & below waterline
	col *= mix(1.0, 0.56, wet_band);

	ALBEDO = col;
	ROUGHNESS = mix(base_roughness, 0.22, wet_band);
	SPECULAR = mix(0.42, 0.68, wet_band);
	NORMAL_MAP = texture(wood_normal, UV * vec2(1.4, 1.4)).rgb;
	NORMAL_MAP_DEPTH = plank_normal_scale;
}
