shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;

// Biome A (current)
uniform vec3 sun_crest_gold : source_color = vec3(0.46, 0.76, 0.14);
uniform vec3 mid_emerald : source_color = vec3(0.18, 0.56, 0.14);
uniform vec3 deep_teal_shade : source_color = vec3(0.07, 0.34, 0.16);
uniform vec3 dry_sand : source_color = vec3(0.88, 0.76, 0.50);
uniform vec3 wet_sand : source_color = vec3(0.62, 0.50, 0.30);

// Biome B (next ahead of player for seamless spatial transition!)
uniform vec3 next_sun_crest : source_color = vec3(0.44, 0.82, 0.26);
uniform vec3 next_mid_emerald : source_color = vec3(0.12, 0.62, 0.32);
uniform vec3 next_deep_shade : source_color = vec3(0.04, 0.38, 0.28);
uniform vec3 next_dry_sand : source_color = vec3(0.96, 0.89, 0.70);
uniform vec3 next_wet_sand : source_color = vec3(0.74, 0.66, 0.48);

// Transition band in forward distance d = -world_pos.z
uniform float trans_d_start = 1670.0;
uniform float trans_d_end = 1930.0;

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

	// Smooth spatial biome blend as distance d = -world_pos.z crosses the milestone transition band
	float d = -world_pos.z;
	float bt = smoothstep(trans_d_start, trans_d_end, d);

	vec3 c_crest = mix(sun_crest_gold, next_sun_crest, bt);
	vec3 c_mid = mix(mid_emerald, next_mid_emerald, bt);
	vec3 c_deep = mix(deep_teal_shade, next_deep_shade, bt);
	vec3 c_dsand = mix(dry_sand, next_dry_sand, bt);
	vec3 c_wsand = mix(wet_sand, next_wet_sand, bt);

	// Painterly sunlit BotW / Frutiger Aero meadow macro-variation
	float macro1 = sin(world_pos.x * 0.028 + world_pos.z * 0.021) * 0.5 + 0.5;
	float macro2 = cos(world_pos.x * 0.015 - world_pos.z * 0.032 + 1.1) * 0.5 + 0.5;
	float macro = clamp(macro1 * 0.62 + macro2 * 0.38, 0.0, 1.0);
	float sun_facing = clamp(dot(world_norm, normalize(vec3(-0.42, 0.78, 0.45))) * 0.5 + 0.5, 0.0, 1.0);

	vec3 grass_col = mix(c_deep, c_mid, smoothstep(0.18, 0.72, sun_facing));
	grass_col = mix(grass_col, c_crest, smoothstep(0.42, 0.92, macro * 0.6 + sun_facing * 0.45));
	float g_luma = dot(g_tex, vec3(0.333));
	grass_col *= (0.86 + g_luma * 0.28);

	// Gentle cliff/slope tint only on genuinely steep areas
	float slope = 1.0 - clamp(world_norm.y, 0.0, 1.0);
	float cliff_mask = smoothstep(0.36, 0.62, slope);
	float r_luma = dot(r_tex, vec3(0.333));
	vec3 cliff_col = mix(cliff_dark, cliff_light, clamp(r_luma * 1.15, 0.0, 1.0));

	// Golden sandy beach & smooth underwater sandy floor
	float under_and_shore = (1.0 - smoothstep(0.45, 2.25, v_rel_water)) * smoothstep(0.05, 0.35, v_lagoon_mask);
	float wet_mix = 1.0 - smoothstep(-0.30, 0.45, v_rel_water);
	vec3 sand_col = mix(c_dsand, c_wsand, wet_mix);
	sand_col *= (0.94 + sin(world_pos.x * 1.8 + world_pos.z * 1.5) * 0.04);

	vec3 col = mix(grass_col, cliff_col, cliff_mask * 0.85);
	col = mix(col, sand_col, under_and_shore * (1.0 - cliff_mask * 0.45));

	ALBEDO = col;
	NORMAL_MAP = mix(g_nrm, r_nrm, cliff_mask);
	NORMAL_MAP_DEPTH = mix(0.28, 0.55, cliff_mask) * (1.0 - under_and_shore * 0.65);
	ROUGHNESS = mix(0.84, 0.55, wet_mix * under_and_shore);
	SPECULAR = mix(0.16, 0.42, wet_mix * under_and_shore);
}
