shader_type sky;

uniform sampler2D panorama_tex : source_color, filter_linear_mipmap;
uniform vec3 zenith_color : source_color = vec3(0.0, 0.22, 0.74);
uniform vec3 mid_sky_color : source_color = vec3(0.06, 0.54, 0.92);
uniform vec3 horizon_color : source_color = vec3(0.52, 0.84, 0.98);
uniform vec3 ground_bounce : source_color = vec3(0.18, 0.58, 0.36);
uniform vec3 sun_dir = vec3(-0.35, 0.48, -0.80);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise2d(p);
		p = p * 2.05 + vec2(17.1, 31.7);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = clamp(d.y, 0.0, 1.0);

	// Rich Frutiger Aero cerulean-azure sky gradient
	vec3 sky_col = mix(horizon_color, mid_sky_color, smoothstep(0.0, 0.24, up));
	sky_col = mix(sky_col, zenith_color, smoothstep(0.20, 0.78, up));

	// Crisp sunlit cumulus clouds with soft blue-gray undersides
	if (d.y > 0.02) {
		vec2 cloud_uv = d.xz / (d.y + 0.20) * 1.05 + vec2(TIME * 0.008, -TIME * 0.005);
		float n = fbm(cloud_uv);
		float cloud_mask = smoothstep(0.48, 0.72, n) * smoothstep(0.02, 0.16, up) * (1.0 - smoothstep(0.70, 0.96, up) * 0.4);
		float puff = smoothstep(0.54, 0.80, n);
		vec3 cloud_col = mix(vec3(0.72, 0.88, 0.98), vec3(0.98, 0.99, 1.0), puff);
		sky_col = mix(sky_col, cloud_col, clamp(cloud_mask * 0.88, 0.0, 0.90));
	}

	// Crisp sun disk & soft warm glow (not blowing out the whole sky)
	float sun_dot = max(dot(d, normalize(sun_dir)), 0.0);
	sky_col += vec3(1.0, 0.97, 0.88) * pow(sun_dot, 20.0) * 0.22;
	sky_col += vec3(1.0, 0.99, 0.94) * pow(sun_dot, 280.0) * 1.3;

	if (d.y < 0.0) {
		sky_col = mix(horizon_color, ground_bounce, smoothstep(0.0, -0.35, d.y));
	}

	COLOR = sky_col;
}
