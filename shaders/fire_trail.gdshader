shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Brennender Streifen hinter den Rädern. UV.x: quer (liegend) bzw. Höhe (stehend),
// UV.y: Weglänge in Metern. UV2.x: 0 liegende Glut, 1 stehende Flammen. COLOR.a: Verlöschen.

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

void fragment() {
	float fade = COLOR.a;
	float a;
	vec3 col;
	if (UV2.x > 0.5) {
		// Zungen: nach oben gezogenes Rauschen, das sich seitlich windet
		float sway = noise(vec2(UV.y * 1.7, UV.x * 2.0 - TIME * 2.5)) - 0.5;
		float n = noise(vec2(UV.y * 4.3 + sway * 1.6, UV.x * 1.3 - TIME * 3.4)) * 0.7 + noise(vec2(UV.y * 9.0 + sway, UV.x * 3.0 - TIME * 7.0)) * 0.3;
		float tongue = n - UV.x * 0.78;
		a = smoothstep(0.02, 0.4, tongue) * (1.0 - smoothstep(0.75, 1.0, UV.x)) * fade;
		col = mix(COLOR.rgb * 0.45, COLOR.rgb, smoothstep(0.05, 0.3, tongue));
		col = mix(col, vec3(1.0, 0.85, 0.5), smoothstep(0.34, 0.62, tongue) * fade);
	} else {
		float edge = 1.0 - abs(UV.x * 2.0 - 1.0);
		float n = noise(vec2(UV.x * 3.0, UV.y * 2.2 - TIME * 1.5));
		a = pow(edge, 1.6) * (0.25 + 0.7 * n) * fade;
		col = mix(COLOR.rgb, vec3(1.0, 0.85, 0.55), pow(edge, 4.0) * fade * fade * n);
	}
	ALBEDO = col * 1.35;
	ALPHA = clamp(a, 0.0, 1.0);
}
