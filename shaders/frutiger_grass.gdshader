shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;

// Biome A (natural painterly Ghibli / Breath of the Wild meadow greens — zero acid neon!)
uniform vec3 sun_crest_gold : source_color = vec3(0.42, 0.68, 0.24);
uniform vec3 mid_emerald : source_color = vec3(0.24, 0.54, 0.20);
uniform vec3 deep_teal_shade : source_color = vec3(0.14, 0.38, 0.19);
uniform vec3 wind_band_color : source_color = vec3(0.76, 0.93, 0.58);
uniform vec3 dry_sand : source_color = vec3(0.78, 0.69, 0.50);
uniform vec3 wet_sand : source_color = vec3(0.56, 0.47, 0.32);

// Biome B (next ahead of player for seamless spatial transition!)
uniform vec3 next_sun_crest : source_color = vec3(0.36, 0.68, 0.30);
uniform vec3 next_mid_emerald : source_color = vec3(0.16, 0.54, 0.32);
uniform vec3 next_deep_shade : source_color = vec3(0.08, 0.36, 0.28);
uniform vec3 next_wind_band_color : source_color = vec3(0.74, 0.95, 0.90);
uniform vec3 next_dry_sand : source_color = vec3(0.80, 0.74, 0.58);
uniform vec3 next_wet_sand : source_color = vec3(0.56, 0.49, 0.35);

uniform float trans_d_start = 1670.0;
uniform float trans_d_end = 1930.0;

uniform vec3 cliff_light : source_color = vec3(0.62, 0.55, 0.46);
uniform vec3 cliff_dark : source_color = vec3(0.34, 0.29, 0.23);

varying vec3 world_pos;
varying vec3 world_norm;
varying float v_rel_water;
varying float v_lagoon_mask;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
	           mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

// WIDE, LOW-FREQUENCY silky rolling wind-wave band (EXACT SAME math as grass_blade.gdshader!)
float wind_band_wave(vec2 xz, float t) {
	float diag = xz.x * 0.022 + xz.y * 0.032 - t * 1.15;
	float warp = sin(xz.x * 0.011 - xz.y * 0.015 + t * 0.32) * 1.35;
	float w = sin(diag + warp) * 0.5 + 0.5;
	return smoothstep(0.36, 0.94, w);
}

// EXACT SAME meadow ground color function used by grass_blade.gdshader for invisible BotW roots!
vec3 compute_meadow_color(vec3 wpos, vec3 wnorm, float bt) {
	vec3 c_crest = mix(sun_crest_gold, next_sun_crest, bt);
	vec3 c_mid = mix(mid_emerald, next_mid_emerald, bt);
	vec3 c_deep = mix(deep_teal_shade, next_deep_shade, bt);
	vec3 c_wind = mix(wind_band_color, next_wind_band_color, bt);

	float macro1 = sin(wpos.x * 0.024 + wpos.z * 0.018) * 0.5 + 0.5;
	float macro2 = cos(wpos.x * 0.013 - wpos.z * 0.026 + 1.1) * 0.5 + 0.5;
	float macro = clamp(macro1 * 0.60 + macro2 * 0.40, 0.0, 1.0);
	float sun_facing = clamp(dot(normalize(wnorm), normalize(vec3(-0.38, 0.82, 0.42))) * 0.5 + 0.5, 0.0, 1.0);

	vec3 col = mix(c_deep, c_mid, smoothstep(0.16, 0.76, sun_facing));
	col = mix(col, c_crest, smoothstep(0.34, 0.92, macro * 0.52 + sun_facing * 0.48));

	float wband = wind_band_wave(wpos.xz, TIME);
	col = mix(col, c_wind, wband * 0.34);
	return col;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_rel_water = COLOR.r * 10.0 - 5.0;
	v_lagoon_mask = COLOR.g;
}

void fragment() {
	float d = -world_pos.z;
	float bt = smoothstep(trans_d_start, trans_d_end, d);

	vec3 c_dsand = mix(dry_sand, next_dry_sand, bt);
	vec3 c_wsand = mix(wet_sand, next_wet_sand, bt);

	// Soft painterly BotW ground color (deliberately gentle micro-grain so blades dissolve invisibly!)
	vec3 grass_col = compute_meadow_color(world_pos, world_norm, bt);
	float soft_grain = vnoise(world_pos.xz * 0.65) * 0.5 + vnoise(world_pos.xz * 2.1) * 0.5;
	grass_col *= mix(0.95, 1.05, soft_grain);

	// Sandy shoreline & riverbed around rivers
	float sand_zone = v_lagoon_mask * (1.0 - smoothstep(0.85, 2.55, v_rel_water));
	float wet_f = 1.0 - smoothstep(-0.35, 0.55, v_rel_water);
	vec3 sand_col = mix(c_dsand, c_wsand, wet_f);
	sand_col *= mix(0.93, 1.06, vnoise(world_pos.xz * 1.4));

	// Steep cliff rock blend
	vec2 uv_r = world_pos.xz * 0.11;
	vec3 r_tex = texture(rock_albedo, uv_r).rgb;
	vec3 r_nrm = texture(rock_normal, uv_r).rgb;
	float slope_rock = 1.0 - smoothstep(0.56, 0.74, world_norm.y);
	vec3 rock_col = mix(cliff_dark, cliff_light, clamp(dot(r_tex, vec3(0.333)) * 1.25, 0.0, 1.0));

	vec3 col = mix(grass_col, sand_col, clamp(sand_zone, 0.0, 1.0));
	col = mix(col, rock_col, clamp(slope_rock * 0.85, 0.0, 1.0));

	ALBEDO = col;
	vec3 g_nrm = texture(grass_normal, world_pos.xz * 0.085).rgb;
	NORMAL_MAP = mix(g_nrm, r_nrm, clamp(slope_rock, 0.0, 1.0));
	NORMAL_MAP_DEPTH = mix(0.18, 0.62, clamp(slope_rock, 0.0, 1.0));
	ROUGHNESS = mix(0.84, 0.36, clamp(wet_f * sand_zone, 0.0, 1.0));
	SPECULAR = mix(0.12, 0.50, clamp(wet_f * sand_zone, 0.0, 1.0));
}
