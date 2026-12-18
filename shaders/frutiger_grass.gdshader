shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 crest_green : source_color = vec3(0.24, 0.68, 0.18);
uniform vec3 mid_green : source_color = vec3(0.09, 0.56, 0.25);
uniform vec3 valley_green : source_color = vec3(0.04, 0.36, 0.19);

varying vec3 world_pos;
varying vec3 world_nrm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv_near = world_pos.xz * 0.11;
	vec2 uv_far = world_pos.xz * 0.025;

	vec3 tex_a = texture(grass_albedo, uv_near).rgb;
	vec3 tex_b = texture(grass_albedo, uv_far).rgb;
	float detail = dot(mix(tex_a, tex_b, 0.4), vec3(0.333));
	float detail_mod = mix(0.76, 1.18, clamp(detail * 1.25, 0.0, 1.0));

	float h_fac = smoothstep(-14.0, 10.0, world_pos.y);
	float slope_up = clamp(world_nrm.y, 0.0, 1.0);
	float sun_wave = sin(world_pos.x * 0.04 + world_pos.z * 0.025) * 0.5 + 0.5;

	vec3 meadow = mix(valley_green, mid_green, smoothstep(0.12, 0.68, h_fac));
	meadow = mix(meadow, crest_green, smoothstep(0.45, 0.95, h_fac) * 0.7 + sun_wave * 0.18);
	meadow = mix(valley_green * 0.80, meadow, smoothstep(0.50, 0.94, slope_up));

	ALBEDO = clamp(meadow * detail_mod, vec3(0.02, 0.16, 0.08), vec3(0.45, 0.82, 0.32));
	NORMAL_MAP = texture(grass_normal, uv_near).rgb;
	NORMAL_MAP_DEPTH = 0.55;
	ROUGHNESS = 0.76;
	SPECULAR = 0.25;
	METALLIC = 0.0;
}
