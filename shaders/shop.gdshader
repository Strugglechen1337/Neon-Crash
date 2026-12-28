shader_type spatial;
render_mode unshaded;
// Schaufenster mit vorgetäuschtem Raum dahinter: Der Blickstrahl trifft Rückwand, Regale, Seiten, Boden oder Decke

uniform vec3 light : source_color = vec3(1.0, 0.75, 0.5);
uniform vec3 accent : source_color = vec3(1.0, 0.2, 0.5);
uniform float energy = 1.0;
uniform vec3 room = vec3(4.6, 2.9, 2.8);

varying vec3 wp;
varying vec3 wn;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = wn;
	vec3 side = normalize(cross(vec3(0, 1, 0), n) + vec3(0.0001, 0, 0));
	vec3 view = normalize(wp - CAMERA_POSITION_WORLD);
	vec3 d = vec3(dot(view, side), view.y, -dot(view, n));
	d += (1.0 - step(1e-4, abs(d))) * 1e-4;
	float along = dot(wp, side);
	float shop = floor(along / room.x);
	vec3 p = vec3(along - shop * room.x, wp.y, 0.0);
	vec3 t3 = vec3(((d.x > 0.0 ? room.x : 0.0) - p.x) / d.x, ((d.y > 0.0 ? room.y : 0.0) - p.y) / d.y, room.z / max(d.z, 0.001));
	float t = min(t3.x, min(t3.y, t3.z));
	vec3 h = p + d * t;
	vec3 c = light * 0.5;
	if (t == t3.z) {
		// Regal mit Waren
		vec2 g = vec2(h.x / 0.23, h.y / 0.48);
		vec2 id = floor(g);
		vec2 f = fract(g);
		float r = hash(id + shop * 7.0);
		float tall = 0.35 + 0.5 * hash(id.yx + shop);
		vec3 ware = mix(accent, light, hash(id * 3.1 + 2.0)) * (0.25 + 0.9 * r);
		c = light * 0.16;
		if (f.x > 0.1 && f.x < 0.9 && f.y < tall && r > 0.18) c = ware;
		if (f.y > 0.92) c = light * 1.1;
	} else if (t == t3.y) {
		c = d.y > 0.0 ? light * 0.45 + light * 1.8 * step(abs(h.x - room.x * 0.5), 0.12) : light * 0.22;
	} else {
		// Seitenwand mit Plakaten
		c = mix(light, accent, 0.25) * 0.26;
		vec2 g = vec2(h.z / 0.9, (h.y - 0.9) / 1.1);
		vec2 f = abs(fract(g) - 0.5);
		if (h.y > 0.9 && h.y < 2.0 && f.x < 0.36 && f.y < 0.4) c = mix(accent, light, hash(floor(g) + shop)) * (0.35 + 0.4 * step(0.2, f.y));
	}
	// Theke im Raum
	float tz = (1.0 - p.z) / d.z;
	vec3 q = p + d * tz;
	if (d.z > 0.0 && tz < t && q.y < 0.95 && q.x > 0.3 && q.x < room.x - 0.3) c = accent * 0.12 + light * 0.2 * step(0.86, q.y);
	c *= mix(1.0, 0.55, t / 4.0);
	// Rahmen und Spiegelung der Straße
	float edge = min(p.x, room.x - p.x);
	float post = abs(fract(p.x / 1.53 + 0.5) - 0.5) * 1.53;
	if (edge < 0.06 || post < 0.03 || abs(p.y - 2.25) < 0.03) c = vec3(0.015);
	float fres = pow(1.0 - clamp(d.z, 0.0, 1.0), 4.0);
	ALBEDO = mix(c * energy * 1.5, vec3(0.12, 0.13, 0.2), fres * 0.7);
}
