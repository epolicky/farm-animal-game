shader_type sky;

uniform vec3 top : source_color = vec3(0.2, 0.45, 0.75);
uniform vec3 horizon : source_color = vec3(0.7, 0.82, 0.9);
uniform vec3 glow : source_color = vec3(1.0, 0.5, 0.2);
uniform vec3 ground : source_color = vec3(0.2, 0.25, 0.15);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.0, 1.0, 0.0);
uniform float golden = 0.0; // strength of sunrise or sunset
uniform float night = 0.0;
uniform float overcast = 0.0;

float hash(vec2 p) {
	// Whole-number hash: the usual sin() trick breaks into shards on some cards.
	uvec2 q = uvec2(ivec2(floor(p)) + 20000) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	return float(n >> 8u) / 16777215.0;
}
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p = p * 2.1 + 7.3; a *= 0.5; }
	return v;
}

void sky() {
	float h = EYEDIR.y;
	float up = max(h, 0.0);
	vec3 c = mix(horizon, top, pow(smoothstep(0.0, 0.75, up), 0.6));
	float facing = max(dot(normalize(EYEDIR.xz + 1e-5), normalize(sun_dir.xz + 1e-5)), 0.0);
	float toward = max(dot(EYEDIR, sun_dir), 0.0);
	// Layers of colour: orange at the horizon, pink above it, violet opposite the sun.
	vec3 pink = vec3(0.86, 0.32, 0.36);
	vec3 violet = vec3(0.32, 0.22, 0.46);
	c = mix(c, violet, golden * 0.55 * smoothstep(0.55, 0.0, up));
	c = mix(c, pink, golden * (0.3 + 0.6 * facing) * exp(-up * 5.0));
	c = mix(c, glow * 1.25, golden * (0.12 + 0.88 * pow(facing, 3.0)) * exp(-up * 11.0));
	c += glow * golden * 0.75 * pow(toward, 14.0);
	float clear = 1.0 - overcast;
	c += vec3(1.0, 0.9, 0.7) * pow(toward, 350.0) * 0.5 * (1.0 - night) * clear;
	if (!AT_CUBEMAP_PASS) {
		vec3 disc = mix(vec3(1.0, 0.97, 0.86) * 5.0, vec3(1.0, 0.5, 0.18) * 4.0, golden);
		float wide = mix(0.99955, 0.9988, golden); // the sun looks larger when low
		c = mix(c, disc, smoothstep(wide, wide + 0.0003, dot(EYEDIR, sun_dir)) * clear * step(0.0, h));
		// Stars and moon
		vec2 grid = EYEDIR.xz / (0.4 + up) * 60.0;
		vec2 cell = floor(grid);
		vec2 spot = 0.25 + 0.5 * vec2(hash(cell + 11.0), hash(cell + 47.0));
		float dotted = 1.0 - smoothstep(0.03, 0.11, length(fract(grid) - spot));
		float star = step(0.93, hash(cell)) * dotted * smoothstep(0.02, 0.3, up) * smoothstep(0.75, 1.0, night);
		c += vec3(0.8, 0.88, 1.0) * star * night * clear * (0.35 + 0.65 * hash(cell + 3.0));
		float m = dot(EYEDIR, moon_dir);
		c = mix(c, vec3(0.92, 0.94, 1.0) * 1.3, smoothstep(0.9992, 0.9994, m) * night * clear);
		c += vec3(0.25, 0.32, 0.5) * pow(max(m, 0.0), 200.0) * 0.5 * night * clear;
	}
	if (h > 0.01) {
		vec2 uv = EYEDIR.xz / (h + 0.12) * 1.1 + vec2(TIME * 0.004, 0.0);
		float cloud = smoothstep(mix(0.52, 0.3, overcast), mix(0.8, 0.6, overcast), fbm(uv)) * smoothstep(0.01, 0.18, h);
		vec3 lit = mix(mix(vec3(0.95, 0.96, 0.98), horizon, 0.25), vec3(0.045, 0.055, 0.1), night);
		lit = mix(lit, mix(pink * 0.8, glow * 1.35, 0.35 + 0.65 * facing), golden * 0.85);
		lit = mix(lit, horizon * 0.8, overcast * 0.8);
		c = mix(c, lit, cloud * 0.75);
	}
	COLOR = mix(c, mix(ground, horizon, exp(h * 14.0)), smoothstep(0.0, -0.02, h));
}
