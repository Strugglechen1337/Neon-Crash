shader_type sky;
// Nachthimmel über der Stadt: das Panorama, darüber der Widerschein der Neonlichter am
// Horizont, ein paar Sterne und angestrahlte Wolken. Ohne TIME, damit er nur einmal berechnet wird.

uniform sampler2D panorama : source_color, filter_linear, repeat_enable;
uniform float energy = 0.26;
uniform vec3 glow_a : source_color = vec3(0.0, 0.8, 1.0);
uniform vec3 glow_b : source_color = vec3(1.0, 0.1, 0.5);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void sky() {
	vec3 col = texture(panorama, SKY_COORDS).rgb * energy;
	float h = max(EYEDIR.y, 0.0);
	float az = atan(EYEDIR.x, EYEDIR.z);
	vec3 city = mix(glow_a, glow_b, 0.5 + 0.5 * sin(az * 2.0 + 0.7));
	col += city * exp(-h * 7.0) * 0.11 + vec3(0.003, 0.004, 0.014) * (1.0 - h);
	vec2 uv = EYEDIR.xz / (h + 0.22) * 1.6;
	float cloud = noise(uv) * 0.55 + noise(uv * 2.3) * 0.3 + noise(uv * 5.1) * 0.15;
	cloud = smoothstep(0.48, 0.82, cloud) * smoothstep(0.02, 0.2, h) * (1.0 - smoothstep(0.45, 0.9, h));
	col = mix(col, city * 0.055 + vec3(0.006, 0.008, 0.018), cloud * 0.75);
	vec2 cell = floor(vec2(az * 140.0, EYEDIR.y * 220.0));
	float star = step(0.9965, hash(cell)) * smoothstep(0.18, 0.5, h) * (1.0 - cloud);
	col += vec3(star * 0.7);
	COLOR = col;
}
