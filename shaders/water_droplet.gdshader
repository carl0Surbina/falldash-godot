shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform float wobble_amp : hint_range(0.0, 0.25) = 0.075;
uniform float wobble_speed : hint_range(0.5, 12.0) = 4.2;
uniform float ground_flat : hint_range(0.0, 1.0) = 0.0;
uniform float slosh_x : hint_range(-1.0, 1.0) = 0.0;

void vertex() {
	float t = TIME * wobble_speed;
	// Smooth damping at exact nose/tip poles so silhouette stays silky
	float tip_damp = smoothstep(2.40, 1.30, VERTEX.y) * smoothstep(-1.00, -0.52, VERTEX.y);

	// Juicy multi-frequency suspended-water surface ripples
	float w1 = sin(VERTEX.x * 3.6 + t * 1.25) * cos(VERTEX.y * 3.2 - t * 1.05);
	float w2 = sin(VERTEX.z * 4.4 - t * 1.75) * cos(VERTEX.x * 2.9 + t * 1.35);
	float w3 = cos((VERTEX.y - VERTEX.z) * 5.2 + t * 2.35);
	float disp = (w1 * 0.48 + w2 * 0.34 + w3 * 0.18) * wobble_amp * (0.85 + clamp(VERTEX.y * 0.30, 0.0, 0.45)) * tip_damp;

	// Subtle lateral liquid slosh when steering hard
	VERTEX.x += slosh_x * (0.12 + clamp(VERTEX.y * 0.14, 0.0, 0.22)) * tip_damp;

	// Subtle flat-bottomed belly compression when gliding along the meadow
	if (ground_flat > 0.01 && VERTEX.z < -0.15) {
		float belly = smoothstep(-0.15, -0.92, VERTEX.z) * ground_flat;
		VERTEX.z += belly * 0.22;
		VERTEX.x *= (1.0 + belly * 0.12);
	}

	VERTEX += NORMAL * disp;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.35);

	vec3 core_tint = vec3(0.46, 0.93, 1.0);
	vec3 rim_color = vec3(0.14, 0.84, 1.0);
	vec3 col = mix(core_tint, rim_color, fresnel);

	// Crisp curved glossy highlight off-center so the goldfish stays 100% crisp inside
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

	EMISSION = rim_color * fresnel * 0.54 + vec3(1.0) * (spec1 * 1.15 + spec2 * 0.35);
	ALPHA = clamp(0.13 + fresnel * 0.72 + spec1 * 0.65, 0.13, 0.92);
}
