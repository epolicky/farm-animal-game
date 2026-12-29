shader_type spatial;
varying vec3 wp;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float big = texture(noise, wp.xz * 0.012).r;
	float mid = texture(noise, wp.xz * 0.07).r;
	float fine = texture(noise, wp.xz * 0.9).r;
	vec3 grass = mix(vec3(0.075, 0.17, 0.035), vec3(0.19, 0.27, 0.06), big * 0.6 + mid * 0.4);
	vec3 dirt = mix(vec3(0.22, 0.145, 0.085), vec3(0.34, 0.24, 0.15), mid);
	float path = smoothstep(0.35, 0.65, COLOR.r + (mid - 0.5) * 0.5);
	ALBEDO = mix(grass, dirt, path) * (0.7 + 0.6 * fine);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
