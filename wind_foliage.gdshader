shader_type spatial;
render_mode cull_back;

// Vertex alpha is the sway weight: 0 at roots, 1 at the loosest tips.
uniform float sway_strength = 0.22;
uniform float wind_speed = 1.5;

void vertex() {
	vec3 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float gust = sin(TIME * wind_speed + world_position.x * 0.13 + world_position.z * 0.09);
	float flutter = sin(TIME * wind_speed * 3.1 + world_position.x * 0.8 + world_position.z * 0.6) * 0.3;
	VERTEX.x += (gust + flutter) * sway_strength * COLOR.a;
	VERTEX.z += gust * sway_strength * 0.5 * COLOR.a;
}

void fragment() {
	// Vertex colours are authored in sRGB.
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
