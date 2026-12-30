shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Leuchtstreifen entlang der Z-Achse, der sich immer zur Kamera dreht:
// Leuchtspur, Triebwerksflamme und Laserstrahl.

uniform vec4 tint : source_color = vec4(1.0, 0.7, 0.2, 1.0);
uniform float power = 2.5;
uniform float core = 0.35;   // Anteil weißer Kern
uniform float flow = 0.0;    // Flimmern, läuft entlang des Strahls
uniform float tail = 0.55;   // wie weich die Enden auslaufen

varying float along_m;

void vertex() {
	vec3 axis = normalize(MODEL_MATRIX[2].xyz);
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, VERTEX.z, 1.0)).xyz;
	vec3 side = normalize(cross(axis, CAMERA_POSITION_WORLD - center));
	vec3 world = center + side * VERTEX.x * length(MODEL_MATRIX[0].xyz);
	along_m = VERTEX.z * length(MODEL_MATRIX[2].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float across = exp(-p.x * p.x * 5.0) * (1.0 - p.x * p.x);
	float ends = smoothstep(1.0, 1.0 - tail, abs(p.y));
	float wave = 1.0 + flow * (sin(along_m * 2.3 + TIME * 46.0) * 0.22 + sin(along_m * 5.9 + TIME * 71.0) * 0.14);
	float white = smoothstep(1.0 - core, 1.0, across * wave);
	ALBEDO = mix(tint.rgb, vec3(1.0), white) * power;
	ALPHA = clamp(across * ends * wave * tint.a, 0.0, 1.0);
}
