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
uniform vec3 dry_sand : source_color = vec3(0.76, 0.64, 0.42);
uniform vec3 wet_sand : source_color = vec3(0.56, 0.46, 0.28);

// Biome B (next ahead of player for seamless spatial transition!)
uniform vec3 next_sun_crest : source_color = vec3(0.44, 0.82, 0.26);
uniform vec3 next_mid_emerald : source_color = vec3(0.12, 0.62, 0.32);
uniform vec3 next_deep_shade : source_color = vec3(0.04, 0.38, 0.28);
uniform vec3 next_dry_sand : source_color = vec3(0.78, 0.71, 0.54);
uniform vec3 next_wet_sand : source_color = vec3(0.56, 0.49, 0.34);

uniform float trans_d_start = 1670.0;
uniform float trans_d_end = 1930.0;

uniform vec3 cliff_light : source_color = vec3(0.66, 0.56, 0.44);
uniform vec3 cliff_dark : source_color = vec3(0.32, 0.26, 0.20);

varying vec3 world_pos;
varying vec3 world_norm;
varying float v_rel_water;
varying float v_lagoon_mask;

// Smooth lightweight value noise for rich procedural turf grain & clover/soil mottling (GLES3 safe!)
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_rel_water = COLOR.r * 10.0 - 5.0;
	v_lagoon_mask = COLOR.g;
}

void fragment() {
	vec2 uv_g = world_pos.xz * 0.085;
	vec2 uv_r = world_pos.xz * 0.11;

	vec3 g_tex = texture(grass_albedo, uv_g).rgb;
	vec3 g_nrm = texture(grass_normal, uv_g).rgb;
	vec3 r_tex = texture(rock_albedo, uv_r).rgb;
	vec3 r_nrm = texture(rock_normal, uv_r).rgb;

	float d = -world_pos.z;
	float bt = smoothstep(trans_d_start, trans_d_end, d);

	vec3 c_crest = mix(sun_crest_gold, next_sun_crest, bt);
	vec3 c_mid = mix(mid_emerald, next_mid_emerald, bt);
	vec3 c_deep = mix(deep_teal_shade, next_deep_shade, bt);
	vec3 c_dsand = mix(dry_sand, next_dry_sand, bt);
	vec3 c_wsand = mix(wet_sand, next_wet_sand, bt);

	// 1. Large rolling macro-variation across hills
	float macro1 = sin(world_pos.x * 0.028 + world_pos.z * 0.021) * 0.5 + 0.5;
	float macro2 = cos(world_pos.x * 0.015 - world_pos.z * 0.032 + 1.1) * 0.5 + 0.5;
	float macro = clamp(macro1 * 0.62 + macro2 * 0.38, 0.0, 1.0);
	float sun_facing = clamp(dot(world_norm, normalize(vec3(-0.42, 0.78, 0.45))) * 0.5 + 0.5, 0.0, 1.0);

	// 2. Layered procedural turf grain: medium clover patches + fine grass-blade micro-noise + tiny wildflower flecks!
	float clover_patch = vnoise(world_pos.xz * 0.24);
	float turf_grain = vnoise(world_pos.xz * 1.65) * 0.6 + vnoise(world_pos.xz * 4.2) * 0.4;
	float soil_mottle = smoothstep(0.72, 0.94, vnoise(world_pos.xz * 0.14 + vec2(7.3, -4.1)));
	float flower_dot = smoothstep(0.92, 0.985, vnoise(world_pos.xz * 2.9 + vec2(-3.1, 5.4)));

	vec3 grass_col = mix(c_deep, c_mid, smoothstep(0.18, 0.72, sun_facing));
	grass_col = mix(grass_col, c_crest, smoothstep(0.38, 0.90, macro * 0.55 + sun_facing * 0.40 + clover_patch * 0.15));
	// Rich micro-blade grain & soft warm soil mottling
	float g_luma = dot(g_tex, vec3(0.333));
	grass_col *= (0.78 + g_luma * 0.22 + turf_grain * 0.20);
	grass_col = mix(grass_col, c_deep * 0.88 + vec3(0.06, 0.05, 0.02), soil_mottle * 0.22);
	// Subtle sunlit daisy/buttercup wildflower flecks on meadow crests
	vec3 flower_col = mix(vec3(0.98, 0.96, 0.78), vec3(0.98, 0.88, 0.36), step(0.5, clover_patch));
	grass_col = mix(grass_col, flower_col, flower_dot * 0.38 * smoothstep(0.45, 0.85, sun_facing));

	// Gentle cliff/slope tint only on genuinely steep areas
	float slope = 1.0 - clamp(world_norm.y, 0.0, 1.0);
	float cliff_mask = smoothstep(0.38, 0.64, slope);
	float r_luma = dot(r_tex, vec3(0.333));
	vec3 cliff_col = mix(cliff_dark, cliff_light, clamp(r_luma * 1.15, 0.0, 1.0));

	// Golden sandy riverbanks & smooth underwater sandy floor
	float under_and_shore = (1.0 - smoothstep(0.45, 2.25, v_rel_water)) * smoothstep(0.04, 0.32, v_lagoon_mask);
	float wet_mix = 1.0 - smoothstep(-0.30, 0.45, v_rel_water);
	vec3 sand_col = mix(c_dsand, c_wsand, wet_mix);
	sand_col *= (0.91 + turf_grain * 0.14);

	vec3 col = mix(grass_col, cliff_col, cliff_mask * 0.85);
	col = mix(col, sand_col, under_and_shore * (1.0 - cliff_mask * 0.45));

	ALBEDO = col;
	NORMAL_MAP = mix(g_nrm, r_nrm, cliff_mask);
	NORMAL_MAP_DEPTH = mix(0.38, 0.55, cliff_mask) * (1.0 - under_and_shore * 0.65);
	ROUGHNESS = mix(0.70 + (1.0 - turf_grain) * 0.18, 0.52, wet_mix * under_and_shore);
	SPECULAR = mix(0.18 + turf_grain * 0.08, 0.44, wet_mix * under_and_shore);
}
