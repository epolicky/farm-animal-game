shader_type spatial;
void fragment() {
	vec2 p = UV * 40.0;
	float w = sin(p.x + TIME) * cos(p.y * 1.3 - TIME * 0.8) + sin(p.x * 2.3 - TIME * 1.4 + p.y) * 0.5;
	ALBEDO = vec3(0.05, 0.16, 0.2) + 0.02 * w;
	NORMAL = normalize(NORMAL + vec3(w * 0.03, 0.0, w * 0.02));
	ROUGHNESS = 0.06;
	METALLIC = 0.2;
}
