shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// Tropical Frutiger Aero crystal lagoon (matches attached mockup!)
uniform vec3 shallow_turquoise : source_color = vec3(0.0, 0.82, 0.78);
uniform vec3 mid_lagoon_cyan : source_color = vec3(0.0, 0.58, 0.86);
uniform vec3 deep_sapphire : source_color = vec3(0.0, 0.34, 0.78);
uniform vec3 sky_reflect : source_color = vec3(0.46, 0.86, 1.0);
uniform vec3 foam_color : source_color = vec3(0.95, 0.99, 1.0);

varying vec3 world_pos;
varying float v_depth_m;

// Soft, organic, wavy sunlit water caustics (NO Voronoi polygons / NO ice cracks!)
float organic_caustics(vec2 p, float t) {
	vec2 w1 = p * 0.62 + vec2(sin(p.y * 0.45 + t * 0.9) * 0.8, cos(p.x * 0.42 - t * 0.8) * 0.8);
	float a = sin(w1.x * 1.9 + t * 1.1) * cos(w1.y * 1.7 - t * 0.9);
	vec2 w2 = p * 0.95 - vec2(cos(p.y * 0.6 - t * 1.1) * 0.65, sin(p.x * 0.55 + t * 1.0) * 0.65);
	float b = sin(w2.x * 2.1 - t * 1.3 + a * 0.9) * cos(w2.y * 2.0 + t * 1.0);
	float c = (a + b) * 0.5;
	// Bright thin organic shimmer crests where waves interfere constructively
	float ribbon = 1.0 - abs(c);
	return pow(clamp(ribbon, 0.0, 1.0), 5.5);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Analytical depth stored in COLOR.r (0..1 -> 0..4.5m) works identically on Vulkan & OpenGL3!
	v_depth_m = COLOR.r * 4.5;
	// Gentle horizontal surface ripples (attenuated at shoreline)
	float damp = smoothstep(0.0, 0.6, v_depth_m);
	float wave = sin(world_pos.x * 0.9 + TIME * 2.3) * cos(world_pos.z * 0.8 - TIME * 1.9) * 0.025 * damp;
	VERTEX.y += wave;
}

void fragment() {
	// Natural intersection with carved basin: NO circular discard!
	float edge_fade = smoothstep(0.02, 0.30, v_depth_m);

	vec3 v = normalize(VIEW);
	// Subtle animated water surface normal ripples
	float nx = cos(world_pos.x * 1.7 + world_pos.z * 0.5 + TIME * 2.4) * 0.045;
	float nz = sin(world_pos.z * 1.6 - world_pos.x * 0.4 - TIME * 2.1) * 0.045;
	vec3 n = normalize(NORMAL + vec3(nx, 0.0, nz));
	NORMAL = n;

	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.2);

	// Depth-based tropical turquoise -> azure -> deep sapphire gradient
	float d_mid = smoothstep(0.15, 1.45, v_depth_m);
	float d_deep = smoothstep(1.10, 3.20, v_depth_m);
	vec3 water_col = mix(shallow_turquoise, mid_lagoon_cyan, d_mid);
	water_col = mix(water_col, deep_sapphire, d_deep);

	// Soft organic shimmering caustics strongest in sunlit turquoise shallows & mid-water
	float c_soft = organic_caustics(world_pos.xz, TIME);
	float c_fine = organic_caustics(world_pos.xz * 1.65 + vec2(3.7, -2.1), TIME * 1.25);
	float caust = clamp(c_soft * 0.72 + c_fine * 0.45, 0.0, 1.0) * (1.0 - d_deep * 0.55);
	water_col = mix(water_col, vec3(0.76, 0.99, 1.0), caust * 0.52);

	// Glossy sky reflection sheen at grazing angles
	water_col = mix(water_col, sky_reflect, fresnel * 0.42);

	// Delicate organic shoreline surf foam right where flat water laps the golden sand
	float wave_lap = sin(world_pos.x * 1.2 + world_pos.z * 1.1 + TIME * 2.2) * 0.06;
	float foam_band = (1.0 - smoothstep(0.03, 0.34 + wave_lap, v_depth_m)) * smoothstep(0.0, 0.04, v_depth_m);
	float foam_wisps = smoothstep(0.35, 0.85, sin(world_pos.x * 2.4 - world_pos.z * 2.1 + TIME * 1.6) * 0.5 + 0.5);
	float foam = foam_band * (0.45 + 0.55 * foam_wisps);
	water_col = mix(water_col, foam_color, clamp(foam * 0.78, 0.0, 0.85));

	ALBEDO = water_col;
	EMISSION = vec3(0.14, 0.65, 0.78) * caust * 0.14;
	ROUGHNESS = 0.08;
	METALLIC = 0.04;
	SPECULAR = 0.72;
	// Truly translucent shallows letting the golden sandy floor shine through!
	float base_alpha = edge_fade * mix(0.28, 0.88, smoothstep(0.12, 2.5, v_depth_m));
	ALPHA = clamp((max(base_alpha, foam * 0.70 * edge_fade) + fresnel * 0.12 * edge_fade), 0.0, 0.95);
}
