shader_type sky;

uniform sampler2D panorama_tex : source_color, filter_linear_mipmap;
uniform vec3 zenith_color : source_color = vec3(0.0, 0.18, 0.76);
uniform vec3 mid_sky_color : source_color = vec3(0.04, 0.48, 0.96);
uniform vec3 horizon_color : source_color = vec3(0.46, 0.84, 1.0);
uniform vec3 ground_bounce : source_color = vec3(0.12, 0.62, 0.78);
uniform vec3 sun_dir = vec3(-0.34, 0.46, -0.82);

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
	float a = 0.52;
	for (int i = 0; i < 5; i++) {
		v += a * noise2d(p);
		p = p * 2.06 + vec2(13.7, 29.3);
		a *= 0.48;
	}
	return v;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 sdir = normalize(sun_dir);
	float up = clamp(d.y, 0.0, 1.0);

	// Deep royal cobalt zenith -> vibrant Frutiger Aero azure -> crisp cyan horizon
	vec3 sky_col = mix(horizon_color, mid_sky_color, smoothstep(0.0, 0.22, up));
	sky_col = mix(sky_col, zenith_color, smoothstep(0.18, 0.70, up));

	// Bold sculpted puffy white cumulus clouds with soft cerulean undersides
	if (d.y > 0.015) {
		vec2 cuv1 = d.xz / (d.y + 0.24) * 1.15 + vec2(TIME * 0.006, -TIME * 0.004);
		vec2 cuv2 = d.xz / (d.y + 0.18) * 1.85 + vec2(-TIME * 0.004, TIME * 0.005);
		float n1 = fbm(cuv1);
		float n2 = fbm(cuv2);
		float cloud_density = n1 * 0.72 + n2 * 0.28;

		float horizon_fade = smoothstep(0.015, 0.13, up) * (1.0 - smoothstep(0.68, 0.96, up) * 0.45);
		float mask = smoothstep(0.47, 0.66, cloud_density) * horizon_fade;
		float bright_top = smoothstep(0.54, 0.76, n1 + 0.08 * dot(d, sdir));
		vec3 cloud_shadow = vec3(0.56, 0.76, 0.95);
		vec3 cloud_lit = vec3(1.0, 1.0, 1.0);
		vec3 cloud_col = mix(cloud_shadow, cloud_lit, bright_top);
		sky_col = mix(sky_col, cloud_col, clamp(mask * 0.92, 0.0, 0.94));
	}

	// Crisp Frutiger Aero sun starburst + soft lens rays (Ref 2)
	float sun_dot = max(dot(d, sdir), 0.0);
	vec3 right_v = normalize(cross(vec3(0.0, 1.0, 0.0), sdir));
	vec3 up_v = normalize(cross(sdir, right_v));
	vec2 sun_plane = vec2(dot(d, right_v), dot(d, up_v));
	float ray_angle = atan(sun_plane.y, sun_plane.x);
	float starburst = pow(abs(cos(ray_angle * 4.0)), 14.0) * 0.55 + pow(abs(cos(ray_angle * 4.0 + 0.785)), 18.0) * 0.35;
	float ray_falloff = pow(sun_dot, 22.0) * (1.0 - smoothstep(0.985, 0.998, sun_dot) * 0.5);

	sky_col += vec3(0.95, 0.98, 1.0) * starburst * ray_falloff * 0.68;
	sky_col += vec3(1.0, 0.98, 0.92) * pow(sun_dot, 32.0) * 0.32;
	sky_col += vec3(1.0, 1.0, 0.97) * pow(sun_dot, 380.0) * 1.35;

	if (d.y < 0.0) {
		sky_col = mix(horizon_color, ground_bounce, smoothstep(0.0, -0.35, d.y));
	}

	COLOR = sky_col;
}
