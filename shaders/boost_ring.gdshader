shader_type spatial;
render_mode blend_mix, cull_back, specular_schlick_ggx;

uniform vec3 ring_color : source_color = vec3(0.18, 0.94, 1.0);
uniform vec3 rim_color : source_color = vec3(0.88, 1.0, 1.0);

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.0);
	float pulse = 0.85 + 0.15 * sin(TIME * 4.5 + UV.x * 12.566);

	ALBEDO = mix(ring_color, rim_color, fresnel * 0.75);
	EMISSION = (ring_color * 0.85 + rim_color * fresnel * 1.1) * pulse;
	ROUGHNESS = 0.08;
	METALLIC = 0.15;
	CLEARCOAT = 1.0;
	ALPHA = clamp(0.74 + fresnel * 0.24, 0.0, 0.98);
}
