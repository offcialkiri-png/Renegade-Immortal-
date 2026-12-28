shader_type spatial;
render_mode cull_back;

// Splat weights come from vertex colour: r grass, g rock, b road, a sand/mud.
uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 grass_light : source_color = vec3(0.45, 0.66, 0.30);
uniform vec3 grass_dark : source_color = vec3(0.18, 0.42, 0.27);
uniform vec3 rock_color : source_color = vec3(0.47, 0.47, 0.51);
uniform vec3 road_color : source_color = vec3(0.64, 0.54, 0.39);
uniform vec3 sand_color : source_color = vec3(0.55, 0.47, 0.34);

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float fine = texture(detail_noise, world_position.xz * 0.11).r;
	float broad = texture(detail_noise, world_position.xz * 0.011).r;
	float strata = texture(detail_noise, vec2(world_position.x + world_position.z, world_position.y * 4.0) * 0.03).r;

	vec3 grass = mix(grass_dark, grass_light, smoothstep(0.3, 0.7, broad)) * (0.75 + 0.5 * fine);
	vec3 rock = rock_color * (0.6 + 0.8 * strata);
	vec3 road = road_color * (0.8 + 0.4 * fine);
	vec3 sand = sand_color * (0.85 + 0.3 * fine);

	// Noise roughens the borders between layers.
	vec4 weight = COLOR;
	weight.r *= 0.6 + 0.8 * (1.0 - fine);
	weight.g *= 0.6 + 0.8 * strata;
	weight.b *= 0.7 + 0.6 * fine;
	weight.a *= 0.7 + 0.6 * broad;
	weight = weight * weight;
	float total = weight.r + weight.g + weight.b + weight.a + 0.0001;

	ALBEDO = (grass * weight.r + rock * weight.g + road * weight.b + sand * weight.a) / total;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
