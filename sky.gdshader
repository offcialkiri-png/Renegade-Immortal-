shader_type sky;

// A cheap approximation of atmospheric scattering: a Rayleigh-style gradient
// and phase term, plus a Mie-style glow around the sun.
uniform vec3 zenith_color : source_color = vec3(0.22, 0.45, 0.82);
uniform vec3 horizon_color : source_color = vec3(0.70, 0.83, 0.92);
uniform float night_amount = 0.0;
uniform sampler2D cloud_noise : repeat_enable, filter_linear_mipmap;

void sky() {
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 color = mix(horizon_color, zenith_color, pow(up, 0.45));

	if (LIGHT0_ENABLED) {
		float mu = dot(EYEDIR, LIGHT0_DIRECTION);
		color *= 0.82 + 0.18 * 0.75 * (1.0 + mu * mu);
		float g = 0.76;
		float mie = (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * mu, 1.5);
		color += LIGHT0_COLOR * mie * 0.025 * (1.0 - up * 0.6);
		color += LIGHT0_COLOR * smoothstep(0.9993, 0.9997, mu) * 4.0;
	}

	if (!AT_CUBEMAP_PASS && EYEDIR.y > 0.0) {
		vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.18);
		float density = texture(cloud_noise, uv * 0.16 + vec2(TIME * 0.0025, TIME * 0.001)).r;
		float cover = smoothstep(0.52, 0.74, density) * smoothstep(0.0, 0.2, EYEDIR.y);
		vec3 cloud = mix(horizon_color * 1.1 + vec3(0.12), horizon_color * 0.6, night_amount);
		color = mix(color, cloud, cover * 0.75);

		vec3 cell = floor(EYEDIR * 220.0);
		float star = fract(sin(dot(cell, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		color += vec3(step(0.997, star)) * night_amount * (1.0 - cover);
	}

	color = mix(color, horizon_color * 0.7, smoothstep(0.0, -0.25, EYEDIR.y));
	COLOR = color;
}
