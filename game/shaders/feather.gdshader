shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec3 base : source_color = vec3(0.8);
uniform vec3 second : source_color = vec3(0.2);
uniform int pattern = 0;
uniform float cols = 14.0;
uniform float rows = 30.0;
uniform float sheen = 0.2;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	// UV.x wraps around the part, UV.y runs along it in metres.
	vec2 g = vec2(UV.x * cols, UV.y * rows);
	float row = floor(g.y);
	g.x += 0.5 * mod(row, 2.0);
	vec2 cell = vec2(mod(floor(g.x), cols), row);
	vec2 f = fract(g) - vec2(0.5, 0.0);
	float d = length(vec2(f.x * 1.25, f.y * 0.85));
	float edge = smoothstep(0.5, 0.74, d);
	float h = hash(cell);

	vec3 c = base * (0.92 + 0.16 * h);
	if (pattern == 1) {
		float bar = smoothstep(-0.25, 0.25, sin(UV.y * 230.0 + h * 0.9 + f.x));
		c = mix(second, base, bar);
	} else if (pattern == 2) {
		c = mix(base, second, smoothstep(0.52, 0.6, d));
	} else if (pattern == 3) {
		float tip = step(0.62, h) * smoothstep(0.42, 0.5, f.y) * (1.0 - smoothstep(0.25, 0.34, abs(f.x)));
		c = mix(c, second, tip);
	} else if (pattern == 4) {
		c = mix(base, second, smoothstep(0.1, 0.5, sin(d * 24.0)) * 0.85);
	} else if (pattern == 5) {
		float stipple = hash(floor(vec2(UV.x * 160.0, UV.y * 420.0)));
		c = mix(c, second, smoothstep(0.45, 0.9, stipple) * 0.55);
	}
	else if (pattern == 6) {
		vec2 dot_cell = fract(vec2(UV.x * cols * 1.5, UV.y * rows * 1.6) + vec2(0.5 * mod(floor(UV.y * rows * 1.6), 2.0), 0.0)) - 0.5;
		c = mix(c, second, 1.0 - smoothstep(0.17, 0.25, length(dot_cell)));
	}
	c *= 1.0 - 0.22 * edge;
	ALBEDO = c;
	ROUGHNESS = 0.78 - sheen * 0.35;
	RIM = 0.25;
	RIM_TINT = 0.7;
}
