shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// TE-G03 GPU Instanced 3D Rain Streaks with Analytical Cottage Roof + Porch Occlusion.
// Inherits A6 rain-a6.js architectural shelter bounds: ZERO rain indoors or under pergola!

uniform float rain_intensity = 0.0;
uniform float fall_speed = 13.5;
uniform vec2 wind_slant = vec2(-2.2, 0.9);
uniform vec3 volume_center = vec3(-5.0, 4.0, -2.0);
uniform vec3 rain_color = vec3(0.68, 0.76, 0.84);

uniform float min_precipitation_y = -10000.0;
uniform int district_roof_count = 0;
uniform vec4 district_roof_bounds[4];
uniform vec4 district_roof_axes[4];

varying float v_alpha;
varying vec3 v_world_pos;

bool is_sheltered(vec3 wp) {
	// Main cottage gable roof + eaves: x in [-13.45, 0.58], z in [-7.95, 0.58]
	if (wp.x >= -13.45 && wp.x <= 0.58 && wp.z >= -7.95 && wp.z <= 0.58 && wp.y < 6.55) {
		return true;
	}
	// Front porch overhang & pergola zone: x in [-8.38, -3.72], z in [0.0, 3.28]
	if (wp.x >= -8.38 && wp.x <= -3.72 && wp.z >= -0.05 && wp.z <= 3.28 && wp.y < 5.30) {
		return true;
	}
	return false;
}

bool is_district_sheltered(vec3 point) {
	for (int i = 0; i < district_roof_count; i++) {
		vec4 bounds = district_roof_bounds[i];
		vec4 axes = district_roof_axes[i];
		if (point.y <= axes.z && point.y >= axes.w) {
			vec2 axis_x = vec2(axes.x, -axes.y);
			vec2 axis_z = vec2(axes.y, axes.x);
			vec2 d = point.xz - bounds.xy;
			vec2 local = vec2(dot(d, axis_x), dot(d, axis_z));
			// Trace this wind-slanted streak up to the roof. Keep the
			// interior clear even under grazing wind at portals and eaves.
			vec2 upstream = d - wind_slant * ((axes.z - point.y) * (28.0 * 0.055 / 14.0));
			vec2 roof_hit = vec2(dot(upstream, axis_x), dot(upstream, axis_z));
			if (all(lessThanEqual(abs(local), bounds.zw)) ||
				all(lessThanEqual(abs(roof_hit), bounds.zw))) {
				return true;
			}
		}
	}
	return false;
}

void vertex() {
	// Instance origin carries normalized random seed in [0, 1)^3 packed in MODEL_MATRIX[3].xyz
	vec3 seed = MODEL_MATRIX[3].xyz;
	float span_xz = 28.0;
	float span_y = 14.0;

	float fall = fract(seed.y - TIME * (fall_speed / span_y) * (0.82 + 0.36 * seed.x));
	float y = volume_center.y - 3.0 + fall * span_y;
	float x = volume_center.x + (fract(seed.x + (1.0 - fall) * wind_slant.x * 0.055) - 0.5) * span_xz;
	float z = volume_center.z + (fract(seed.z + (1.0 - fall) * wind_slant.y * 0.055) - 0.5) * span_xz;

	vec3 drop_center = vec3(x, y, z);

	// Slant streak along rain velocity vector and billboard width toward camera
	vec3 vel_dir = normalize(vec3(wind_slant.x, -fall_speed, wind_slant.y));
	vec3 cam_w = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 to_cam = normalize(cam_w - drop_center);
	vec3 side = normalize(cross(vel_dir, to_cam));

	float streak_len = mix(0.42, 0.76, seed.z);
	float streak_w = 0.0095;
	vec3 wp = drop_center + side * (VERTEX.x * streak_w) + vel_dir * (VERTEX.y * streak_len);

	float dist = length(cam_w - drop_center);
	float near_fade = smoothstep(0.65, 2.2, dist);
	float far_fade = 1.0 - smoothstep(10.0, 14.5, dist);
	float shelter = is_sheltered(drop_center) ? 0.0 : 1.0;

	v_alpha = rain_intensity * near_fade * far_fade * shelter * (0.28 + 0.24 * seed.x);
	v_world_pos = wp;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
}

void fragment() {
	float v_taper = sin(clamp(UV.y, 0.0, 1.0) * 3.14159265);
	float u_taper = 1.0 - abs(UV.x * 2.0 - 1.0);
	float a = v_alpha * v_taper * u_taper;
	if (a < 0.01 || v_world_pos.y < min_precipitation_y || is_district_sheltered(v_world_pos)) {
		discard;
	}
	ALBEDO = rain_color;
	ALPHA = clamp(a, 0.0, 0.55);
}
