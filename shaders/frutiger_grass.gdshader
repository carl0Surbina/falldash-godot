shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;

// Rich painterly BotW / Frutiger Aero sunlit meadow palette
uniform vec3 sun_crest_gold : source_color = vec3(0.46, 0.76, 0.14);
uniform vec3 mid_emerald : source_color = vec3(0.18, 0.56, 0.14);
uniform vec3 deep_teal_shade : source_color = vec3(0.07, 0.34, 0.16);

uniform vec3 dry_sand : source_color = vec3(0.86, 0.74, 0.48);
uniform vec3 wet_sand : source_color = vec3(0.60, 0.48, 0.28);

uniform vec3 cliff_light : source_color = vec3(0.66, 0.56, 0.44);
uniform vec3 cliff_dark : source_color = vec3(0.32, 0.26, 0.20);

varying vec3 world_pos;
varying vec3 world_norm;
varying float v_rel_water;
varying float v_lagoon_mask;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_rel_water = COLOR.r * 10.0 - 5.0;
	v_lagoon_mask = COLOR.g;
}

void fragment() {
	vec2 uv_g = world_pos.xz * 0.075;
	vec2 uv_r = world_pos.xz * 0.11;

	vec3 g_tex = texture(grass_albedo, uv_g).rgb;
	vec3 g_nrm = texture(grass_normal, uv_g).rgb;
	vec3 r_tex = texture(rock_albedo, uv_r).rgb;
	vec3 r_nrm = texture(rock_normal, uv_r).rgb;

	// Large-scale rolling sunlit macro-variation across hills (warm golden crests + cool emerald valleys)
	float macro_a = sin(world_pos.x * 0.022 + world_pos.z * 0.017) * 0.5 + 0.5;
	float macro_b = cos(world_pos.x * 0.011 - world_pos.z * 0.024) * 0.5 + 0.5;
	float macro = macro_a * 0.6 + macro_b * 0.4;
	float detail = clamp((g_tex.g - 0.5) * 0.34, -0.10, 0.10);

	// Sun-facing hillside slope shading
	vec3 sun_d = normalize(vec3(-0.34, 0.62, -0.71));
	float sun_face = clamp(dot(world_norm, sun_d) * 0.5 + 0.5, 0.0, 1.0);

	vec3 meadow = mix(deep_teal_shade, mid_emerald, smoothstep(0.18, 0.68, sun_face * 0.72 + macro * 0.28));
	meadow = mix(meadow, sun_crest_gold, smoothstep(0.55, 0.94, sun_face * 0.55 + macro * 0.45) * 0.72);
	meadow *= (0.94 + detail);

	// Tri-zone lagoon blend: golden sandy beach & warm sandstone rocky cliffs
	float beach_zone = v_lagoon_mask * (1.0 - smoothstep(0.70, 2.05, v_rel_water));
	float wet_mask = 1.0 - smoothstep(-0.35, 0.45, v_rel_water);
	vec3 sand_col = mix(dry_sand, wet_sand, wet_mask) * (0.90 + 0.16 * r_tex.r);

	float slope_steep = 1.0 - clamp(world_norm.y, 0.0, 1.0);
	float cliff_mask = smoothstep(0.16, 0.36, slope_steep);
	float strata = sin(world_pos.y * 2.1 + world_pos.x * 0.28) * 0.5 + 0.5;
	vec3 cliff_col = mix(cliff_dark, cliff_light, strata * 0.65 + r_tex.r * 0.35);

	vec3 col = mix(meadow, sand_col, clamp(beach_zone, 0.0, 1.0));
	col = mix(col, cliff_col, cliff_mask);

	ALBEDO = col;
	ROUGHNESS = mix(mix(0.78, 0.86, beach_zone), 0.90, cliff_mask);
	SPECULAR = mix(0.14, 0.06, cliff_mask);
	NORMAL_MAP = mix(g_nrm, r_nrm, max(cliff_mask, beach_zone * 0.5));
	NORMAL_MAP_DEPTH = mix(0.45, 1.05, cliff_mask);
}
