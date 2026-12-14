shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/reef_optics.gdshaderinc"

uniform sampler2D body_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform bool use_normal_tex = false;
uniform float side_swim = 0.0;
uniform bool whale_stroke = false;
uniform float tail_amplitude = 0.0;
uniform float tail_start = 0.22;
uniform float tail_extent = 1.18;
uniform float tail_cycle = 0.0;
uniform float roughness_val = 0.58;

varying vec3 world_point;
varying vec3 world_normal;

void vertex() {
	// BlueTime sea-life.ts: head +X, quadratically weighted and delayed tail.
	float span = clamp((-VERTEX.x - tail_start) / tail_extent, 0.0, 1.0);
	float cycle = tail_cycle - .86 * span;
	float stroke = tail_amplitude * span * span * sin(cycle);
	float slope = tail_amplitude * span * (2.0 * sin(cycle) - .86 * span * cos(cycle)) / tail_extent;
	if (whale_stroke) {
		// Historic BlueTime render.ts (kind 5), scale handled by the actor.
		float r = max(0.0, -VERTEX.x) / 9.0;
		float a = tail_cycle + VERTEX.x * .35;
		stroke = sin(a) * pow(r, 1.5) * .95;
		slope = .95 * (sin(a) * 1.5 * sqrt(r) / 9.0 - cos(a) * .35 * pow(r, 1.5));
	}
	VERTEX.y += stroke * (1.0 - side_swim);
	VERTEX.z += stroke * side_swim;
	NORMAL = normalize(NORMAL + vec3(slope * mix(NORMAL.y, NORMAL.z, side_swim), 0.0, 0.0));
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	// Archive images were uploaded with flipY=false. The GLB converter
	// uses conventional flipped V, so sample the original authored row here.
	vec2 source_uv = vec2(UV.x, 1.0 - UV.y);
	vec3 grain = texture(body_color, source_uv).rgb;
	float focus = reef_sunlight(world_point, normalize(world_normal));
	ALBEDO = grain * reef_water_transmission(world_point) * (0.91 + .57 * focus);
	if (use_normal_tex) {
		vec3 detail = texture(normal_tex, source_uv).rgb;
		NORMAL_MAP = vec3(detail.r, 1.0-detail.g, detail.b);
		NORMAL_MAP_DEPTH = .58;
	}
	ROUGHNESS = roughness_val;
	SPECULAR = .37;
}
