shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform float wobble_amp : hint_range(0.0, 0.25) = 0.048;
uniform float wobble_speed : hint_range(0.5, 10.0) = 3.4;

varying vec3 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
	float t = TIME * wobble_speed;
	// Multi-frequency organic liquid surface wobble (stronger along sides & tail)
	float w1 = sin(VERTEX.x * 4.2 + t * 1.15) * cos(VERTEX.y * 3.8 - t * 0.95);
	float w2 = sin(VERTEX.z * 5.0 - t * 1.55) * cos(VERTEX.x * 3.1 + t * 1.25);
	float w3 = cos((VERTEX.y + VERTEX.z) * 6.2 + t * 2.05);
	float tip_damp = smoothstep(2.35, 1.35, VERTEX.y) * smoothstep(-0.98, -0.55, VERTEX.y);
	float tail_boost = (0.75 + clamp(VERTEX.y * 0.35, 0.0, 0.55)) * tip_damp;
	float disp = (w1 * 0.50 + w2 * 0.35 + w3 * 0.15) * wobble_amp * tail_boost;
	VERTEX += NORMAL * disp;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.5);

	// Crisp glowing aqua-cerulean glass rim, crystal-clear center
	vec3 core_tint = vec3(0.45, 0.92, 1.0);
	vec3 rim_color = vec3(0.14, 0.84, 1.0);
	vec3 col = mix(core_tint, rim_color, fresnel);

	// Tight, crisp curved Vista-style glossy specular highlight positioned on upper-left rim
	// so it NEVER washes out the orange goldfish in the center!
	vec3 l1 = normalize(vec3(-0.58, 0.76, 0.38));
	vec3 h1 = normalize(l1 + v);
	float spec1 = pow(max(dot(n, h1), 0.0), 140.0);
	// Subtle secondary bottom-right caustic rim glint
	vec3 l2 = normalize(vec3(0.52, -0.45, 0.55));
	vec3 h2 = normalize(l2 + v);
	float spec2 = pow(max(dot(n, h2), 0.0), 64.0) * 0.35;

	ALBEDO = col;
	ROUGHNESS = 0.03;
	METALLIC = 0.02;
	SPECULAR = 0.95;

	// Emission only on thin Fresnel rim + tight specular crescent
	EMISSION = rim_color * fresnel * 0.58 + vec3(1.0) * (spec1 * 1.15 + spec2 * 0.35);

	// Truly crystal-clear center (~0.13) so the goldfish is 100% sharp, vivid ~0.82 at rim
	ALPHA = clamp(0.12 + fresnel * 0.72 + spec1 * 0.65, 0.12, 0.92);
}
