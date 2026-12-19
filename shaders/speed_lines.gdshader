shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float dive_tint : hint_range(0.0, 1.0) = 0.0;
uniform float boost_flash : hint_range(0.0, 1.0) = 0.0;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

void fragment() {
	if (intensity < 0.005 && boost_flash < 0.005) {
		COLOR = vec4(0.0);
	} else {
		vec2 uv = SCREEN_UV - vec2(0.5, 0.52);
		vec2 p = vec2(uv.x * 1.15, uv.y * 0.85);
		float r = length(p);
		float ang = atan(p.y, p.x);

		// Crisp, razor-sharp tapered Haste-style radial speed lines around outer edges
		float sec1 = 72.0;
		float a1 = (ang + 3.14159265) / 6.2831853 * sec1;
		float id1 = floor(a1);
		float f1 = fract(a1);
		float rnd1 = hash11(id1 + 11.7);
		float t1 = fract(TIME * (2.8 + rnd1 * 2.0) + rnd1 * 7.3);
		float taper1 = smoothstep(0.32, 0.78, r);
		float half_w1 = mix(0.03, 0.16, taper1 * intensity);
		float angular1 = 1.0 - smoothstep(half_w1 * 0.35, half_w1, abs(f1 - 0.5));
		float inner1 = mix(0.48, 0.30, intensity) + rnd1 * 0.14 - t1 * 0.06;
		float radial1 = smoothstep(inner1, inner1 + 0.14, r);
		float streak1 = angular1 * radial1 * step(0.30 - intensity * 0.18, rnd1);

		float sec2 = 38.0;
		float a2 = (ang + 3.14159265) / 6.2831853 * sec2;
		float id2 = floor(a2);
		float f2 = fract(a2);
		float rnd2 = hash11(id2 + 91.3);
		float t2 = fract(TIME * (3.6 + rnd2 * 1.6) + rnd2 * 5.1);
		float taper2 = smoothstep(0.36, 0.82, r);
		float half_w2 = mix(0.025, 0.14, taper2 * intensity);
		float angular2 = 1.0 - smoothstep(half_w2 * 0.35, half_w2, abs(f2 - 0.5));
		float inner2 = mix(0.52, 0.34, intensity) + rnd2 * 0.12 - t2 * 0.05;
		float radial2 = smoothstep(inner2, inner2 + 0.12, r);
		float streak2 = angular2 * radial2 * step(0.42 - intensity * 0.20, rnd2);

		float streaks = clamp(streak1 * 0.85 + streak2 * 1.0, 0.0, 1.0);
		float edge_vig = smoothstep(0.48, 0.90, r);

		// Subtle crisp cyan-blue edge backing so white streaks pop even against bright sky!
		vec3 edge_col = mix(vec3(0.10, 0.68, 0.96), vec3(0.06, 0.52, 0.98), dive_tint);
		vec3 streak_col = mix(vec3(0.95, 0.99, 1.0), vec3(0.74, 0.98, 1.0), dive_tint * 0.65);
		streak_col = mix(streak_col, vec3(1.0, 0.95, 0.68), boost_flash * 0.55);

		float bg_a = edge_vig * (intensity * 0.16 + dive_tint * 0.12 + boost_flash * 0.14);
		float st_a = streaks * intensity * 0.86;
		float out_a = clamp(bg_a + st_a, 0.0, 0.90);
		vec3 out_rgb = mix(edge_col, streak_col, clamp(st_a / max(out_a, 0.001), 0.0, 1.0));
		COLOR = vec4(out_rgb, out_a);
	}
}
