shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D gravel_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D verge_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float rain_wetness = 0.0;
uniform bool shoulder = false;
uniform float a02_art_weight = 0.0;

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
	vec3 gravel_col = gravel * vec3(0.66, 0.62, 0.54);
	if (a02_art_weight > 0.001) {
		// Organic multi-octave edge feather breaking up polygonal footpath lines into natural coastal turf/sand
		float macro = sin(p.x * 0.85 + p.y * 0.62) * 0.14 + cos(p.x * 1.9 - p.y * 1.45) * 0.08;
		float a02_vw = verge_weight;
		if (shoulder) {
			// Shoulder transitions quickly into lush coastal grass so the embankment reads as hillside, not gravel wall
			a02_vw = smoothstep(0.02, 0.46, UV.x + macro + (rough_edge - 0.24) * 0.58);
			a02_vw = mix(0.58, 1.0, a02_vw);
		} else {
			// Footpath edges feather softly with irregular grass encroachments
			a02_vw = smoothstep(0.46, 0.96, abs(UV.x * 2.0 - 1.0) + macro + (rough_edge - 0.26) * 0.62);
		}
		verge_weight = mix(verge_weight, a02_vw, a02_art_weight);
		// Warmer sunlit sandy-shell coastal footpath gravel + richer coastal turf tint
		vec3 warm_gravel = gravel * vec3(0.76, 0.71, 0.60);
		gravel_col = mix(gravel_col, warm_gravel, a02_art_weight);
		vec3 lush_tint = mix(vec3(0.40, 0.51, 0.26), vec3(0.64, 0.60, 0.38),
			0.5 + 0.5 * sin(p.x * 0.37 + p.y * 0.19) * cos(p.y * 0.28));
		grass_tint = mix(grass_tint, lush_tint, a02_art_weight);
	}
	ALBEDO = mix(gravel_col, verge * grass_tint, verge_weight);
	ALBEDO *= mix(1.0, 0.68, rain_wetness);
	NORMAL_MAP = texture(gravel_normal, p * 0.78).rgb;
	NORMAL_MAP_DEPTH = 0.53 * (1.0 - verge_weight * 0.62);
	ROUGHNESS = mix(0.92, 0.64, rain_wetness);
	SPECULAR = 0.24;
}
