shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D gravel_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D verge_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rain_wetness = 0.0;
uniform bool shoulder = false;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	vec3 gravel = texture(gravel_map, p * 0.78).rgb;
	vec2 grass_uv = mat2(vec2(0.838, -0.546), vec2(0.546, 0.838)) * vec2(p.x, -p.y);
	vec3 verge = mix(texture(verge_map, grass_uv * 0.73).rgb,
		texture(verge_map, grass_uv * 2.48 + vec2(7.2, -4.6)).rgb, 0.37);
	float rough_edge = dot(verge, vec3(0.26, 0.53, 0.21));
	float verge_weight = smoothstep(0.59, 1.0, abs(UV.x * 2.0 - 1.0) + (rough_edge - 0.27) * 0.52);
	if (shoulder) {
		verge_weight = mix(0.31, 1.0, smoothstep(0.05, 0.91, UV.x + (rough_edge - 0.23) * 0.68));
	}
	vec3 grass_tint = mix(vec3(0.38, 0.48, 0.27), vec3(0.62, 0.59, 0.39),
		0.5 + 0.5 * sin(p.x * 0.37 + p.y * 0.19) * cos(p.y * 0.28));
	ALBEDO = mix(gravel * vec3(0.66, 0.62, 0.54), verge * grass_tint, verge_weight);
	ALBEDO *= mix(1.0, 0.68, rain_wetness);
	NORMAL_MAP = texture(gravel_normal, p * 0.78).rgb;
	NORMAL_MAP_DEPTH = 0.53 * (1.0 - verge_weight * 0.62);
	ROUGHNESS = mix(0.92, 0.64, rain_wetness);
	SPECULAR = 0.24;
}
