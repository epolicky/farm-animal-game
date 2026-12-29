shader_type spatial;
uniform vec3 color : source_color = vec3(0.6, 0.2, 0.15);
uniform float plank = 0.22;
uniform bool horizontal = false;
varying vec3 wp;
varying vec3 wn;

float hash(float p) { return fract(sin(p * 91.17) * 4375.85); }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float across = abs(wn.x) > 0.7 ? wp.z : wp.x;
	float along = wp.y;
	if (abs(wn.y) > 0.7) { across = wp.x; along = wp.z; }
	if (horizontal) { float t = across; across = along; along = t; }
	float n = across / plank;
	float id = floor(n);
	float gap = smoothstep(0.0, 0.05, fract(n)) * smoothstep(0.0, 0.05, 1.0 - fract(n));
	float grain = sin(across * 210.0 + sin(along * 5.0 + id * 9.0) * 2.0) * 0.5 + 0.5;
	ALBEDO = color * (0.82 + 0.26 * hash(id)) * mix(0.45, 1.0, gap) * (0.93 + 0.1 * grain);
	ROUGHNESS = 0.85;
}
