shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D substrate : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D caustics : source_color, filter_linear_mipmap, repeat_enable;
uniform float waterline = 0.034;
uniform float solar_weight = 1.0;
uniform vec3 sun_direction = vec3(0.49, 0.59, 0.63);
varying vec3 world_point;
varying vec3 world_normal;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float depth = max(waterline - world_point.y, 0.0);
	vec3 attenuation = exp(-vec3(0.057, 0.022, 0.012) * depth);
	vec3 sun = normalize(sun_direction);
	vec2 coordinate = world_point.xz + sun.xz * depth / max(0.28, sun.y);
	vec2 flow = vec2(TIME * 0.035, -TIME * 0.023);
	float a = texture(caustics, coordinate * 0.32 + flow).r;
	float b = texture(caustics, coordinate * 0.46 - flow.yx).r;
	float fleck = smoothstep(0.43, 0.9, min(a * 1.35, b * 1.26));
	float focus = exp(-depth * 0.21) * max(0.0, dot(world_normal, sun)) * solar_weight;
	// The caustic factor modulates reflectance. Godot's direct lights and occlusion still apply.
	ALBEDO = texture(substrate, UV).rgb * attenuation * (0.90 + fleck * focus * 0.26);
	ROUGHNESS = 0.82;
	SPECULAR = 0.32;
}
