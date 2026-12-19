shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform float wobble_amp : hint_range(0.0, 0.25) = 0.075;
uniform float wobble_speed : hint_range(0.5, 12.0) = 4.2;
uniform float ground_flat : hint_range(0.0, 1.0) = 0.0;
uniform float slosh_x : hint_range(-1.0, 1.0) = 0.0;
uniform float alignment_score : hint_range(-1.0, 1.0) = 0.0;
uniform float airborne_01 : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	float t = TIME * wobble_speed;
	float bad_01 = clamp(-alignment_score, 0.0, 1.0) * airborne_01;
	float perf_01 = clamp(alignment_score, 0.0, 1.0) * airborne_01;

	// Juicy multi-frequency suspended-water surface ripples around smooth round bubble
	float w1 = sin(VERTEX.x * 3.8 + t * 1.25) * cos(VERTEX.y * 3.4 - t * 1.05);
	float w2 = sin(VERTEX.z * 4.2 - t * 1.75) * cos(VERTEX.x * 3.1 + t * 1.35);
	float w3 = cos((VERTEX.y - VERTEX.z) * 4.8 + t * 2.25);
	float jitter = sin(TIME * 26.0 + VERTEX.y * 7.5 + VERTEX.x * 5.0) * bad_01 * 0.055;
	float disp = (w1 * 0.48 + w2 * 0.34 + w3 * 0.18) * (wobble_amp * (1.0 - perf_01 * 0.38) + bad_01 * 0.045) + jitter;

	// Sleek aerodynamic teardrop taper when lined up for a PERFECT downslope dive!
	if (perf_01 > 0.01) {
		float rear = clamp(-VERTEX.z * 0.5 + 0.5, 0.0, 1.0);
		float taper = mix(1.0, 0.78, rear * perf_01);
		VERTEX.x *= taper;
		VERTEX.y *= mix(1.0, 0.84, rear * perf_01);
		VERTEX.z *= (1.0 + perf_01 * 0.24);
	}
	// Slight uneasy flattening wobble when headed for a BAD flat/upslope slam
	if (bad_01 > 0.01) {
		VERTEX.y *= (1.0 - bad_01 * 0.14);
		VERTEX.x *= (1.0 + bad_01 * 0.10);
	}

	// Subtle lateral liquid slosh when steering hard
	VERTEX.x += slosh_x * 0.13 * (0.55 + 0.45 * clamp(VERTEX.y + 0.5, 0.0, 1.0));

	// Subtle flat-bottomed belly compression when gliding along the meadow
	if (ground_flat > 0.01 && VERTEX.y < -0.25) {
		float belly = smoothstep(-0.25, -0.98, VERTEX.y) * ground_flat;
		VERTEX.y += belly * 0.20;
		VERTEX.x *= (1.0 + belly * 0.11);
		VERTEX.z *= (1.0 + belly * 0.11);
	}

	VERTEX += NORMAL * disp;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.35);

	float perf_01 = clamp(alignment_score, 0.0, 1.0) * airborne_01;
	float bad_01 = clamp(-alignment_score, 0.0, 1.0) * airborne_01;

	vec3 core_tint = vec3(0.46, 0.94, 1.0);
	vec3 rim_color = vec3(0.16, 0.86, 1.0);
	// Shift rim highlight to radiant aqua-gold on PERFECT alignment, warm amber-orange on BAD angle!
	vec3 perf_rim = vec3(1.0, 0.90, 0.36);
	vec3 bad_rim = vec3(1.0, 0.44, 0.14);
	rim_color = mix(rim_color, perf_rim, perf_01 * 0.88);
	rim_color = mix(rim_color, bad_rim, bad_01 * 0.85);
	core_tint = mix(core_tint, vec3(0.76, 1.0, 0.78), perf_01 * 0.45);
	core_tint = mix(core_tint, vec3(1.0, 0.74, 0.56), bad_01 * 0.38);
	vec3 col = mix(core_tint, rim_color, fresnel);

	// Crisp curved glossy highlight off-center so the goldfish stays 100% crystal clear inside
	vec3 l1 = normalize(vec3(-0.56, 0.78, 0.36));
	vec3 h1 = normalize(l1 + v);
	float spec1 = pow(max(dot(n, h1), 0.0), 120.0);
	vec3 l2 = normalize(vec3(0.50, -0.45, 0.56));
	vec3 h2 = normalize(l2 + v);
	float spec2 = pow(max(dot(n, h2), 0.0), 56.0) * 0.36;

	ALBEDO = col;
	ROUGHNESS = 0.03;
	METALLIC = 0.02;
	SPECULAR = 0.95;

	float em_boost = 0.54 + perf_01 * 0.65 + bad_01 * 0.42;
	EMISSION = rim_color * fresnel * em_boost + vec3(1.0) * (spec1 * 1.18 + spec2 * 0.38);
	ALPHA = clamp(0.12 + fresnel * (0.72 + perf_01 * 0.14) + spec1 * 0.65, 0.12, 0.94);
}
