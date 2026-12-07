shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, unshaded;

varying vec2 opening;
varying float dist_eye;

void vertex() {
	opening = UV * 2.0 - 1.0;
	vec4 mv = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	dist_eye = length(mv.xyz);
}

void fragment() {
	float r = length(opening);
	if (r > 1.0) {
		discard;
	}
	float core = 1.0 - smoothstep(0.22, 0.46, r);
	float rim = exp(-pow((r - 0.50) * 5.5, 2.0));
	float opacity = (core * 0.78 + rim * 0.28) * (1.0 - smoothstep(10.0, 22.0, dist_eye));
	ALBEDO = mix(vec3(0.018, 0.032, 0.028), vec3(0.28, 0.25, 0.17), rim * 0.55);
	ALPHA = opacity;
}
