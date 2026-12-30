shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Rauchschweif: weiche Ränder, Schwaden aus Rauschen, an der Welt verankert (UV.y in Metern).

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float edge = 1.0 - abs(UV.x * 2.0 - 1.0);
	float n = noise(vec2(UV.x * 3.0, UV.y * 1.3 - TIME * 0.5)) * 0.65 + noise(vec2(UV.x * 7.0, UV.y * 3.1 + TIME * 0.8)) * 0.35;
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * smoothstep(0.0, 0.75, edge) * smoothstep(0.1, 0.75, n + edge * 0.25);
}
