shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D stone_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 at_world;
varying vec3 normal_world;

void vertex() {
	at_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(normal_world);
	vec3 blend = pow(abs(n), vec3(4.0));
	blend /= blend.x + blend.y + blend.z;
	vec3 p = at_world * 0.38;
	vec3 tone = texture(stone_color, p.zy).rgb * blend.x
		+ texture(stone_color, p.xz).rgb * blend.y
		+ texture(stone_color, p.xy).rgb * blend.z;
	float water_mark = -0.045 + 0.037 * sin(at_world.x * 4.3 + at_world.z * 2.4)
		+ 0.024 * cos(at_world.z * 9.4 - at_world.x * 2.2);
	float damp = 1.0 - smoothstep(water_mark - 0.17, water_mark + 0.16, at_world.y);
	float grit = smoothstep(0.052, 0.14, abs(at_world.y - water_mark - 0.075));
	vec3 dry = tone * vec3(0.96, 0.89, 0.76);
	vec3 wet = tone * vec3(0.54, 0.56, 0.51);
	ALBEDO = mix(dry, wet, damp) + (1.0 - grit) * (1.0 - damp) * vec3(0.044, 0.037, 0.022);
	ROUGHNESS = mix(0.91, 0.63, damp);
	SPECULAR = mix(0.25, 0.37, damp);

	// Reorient the three existing tangent-space normal samples into world space, then view.
	vec3 snx = texture(stone_normal, p.zy).rgb * 2.0 - 1.0;
	vec3 sny = texture(stone_normal, p.xz).rgb * 2.0 - 1.0;
	vec3 snz = texture(stone_normal, p.xy).rgb * 2.0 - 1.0;
	vec3 relief = vec3(0.0, snx.y, snx.x) * blend.x
		+ vec3(sny.x, 0.0, sny.y) * blend.y
		+ vec3(snz.x, snz.y, 0.0) * blend.z;
	relief -= n * dot(n, relief);
	NORMAL = normalize((VIEW_MATRIX * vec4(n + relief * 0.47, 0.0)).xyz);
}
