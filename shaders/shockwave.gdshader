shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Weiche Druckwelle auf dem Boden; `t` läuft von 0 bis 1.

uniform vec4 tint : source_color = vec4(1.0, 0.65, 0.3, 1.0);
uniform float t = 0.0;

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float front = t * 0.92;
	float ring = smoothstep(front - 0.28, front, r) * smoothstep(front + 0.05, front, r);
	float fill = (1.0 - smoothstep(0.0, front, r)) * 0.25;
	ALBEDO = tint.rgb * 2.0;
	ALPHA = (ring + fill) * pow(1.0 - t, 1.5) * tint.a;
}
