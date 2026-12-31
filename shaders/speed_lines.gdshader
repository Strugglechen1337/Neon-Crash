shader_type canvas_item;
// Tempolinien am Bildrand und eine Vignette, die beim Boost die Farbe des Schubs annimmt.
// Liest das Bild nicht zurück und bleibt damit auch auf dem Handheld billig.

uniform float intensity = 0.0;
uniform float boost = 0.0;
uniform vec3 tint : source_color = vec3(0.4, 0.9, 1.0);
uniform float aspect = 1.777;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.47)) * vec2(aspect, 1.0);
	float r = length(p);
	float a = atan(p.y, p.x) / 6.2831853 + 0.5;
	float cell = floor(a * 170.0);
	float h = hash(cell);
	float dash = fract(r * 1.5 - TIME * (1.8 + h * 2.2) + h * 7.0);
	float streak = smoothstep(0.45, 0.97, dash) * smoothstep(1.0, 0.97, dash);
	float thin = 1.0 - smoothstep(0.08, 0.42, abs(fract(a * 170.0) - 0.5));
	float lines = streak * thin * step(0.6, h) * smoothstep(0.36, 0.92, r) * intensity;
	float vig = smoothstep(0.42, 1.05, r);
	float la = clamp(lines * (0.65 + 0.3 * boost), 0.0, 1.0);
	float va = vig * (0.25 * intensity + 0.2 * boost);
	vec3 line_col = mix(vec3(0.85, 0.92, 1.0), mix(vec3(1.0), tint, 0.6), boost);
	vec3 edge_col = tint * 0.55 * boost;
	float alpha = la + va * (1.0 - la);
	COLOR = vec4((line_col * la + edge_col * va * (1.0 - la)) / max(alpha, 0.001), alpha);
}
