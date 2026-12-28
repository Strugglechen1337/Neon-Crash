shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D arm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.52, 0.56, 0.64);
uniform float uv_scale = 0.18;
uniform float wetness : hint_range(0.0, 1.0) = 0.78;
uniform float normal_strength = 1.25;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world_pos.xz * uv_scale;
	vec3 alb = texture(albedo_tex, uv).rgb * tint;
	vec3 arm = texture(arm_tex, uv).rgb;
	vec3 nrm = texture(normal_tex, uv).rgb;

	// Organic rain puddles across world coordinates
	float p = vnoise(world_pos.xz * 0.14) * 0.65 + vnoise(world_pos.xz * 0.42 + 7.3) * 0.35;
	float puddle = smoothstep(0.46, 0.62, p) * wetness;

	// Subtle rain ripples inside puddles
	float rip = sin(length(fract(world_pos.xz * 0.9) - 0.5) * 28.0 - TIME * 7.5) * 0.5 + 0.5;
	float rip_mask = puddle * 0.06 * rip;

	// Wet asphalt is darker, puddles are mirror-smooth and flatten the asphalt bump
	ALBEDO = alb * mix(1.0, 0.48, puddle);
	AO = arm.r;
	ROUGHNESS = mix(clamp(arm.g * 0.92, 0.25, 0.95), 0.05 + rip_mask, puddle);
	METALLIC = mix(arm.b * 0.25, 0.18, puddle);
	SPECULAR = mix(0.5, 0.92, puddle);
	NORMAL_MAP = mix(nrm, vec3(0.5, 0.5, 1.0), puddle * 0.9);
	NORMAL_MAP_DEPTH = normal_strength * (1.0 - puddle * 0.85);
}
