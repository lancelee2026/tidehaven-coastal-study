shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// TE-G03 Layered Hearth Fireplace Flame Shader (inheriting A8.5 details-a85.js 7-tongue flames).
// Single state contract: intensity = 0.0 when hearth is OFF -> complete zero-residual discard!

uniform float intensity = 1.0;
uniform float night_boost = 0.65;

varying vec2 v_uv;
varying float v_seed;

float hash12(vec2 v) {
	return fract(sin(dot(v, vec2(127.1, 311.7))) * 43758.545313);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	float seed = max(1.0, COLOR.r * 10.0);
	float v = UV.y;
	VERTEX.x += v * 0.017 * sin(6.8 * TIME + seed * 4.92 + v * 4.0);
	VERTEX.z += v * 0.036 * sin(4.2 * TIME + seed * 2.57 + v * 6.0);
	v_uv = UV;
	v_seed = seed;
}

void fragment() {
	if (intensity < 0.01) {
		discard;
	}
	float t = TIME * (1.0 + 0.083 * v_seed);
	float v = v_uv.y;
	float turn = (noise2d(vec2(v_seed + t * 2.5, v * 3.1 - t * 1.8)) - 0.5) * 0.48 * v;
	float h = 0.58 + 0.21 * sin(t * 2.8 + v_seed * 5.1) + 0.10 * sin(t * 7.3 + v_seed);
	float wiggle = sin(v * 10.0 - t * 5.6 + v_seed) * 0.11 * v;
	float w = (0.43 - 0.34 * pow(max(v, 0.001), 0.85)) * (1.0 + 0.22 * sin(v * 16.0 - t * 9.0 + v_seed));
	float shape = 1.0 - smoothstep(0.62, 1.0, abs(v_uv.x - 0.5 + turn + wiggle) / max(w, 0.035));
	shape *= smoothstep(0.008, 0.135, v) * (1.0 - smoothstep(h - 0.18, h + 0.02, v));
	float stream = noise2d(vec2(v_uv.x * 6.0 + v_seed, v * 9.0 - t * 3.0));
	float fine_lick = noise2d(vec2(v_uv.x * 13.0 - v_seed, v * 15.0 - t * 5.2));
	float heat = (0.68 - 0.52 * v) * shape + stream * 0.24 + fine_lick * 0.12;
	// Subtle rising ember sparks above flame body
	float spark_cell = noise2d(vec2(v_uv.x * 22.0 + v_seed * 3.1, v * 18.0 - t * 6.5));
	float spark = smoothstep(0.89, 0.96, spark_cell) * smoothstep(0.18, 0.55, v) * (1.0 - smoothstep(0.65, 0.96, v)) * (1.0 - abs(v_uv.x - 0.5) * 1.9);
	if (shape < 0.015 && spark < 0.05) {
		discard;
	}
	vec3 ember = mix(vec3(0.42, 0.062, 0.014), vec3(1.45, 0.46, 0.102), smoothstep(0.08, 0.55, heat));
	ember = mix(ember, vec3(2.20, 1.35, 0.57), smoothstep(0.55, 0.85, heat));
	float coal = (1.0 - smoothstep(0.09, 0.31, v)) * smoothstep(0.34, 0.78, stream) * shape;
	ember += vec3(0.67, 0.12, 0.023) * coal + vec3(2.2, 0.69, 0.115) * spark;
	ALBEDO = ember * mix(0.48, 0.86, night_boost) * intensity;
	ALPHA = clamp((shape * mix(0.74, 0.94, night_boost) * mix(0.70, 1.0, stream) + spark * 0.85) * intensity, 0.0, 1.0);
}
