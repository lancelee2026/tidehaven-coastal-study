shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// TE-G28-WRECK-INTERIOR-PRODUCTION
// Soft volumetric sunbeam shafts filtering through broken aft deck beams into the hold.
// Fades cleanly by grazing view angle, vertical extent, and distance so cards never show hard edges.

uniform float solar_weight = 1.0;
uniform float sim_time = 0.0;
uniform vec3 beam_color : source_color = vec3(0.28, 0.68, 0.74);
uniform float intensity = 0.30;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Horizontal soft Gaussian profile across quad width
	float x_centered = (UV.x - 0.5) * 2.0;
	float horiz = exp(-x_centered * x_centered * 3.8);

	// Vertical fade: soft entry near top beams, gentle dissolve near sandy floor
	float v_top = smoothstep(0.0, 0.22, UV.y);
	float v_bot = smoothstep(1.0, 0.18, UV.y);

	// Gentle underwater caustic curtain shimmer
	float shimmer = 0.72 + 0.28 * sin(UV.x * 11.0 + sim_time * 0.85 + world_pos.x * 1.3)
		* cos(UV.y * 5.0 - sim_time * 0.55 + world_pos.z * 0.9);

	// Grazing-angle fade so looking edge-on at a shaft quad stays invisible
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float angle_fade = smoothstep(0.14, 0.58, ndotv);

	// Near-camera soft fade so swimming directly through a beam feels natural
	float cam_dist = length(CAMERA_POSITION_WORLD - world_pos);
	float near_fade = smoothstep(0.35, 1.25, cam_dist);
	float far_fade = 1.0 - smoothstep(18.0, 34.0, cam_dist);

	float alpha = horiz * v_top * v_bot * shimmer * angle_fade * near_fade * far_fade * intensity * clamp(solar_weight, 0.12, 1.0);
	ALBEDO = beam_color * alpha;
	ALPHA = clamp(alpha, 0.0, 0.45);
}
