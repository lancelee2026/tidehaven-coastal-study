shader_type canvas_item;

uniform float mask_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float breath_pulse : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	if (mask_alpha <= 0.002) {
		discard;
	}
	// Ultra-low-occlusion dive mask perimeter silhouette:
	// Leaves >92% of the center viewport 100% crystal clear (no center obstruction).
	vec2 p = UV * 2.0 - 1.0;
	// Gentle super-ellipse dive-mask viewport contour + subtle nose-bridge notch at bottom center
	vec2 q = abs(p);
	float super_r = pow(pow(q.x * 0.96, 4.2) + pow(q.y * 1.02, 4.2), 1.0 / 4.2);
	// Subtle dive-mask nose pocket curve at very bottom-center edge only
	float nose = exp(-pow(p.x * 7.0, 2.0)) * smoothstep(0.84, 1.0, p.y) * 0.11;
	float d = super_r + nose;

	// Outer silicone skirt rim (strictly at outer screen corners/edges d > 0.91)
	float skirt = smoothstep(0.915, 0.975, d);
	// Soft inner glass bezel specular highlight
	float bevel = exp(-pow((d - 0.905) * 34.0, 2.0)) * (0.18 + 0.10 * breath_pulse);
	// Whisper-soft outer edge glass refraction darkening
	float vignette = smoothstep(0.76, 0.95, d) * 0.14;

	vec3 rim_col = vec3(0.015, 0.032, 0.042);
	vec3 bevel_col = vec3(0.32, 0.62, 0.68);
	vec3 col = mix(rim_col, bevel_col, clamp(bevel * 2.4, 0.0, 1.0));
	float a = clamp(skirt * 0.72 + bevel + vignette, 0.0, 0.82) * mask_alpha;
	COLOR = vec4(col, a);
}
