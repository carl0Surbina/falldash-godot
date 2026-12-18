shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.06, 0.68, 0.90);
uniform vec3 deep_color : source_color = vec3(0.0, 0.36, 0.78);
uniform vec3 foam_color : source_color = vec3(0.86, 0.99, 1.0);

varying vec3 world_pos;

float caustic_pattern(vec2 p, float t) {
	vec2 p1 = p * 0.85 + vec2(t * 0.42, -t * 0.28);
	vec2 p2 = p * 1.15 - vec2(t * 0.31, t * 0.37);
	float w1 = sin(p1.x * 2.1 + sin(p1.y * 1.7 + t)) * cos(p1.y * 2.3 + cos(p1.x * 1.9 - t));
	float w2 = sin(p2.x * 2.5 - cos(p2.y * 2.0 + t * 1.2)) * cos(p2.y * 2.2 + sin(p2.x * 1.6));
	float c = abs(w1 + w2) * 0.5;
	return pow(1.0 - clamp(c, 0.0, 1.0), 4.5);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ripple = sin(world_pos.x * 0.8 + TIME * 2.6) * cos(world_pos.z * 0.7 - TIME * 2.2) * 0.03;
	VERTEX.y += ripple;
}

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	float dist = length(centered);
	if (dist > 1.0) {
		discard;
	}

	float shore_fade = 1.0 - smoothstep(0.68, 1.0, dist);
	float depth_fac = 1.0 - smoothstep(0.0, 0.86, dist);

	float caust = caustic_pattern(world_pos.xz, TIME);
	float sparkle = caustic_pattern(world_pos.xz * 2.1 + vec2(4.2, 1.9), TIME * 1.4);

	float foam = smoothstep(0.74, 0.89, dist) * (1.0 - smoothstep(0.89, 0.99, dist));
	foam *= 0.55 + 0.45 * sin(atan(centered.y, centered.x) * 14.0 + TIME * 2.5);

	vec3 base_col = mix(shallow_color, deep_color, depth_fac * 0.78);
	base_col += vec3(0.32, 0.92, 1.0) * (caust * 0.28 + sparkle * 0.16);
	base_col = mix(base_col, foam_color, clamp(foam * 0.55, 0.0, 0.65));

	float nx = cos(world_pos.x * 1.4 + TIME * 2.8) * 0.08;
	float nz = sin(world_pos.z * 1.4 - TIME * 2.4) * 0.08;
	NORMAL = normalize(NORMAL + vec3(nx, 0.0, nz));

	ALBEDO = base_col;
	EMISSION = vec3(0.04, 0.30, 0.52) * (0.12 + caust * 0.28);
	ROUGHNESS = 0.06;
	METALLIC = 0.04;
	SPECULAR = 0.92;
	ALPHA = shore_fade * mix(0.78, 0.92, depth_fac);
}
