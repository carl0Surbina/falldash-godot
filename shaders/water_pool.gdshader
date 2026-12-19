shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec3 shallow_turquoise : source_color = vec3(0.12, 0.88, 0.84);
uniform vec3 mid_lagoon_cyan : source_color = vec3(0.04, 0.60, 0.86);
uniform vec3 deep_sapphire : source_color = vec3(0.02, 0.25, 0.60);
uniform vec3 sky_reflect : source_color = vec3(0.68, 0.93, 1.0);
uniform vec3 foam_color : source_color = vec3(0.95, 0.99, 1.0);

varying vec3 world_pos;
varying float v_depth_m;
varying float v_flow_dir;

float organic_caustics(vec2 p, float t) {
	vec2 w1 = p * 0.58 + vec2(sin(p.y * 0.45 + t * 0.9) * 0.8, cos(p.x * 0.42 - t * 0.8) * 0.8);
	float a = sin(w1.x * 1.9 + t * 1.1) * cos(w1.y * 1.7 - t * 0.9);
	vec2 w2 = p * 0.92 - vec2(cos(p.y * 0.6 - t * 1.1) * 0.65, sin(p.x * 0.55 + t * 1.0) * 0.65);
	float b = sin(w2.x * 2.1 - t * 1.3 + a * 0.9) * cos(w2.y * 2.0 + t * 1.0);
	float c = (a + b) * 0.5;
	float ribbon = 1.0 - abs(c);
	return pow(clamp(ribbon, 0.0, 1.0), 5.2);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_depth_m = COLOR.r * 4.5;
	v_flow_dir = (COLOR.g > 0.5) ? 1.0 : -1.0;
	float damp = smoothstep(0.0, 0.6, v_depth_m);
	float wave = sin(world_pos.x * 0.85 - v_flow_dir * TIME * 3.1) * cos(world_pos.z * 0.9 + TIME * 1.7) * 0.03 * damp;
	VERTEX.y += wave;
}

void fragment() {
	float edge_fade = smoothstep(0.02, 0.30, v_depth_m);
	vec3 v = normalize(VIEW);

	// Sideways river current advection along X!
	vec2 flow_p = world_pos.xz - vec2(v_flow_dir * TIME * 2.8, 0.0);

	float nx = cos(flow_p.x * 1.6 + flow_p.y * 0.5 + TIME * 1.6) * 0.048;
	float nz = sin(flow_p.y * 1.7 - flow_p.x * 0.35 - TIME * 1.4) * 0.045;
	vec3 n = normalize(NORMAL + vec3(nx, 0.0, nz));
	NORMAL = n;

	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.2);

	float d_mid = smoothstep(0.15, 1.35, v_depth_m);
	float d_deep = smoothstep(1.05, 3.00, v_depth_m);
	vec3 water_col = mix(shallow_turquoise, mid_lagoon_cyan, d_mid);
	water_col = mix(water_col, deep_sapphire, d_deep);

	// Flowing sunlit caustics + subtle longitudinal current streaks
	float c_soft = organic_caustics(flow_p, TIME);
	float c_fine = organic_caustics(flow_p * 1.6 + vec2(3.7, -2.1), TIME * 1.25);
	float caust = clamp(c_soft * 0.72 + c_fine * 0.45, 0.0, 1.0) * (1.0 - d_deep * 0.48);
	water_col = mix(water_col, vec3(0.78, 0.99, 1.0), caust * 0.54);

	float streak = pow(clamp(sin(flow_p.y * 1.45 + sin(flow_p.x * 0.22) * 1.6) * 0.5 + 0.5, 0.0, 1.0), 6.0);
	water_col = mix(water_col, foam_color, streak * 0.14 * smoothstep(0.3, 1.2, v_depth_m));

	water_col = mix(water_col, sky_reflect, fresnel * 0.42);

	// Delicate flowing shoreline surf foam along sandy riverbanks
	float wave_lap = sin(flow_p.x * 1.1 + world_pos.z * 1.1 + TIME * 1.8) * 0.06;
	float foam_band = (1.0 - smoothstep(0.03, 0.38 + wave_lap, v_depth_m)) * smoothstep(0.0, 0.04, v_depth_m);
	float foam_wisps = smoothstep(0.32, 0.84, sin(flow_p.x * 1.9 - world_pos.z * 2.0) * 0.5 + 0.5);
	float foam = foam_band * (0.48 + 0.52 * foam_wisps);
	water_col = mix(water_col, foam_color, clamp(foam * 0.80, 0.0, 0.88));

	ALBEDO = water_col;
	EMISSION = vec3(0.14, 0.65, 0.78) * caust * 0.14;
	ROUGHNESS = 0.08;
	METALLIC = 0.04;
	SPECULAR = 0.72;
	float base_alpha = edge_fade * mix(0.30, 0.88, smoothstep(0.12, 2.4, v_depth_m));
	ALPHA = clamp((max(base_alpha, foam * 0.72 * edge_fade) + fresnel * 0.12 * edge_fade), 0.0, 0.95);
}
