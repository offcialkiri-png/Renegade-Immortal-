shader_type spatial;
render_mode blend_mix, cull_back;

// COLOR.r holds the water depth baked from the terrain (0 shore, 1 deep),
// which avoids a costly depth texture read on phones.
uniform sampler2D ripple_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 shallow_color : source_color = vec3(0.30, 0.70, 0.68);
uniform vec3 deep_color : source_color = vec3(0.04, 0.24, 0.38);
uniform vec3 reflection_color : source_color = vec3(0.72, 0.85, 0.94);

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += sin(TIME * 1.3 + world_position.x * 0.35) * 0.05 + cos(TIME * 0.9 + world_position.z * 0.42) * 0.04;
}

void fragment() {
	float a = texture(ripple_noise, world_position.xz * 0.055 + vec2(TIME * 0.018, TIME * 0.011)).r;
	float b = texture(ripple_noise, world_position.xz * 0.083 - vec2(TIME * 0.014, TIME * 0.021)).r;
	vec3 bumped = normalize(vec3(a - 0.5, 1.6, b - 0.5));
	NORMAL = normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz);

	float depth = COLOR.r;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float foam = (1.0 - smoothstep(0.02, 0.18, depth)) * smoothstep(0.45, 0.65, a);

	vec3 body = mix(shallow_color, deep_color, depth);
	ALBEDO = mix(body, reflection_color, fresnel * 0.7) + vec3(foam * 0.5);
	ALPHA = clamp(mix(0.55, 0.9, depth) + fresnel * 0.2 + foam * 0.3, 0.0, 1.0);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
