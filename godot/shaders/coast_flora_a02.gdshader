shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform float rain_wetness = 0.0;
uniform float wind_strength = 0.055;
uniform float roughness_base = 0.78;
uniform float pause_weight = 0.0;

varying vec3 world_pos;
varying vec3 v_col;
varying float h_frac;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	h_frac = clamp(UV.y, 0.0, 1.0);
	v_col = COLOR.rgb;
	float phase = TIME * (1.55 + fract(sin(dot(origin.xz, vec2(12.7, 31.1))) * 4375.5) * 0.55)
		+ origin.x * 0.45 + origin.z * 0.35;
	float gust = sin(TIME * 0.65 + origin.x * 0.14 - origin.z * 0.11) * 0.5 + 0.5;
	float sway = (sin(phase) * 0.7 + cos(phase * 1.43) * 0.3) * (0.55 + 0.65 * gust);
	float amp = wind_strength * (1.0 - pause_weight) * h_frac * h_frac;
	VERTEX.x += sway * amp;
	VERTEX.z += sway * amp * 0.45;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Subtle world-space warm/cool coastal sun mottling so large grass patches feel natural
	float patch_n = 0.5 + 0.5 * sin(world_pos.x * 0.55 + world_pos.z * 0.42) * cos(world_pos.z * 0.63 - world_pos.x * 0.31);
	vec3 tint = mix(vec3(0.90, 0.94, 0.88), vec3(1.10, 1.04, 0.92), patch_n);
	// Grounded root AO prevents harsh floating seam where blades meet soil/sand
	float root_ao = mix(0.56, 1.04, smoothstep(0.0, 0.34, h_frac));
	vec3 col = v_col * tint * root_ao;
	col *= mix(1.0, 0.72, rain_wetness);
	ALBEDO = col;
	// Warm translucent coastal sunlight glow through upper grass/scrub tips (dimmed in rain-night!)
	BACKLIGHT = col * mix(0.04, 0.38, h_frac) * (1.0 - rain_wetness * 0.85);
	ROUGHNESS = mix(roughness_base, 0.48, rain_wetness);
	SPECULAR = mix(0.24, 0.36, rain_wetness);
}
