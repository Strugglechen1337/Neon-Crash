shader_type spatial;
// Ölpfütze: unregelmäßiger Rand mit Spritzern, spiegelglatt, Regenbogenschimmer außen.
render_mode blend_mix, depth_draw_opaque, cull_back, shadows_disabled;

instance uniform float seed = 0.0;
instance uniform float fade = 1.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.6 + noise(p * 2.3) * 0.28 + noise(p * 5.1) * 0.12;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float edge = r + (fbm(p * 2.2 + seed) - 0.5) * 0.85;
	float pool = 1.0 - smoothstep(0.72, 0.76, edge);
	float drops = smoothstep(0.74, 0.77, noise(p * 9.0 + seed * 3.0)) * (1.0 - smoothstep(0.8, 1.0, r));
	ALPHA = max(pool, drops) * 0.95 * fade;
	float rim = smoothstep(0.5, 0.75, edge) * pool;
	float film = fbm(p * 3.0 + seed + TIME * 0.05) * 11.0 + edge * 9.0;
	vec3 rainbow = 0.5 + 0.5 * cos(film + vec3(0.0, 2.1, 4.2));
	ALBEDO = mix(vec3(0.008, 0.006, 0.004), rainbow * 0.05 + vec3(0.03, 0.02, 0.008), rim);
	EMISSION = rainbow * rim * 0.014;
	METALLIC = 0.3;
	ROUGHNESS = 0.05;
	vec2 ripple = vec2(noise(p * 5.0 + seed + TIME * 0.3), noise(p * 5.0 - seed - TIME * 0.25)) - 0.5;
	NORMAL_MAP = vec3(ripple * 0.12 + 0.5, 1.0);
}
