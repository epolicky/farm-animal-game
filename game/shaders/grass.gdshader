shader_type spatial;
render_mode cull_disabled, shadows_disabled;
varying float tip;
varying vec3 tint;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	tip = UV.y;
	tint = COLOR.rgb;
	float sway = sin(TIME * 1.7 + w.x * 0.5 + w.z * 0.4) + 0.4 * sin(TIME * 4.1 + w.x * 1.9);
	VERTEX.x += sway * 0.025 * tip * tip;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = tint * mix(0.45, 1.25, tip);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
