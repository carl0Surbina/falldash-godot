shader_type sky;

uniform sampler2D panorama_tex : source_color, filter_linear_mipmap;
uniform vec3 zenith_color : source_color = vec3(0.02, 0.24, 0.78);
uniform vec3 mid_sky_color : source_color = vec3(0.10, 0.56, 0.96);
uniform vec3 horizon_color : source_color = vec3(0.56, 0.88, 1.0);
uniform vec3 ground_bounce : source_color = vec3(0.24, 0.72, 0.86);
uniform vec3 sun_dir = vec3(-0.34, 0.46, -0.82);

float soft_wave(vec2 p) {
	float v = 0.0;
	v += sin(p.x * 1.00 + cos(p.y * 0.85)) * 0.50;
	v += cos(p.y * 1.15 - sin(p.x * 0.78)) * 0.50;
	return v * 0.5 + 0.5;
}

float cloud_fbm(vec2 p) {
	float sum = 0.0;
	float amp = 0.52;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		sum += amp * soft_wave(p);
		p = rot * p * 1.92 + vec2(1.73, -2.41);
		amp *= 0.50;
	}
	return sum;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 sdir = normalize(sun_dir);
	float up = clamp(d.y, 0.0, 1.0);

	// Luminous biome-adaptive sky gradient (matches Meadow, Tropical, Sunset, Alpine & Golden Desert!)
	vec3 sky_col = mix(horizon_color, mid_sky_color, smoothstep(0.0, 0.26, up));
	sky_col = mix(sky_col, zenith_color, smoothstep(0.22, 0.78, up));
	// Biome-matched soft horizon mist band
	vec3 mist_tint = mix(horizon_color, vec3(1.0, 0.98, 0.95), 0.18);
	sky_col = mix(sky_col, mist_tint, (1.0 - smoothstep(0.0, 0.11, up)) * 0.48);

	// Soft, puffy sunlit multi-layered cumulus clouds tinted harmoniously with biome mid-sky
	if (d.y > 0.01) {
		float drift = mod(TIME * 0.012, 62.8318);
		vec2 dome_uv = d.xz / (d.y + 0.34);
		float c1 = cloud_fbm(dome_uv * 2.1 + vec2(drift, -drift * 0.6));
		float c2 = cloud_fbm(dome_uv * 3.8 + vec2(-drift * 0.7 + 3.1, drift * 0.4 + 1.4));
		float density = c1 * 0.68 + c2 * 0.32;

		float elev_fade = smoothstep(0.02, 0.16, up) * (1.0 - smoothstep(0.62, 0.95, up) * 0.55);
		float mask = smoothstep(0.51, 0.73, density) * elev_fade;

		float top_lit = smoothstep(0.46, 0.76, c1 + 0.12 * dot(d, sdir));
		vec3 cloud_under = mix(vec3(0.66, 0.82, 0.96), mid_sky_color * 0.92 + vec3(0.12), 0.55);
		vec3 cloud_top = mix(vec3(1.0, 0.995, 0.985), horizon_color * 0.25 + vec3(0.78), 0.30);
		vec3 cloud_col = mix(cloud_under, cloud_top, top_lit);
		sky_col = mix(sky_col, cloud_col, clamp(mask * 0.82, 0.0, 0.85));
	}

	// Radiant upper-left sun glow + gentle sunbeams
	float sun_dot = max(dot(d, sdir), 0.0);
	vec3 right_v = normalize(cross(vec3(0.0, 1.0, 0.0), sdir));
	vec3 up_v = normalize(cross(sdir, right_v));
	vec2 sun_plane = vec2(dot(d, right_v), dot(d, up_v));
	float ray_angle = atan(sun_plane.y, sun_plane.x);
	float rays = pow(abs(cos(ray_angle * 4.0)), 10.0) * 0.50 + pow(abs(cos(ray_angle * 4.0 + 0.785)), 14.0) * 0.30;
	float ray_falloff = pow(sun_dot, 16.0) * (1.0 - smoothstep(0.985, 0.998, sun_dot) * 0.5);

	sky_col += mix(vec3(0.94, 0.98, 1.0), horizon_color, 0.35) * rays * ray_falloff * 0.38;
	sky_col += vec3(1.0, 0.96, 0.86) * pow(sun_dot, 18.0) * 0.32;
	sky_col += vec3(1.0, 1.0, 0.96) * pow(sun_dot, 280.0) * 1.15;

	if (d.y < 0.0) {
		sky_col = mix(horizon_color, ground_bounce, smoothstep(0.0, -0.35, d.y));
	}

	COLOR = sky_col;
}
