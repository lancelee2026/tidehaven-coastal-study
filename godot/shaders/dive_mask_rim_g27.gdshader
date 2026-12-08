shader_type canvas_item;

uniform float mask_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float breath_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float a03_art_weight : hint_range(0.0, 1.0) = 0.0;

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

	// Outer silicone skirt rim (A03 slims rim outward & softens black occlusion so >95% stays open)
	float skirt_in = mix(0.915, 0.948, a03_art_weight);
	float skirt_out = mix(0.975, 1.015, a03_art_weight);
	float skirt = smoothstep(skirt_in, skirt_out, d);
	// Soft inner glass bezel specular highlight
	float bevel_pos = mix(0.905, 0.938, a03_art_weight);
	float bevel = exp(-pow((d - bevel_pos) * 34.0, 2.0)) * (mix(0.18, 0.13, a03_art_weight) + 0.08 * breath_pulse);
	// Whisper-soft outer edge glass refraction darkening
	float vignette = smoothstep(mix(0.76, 0.85, a03_art_weight), 0.98, d) * mix(0.14, 0.055, a03_art_weight);

	vec3 rim_col = mix(vec3(0.015, 0.032, 0.042), vec3(0.018, 0.045, 0.058), a03_art_weight);
	vec3 bevel_col = vec3(0.32, 0.62, 0.68);
	vec3 col = mix(rim_col, bevel_col, clamp(bevel * 2.4, 0.0, 1.0));
	float a = clamp(skirt * mix(0.72, 0.44, a03_art_weight) + bevel + vignette, 0.0, mix(0.82, 0.52, a03_art_weight)) * mask_alpha;
	COLOR = vec4(col, a);
}
