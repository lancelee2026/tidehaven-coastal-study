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
	vec3 verge = texture(verge_map, p * 1.04).rgb;
	float rough_edge = dot(verge, vec3(0.26, 0.53, 0.21));
	float verge_weight = smoothstep(0.59, 1.0, abs(UV.x * 2.0 - 1.0) + (rough_edge - 0.27) * 0.52);
	if (shoulder) {
		verge_weight = mix(0.26, 1.0, smoothstep(0.0, 0.87, UV.x + (rough_edge - 0.31) * 0.31));
	}
	ALBEDO = mix(gravel * vec3(0.66, 0.62, 0.54), verge * vec3(0.51, 0.55, 0.35), verge_weight);
	ALBEDO *= mix(1.0, 0.68, rain_wetness);
	NORMAL_MAP = texture(gravel_normal, p * 0.78).rgb;
	NORMAL_MAP_DEPTH = 0.53 * (1.0 - verge_weight * 0.62);
	ROUGHNESS = mix(0.92, 0.64, rain_wetness);
	SPECULAR = 0.24;
}
