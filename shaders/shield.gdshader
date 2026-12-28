shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;
// Realistisches Fresnel-Energie-Firewall-Schild (nur Kanten & dezentes Hex-Muster leuchten)

uniform vec3 shield_color : source_color = vec3(0.0, 0.92, 1.0);
uniform float intensity = 1.65;

void fragment() {
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 2.8);
	float scan = 0.72 + 0.28 * sin(UV.y * 64.0 - TIME * 5.0);
	float alpha = clamp(fresnel * 0.75 * scan + 0.03, 0.0, 0.78);
	ALBEDO = shield_color * intensity;
	ALPHA = alpha;
}
