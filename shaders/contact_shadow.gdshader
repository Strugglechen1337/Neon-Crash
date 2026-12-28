shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
// Weicher dunkler Boden-Kontaktschatten unter jedem Fahrzeug (verhindert "Schweben" auf nassem Asphalt)

uniform float strength = 0.78;

void fragment() {
	vec2 d = (UV - 0.5) * 2.0;
	float r = length(d * vec2(1.15, 0.92));
	float a = smoothstep(1.0, 0.22, r) * strength;
	ALBEDO = vec3(0.01, 0.015, 0.025);
	ALPHA = a;
}
