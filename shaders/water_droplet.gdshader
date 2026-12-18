shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform vec3 deep_aqua : source_color = vec3(0.01, 0.38, 0.84);
uniform vec3 core_tint : source_color = vec3(0.06, 0.68, 0.98);
uniform vec3 rim_color : source_color = vec3(0.84, 0.99, 1.0);
uniform float refract_strength : hint_range(0.0, 0.12) = 0.055;
uniform float wobble_amp : hint_range(0.0, 0.15) = 0.016;
uniform float boost_glow : hint_range(0.0, 1.5) = 0.0;

void vertex() {
	float w = sin(VERTEX.y * 5.5 + TIME * 9.0) * cos(VERTEX.x * 4.5 - TIME * 7.0);
	VERTEX += NORMAL * w * wobble_amp;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.2);

	// True screen-space refraction bending the hills & sky behind the droplet
	vec2 ref_uv = SCREEN_UV - n.xy * refract_strength * (0.45 + 0.55 * (1.0 - ndv));
	ref_uv = clamp(ref_uv, vec2(0.002), vec2(0.998));
	vec3 refracted = texture(SCREEN_TEXTURE, ref_uv).rgb;

	// Deep glossy Frutiger Aero water gradient (rich aqua bottom -> bright cyan top)
	vec3 liquid_tint = mix(deep_aqua, core_tint, clamp(n.y * 0.5 + 0.55, 0.0, 1.0));
	vec3 liquid = mix(refracted * vec3(0.42, 0.85, 1.05), liquid_tint, 0.58);
	vec3 col = mix(liquid, rim_color, clamp(fresnel * 0.92, 0.0, 0.95));

	// Crisp glossy sky highlight cap
	float glint = smoothstep(0.68, 0.96, dot(n, normalize(vec3(-0.3, 0.82, 0.48))));
	col += vec3(0.9, 0.99, 1.0) * glint * 0.55;

	ALBEDO = col;
	EMISSION = core_tint * (0.10 + boost_glow * 0.45) + rim_color * fresnel * (0.28 + boost_glow * 0.40);
	ROUGHNESS = 0.03;
	METALLIC = 0.06;
	SPECULAR = 0.96;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.02;
	ALPHA = clamp(0.80 + fresnel * 0.18, 0.0, 0.98);
}
