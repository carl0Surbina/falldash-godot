shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap, repeat_enable;

// Seamless BotW-style vibrant meadow green matched identically to 3D grass blade roots!
uniform vec3 sun_crest_lime : source_color = vec3(0.24, 0.74, 0.06);
uniform vec3 mid_lime : source_color = vec3(0.11, 0.58, 0.06);
uniform vec3 shade_emerald : source_color = vec3(0.05, 0.38, 0.08);

uniform vec3 dry_sand : source_color = vec3(0.84, 0.70, 0.42);
uniform vec3 wet_sand : source_color = vec3(0.58, 0.45, 0.24);

uniform vec3 cliff_light : source_color = vec3(0.74, 0.58, 0.38);
uniform vec3 cliff_dark : source_color = vec3(0.32, 0.22, 0.14);

varying vec3 world_pos;
varying vec3 world_nrm;
varying float v_rel_water;
varying float v_lagoon_mask;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_rel_water = COLOR.r * 10.0 - 5.0;
	v_lagoon_mask = COLOR.g;
}

void fragment() {
	vec3 nrm = normalize(world_nrm);
	vec2 uv_near = world_pos.xz * 0.14;
	vec2 uv_far = world_pos.xz * 0.03;

	vec3 tex_a = texture(grass_albedo, uv_near).rgb;
	vec3 tex_b = texture(grass_albedo, uv_far).rgb;
	float g_det = mix(0.84, 1.14, clamp(dot(mix(tex_a, tex_b, 0.4), vec3(0.333)) * 1.25, 0.0, 1.0));
	vec3 sun_d = normalize(vec3(-0.34, 0.65, -0.70));
	float sun_wrap = clamp(dot(nrm, sun_d) * 0.55 + 0.45, 0.0, 1.0);
	float h_fac = smoothstep(-14.0, 10.0, world_pos.y);

	// Subtle traveling BotW wind-sheen ripple across distant meadow ground too!
	float gust = sin(world_pos.x * 0.075 + world_pos.z * 0.095 - TIME * 2.4) * 0.5 + 0.5;
	vec3 grass_col = mix(shade_emerald, mid_lime, smoothstep(0.14, 0.70, sun_wrap));
	grass_col = mix(grass_col, sun_crest_lime, smoothstep(0.36, 0.94, h_fac * 0.50 + sun_wrap * 0.50) * 0.80);
	grass_col += vec3(0.06, 0.10, 0.01) * (gust * gust);
	grass_col = clamp(grass_col * g_det, vec3(0.03, 0.24, 0.04), vec3(0.40, 0.84, 0.11));
	vec3 grass_nrm = texture(grass_normal, uv_near).rgb;

	float sand_grain = noise2d(world_pos.xz * 2.8) * 0.6 + noise2d(world_pos.xz * 8.5) * 0.4;
	float wet_fac = 1.0 - smoothstep(0.05, 0.55, v_rel_water);
	vec3 sand_col = mix(dry_sand, wet_sand, wet_fac) * mix(0.90, 1.10, sand_grain);

	vec2 cliff_uv = vec2((world_pos.x + world_pos.z) * 0.16, world_pos.y * 0.24);
	vec3 rk_tex = texture(rock_albedo, cliff_uv).rgb;
	vec3 rk_nrm = texture(rock_normal, cliff_uv).rgb;
	float strata = sin(world_pos.y * 3.8 + noise2d(world_pos.xz * 0.45) * 3.2) * 0.5 + 0.5;
	float crag = noise2d(cliff_uv * 3.6);
	vec3 cliff_col = mix(cliff_dark, cliff_light, clamp(strata * 0.55 + crag * 0.45, 0.0, 1.0));
	cliff_col *= mix(0.75, 1.25, dot(rk_tex, vec3(0.333)));

	float sand_height_mask = 1.0 - smoothstep(0.95, 1.65, v_rel_water);
	float sand_mask = clamp(v_lagoon_mask * sand_height_mask, 0.0, 1.0);

	float cliff_mask = 1.0 - smoothstep(0.72, 0.88, nrm.y);
	float underwater_soft = smoothstep(-0.35, 0.15, v_rel_water);
	cliff_mask = clamp(cliff_mask * mix(0.55, 1.0, underwater_soft), 0.0, 1.0);

	vec3 col = mix(grass_col, sand_col, sand_mask);
	col = mix(col, cliff_col, cliff_mask);

	vec3 final_nrm = mix(grass_nrm, vec3(0.5, 0.5, 1.0), sand_mask * 0.7);
	final_nrm = mix(final_nrm, rk_nrm, cliff_mask);

	ALBEDO = col;
	NORMAL_MAP = final_nrm;
	NORMAL_MAP_DEPTH = mix(0.55, 1.15, cliff_mask);
	ROUGHNESS = mix(mix(0.78, 0.88, sand_mask), 0.92, cliff_mask);
	SPECULAR = mix(0.18, 0.12, cliff_mask);
	METALLIC = 0.0;
}
