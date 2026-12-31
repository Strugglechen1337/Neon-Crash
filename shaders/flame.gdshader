shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Nachbrennerflamme aus dem Auspuffrohr: heißer Kern, züngelnder Rand, Schwanz aus Rauschen.
// UV.x läuft um das Rohr, UV.y von der Düse (0) zur Spitze (1).

uniform vec3 core_col : source_color = vec3(1.0, 0.82, 0.45);
uniform vec3 mid_col : source_color = vec3(1.0, 0.55, 0.1);
uniform vec3 tail_col : source_color = vec3(0.85, 0.12, 0.02);
uniform float power = 1.0;
uniform float seed = 0.0;
uniform float diamonds = 0.0;  // Schockringe im inneren Strahl

float hash(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Rauschen rund um das Rohr ohne Naht
float flow(vec2 uv, float scale, float speed) {
	float a = uv.x * TAU;
	return noise(vec3(cos(a) * scale, sin(a) * scale, uv.y * scale * 2.4 - TIME * speed + seed));
}

void vertex() {
	float t = UV.y;
	VERTEX.xy *= 1.0 + (flow(UV, 1.7, 13.0) - 0.45) * 1.1 * t;
	VERTEX.x += sin(TIME * 31.0 + t * 9.0 + seed) * 0.035 * t * t;
	VERTEX.y += sin(TIME * 23.0 + t * 7.0 + seed * 2.0) * 0.03 * t * t;
}

void fragment() {
	float t = UV.y;
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float n = flow(UV, 2.2, 14.0) * 0.65 + flow(UV, 5.0, 23.0) * 0.35;
	float body = smoothstep(t * 0.85, t * 0.85 + 0.45, n + (1.0 - t) * 0.5);
	float heat = t + (1.0 - facing) * 0.25 + (n - 0.5) * 0.3;
	vec3 col = mix(core_col, mid_col, smoothstep(0.02, 0.38, heat));
	col = mix(col, tail_col, smoothstep(0.42, 0.9, heat));
	float ring = 1.0 + diamonds * (pow(abs(sin(t * 17.0 - TIME * 4.0)), 6.0) * 1.6 - 0.35);
	ALBEDO = col * 1.5 * ring;
	ALPHA = clamp(body * (0.3 + 0.7 * facing) * (1.0 - smoothstep(0.7, 1.0, t)) * power, 0.0, 1.0);
}
