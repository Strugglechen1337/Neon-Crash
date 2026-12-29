shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The vehicle assets share one texture atlas for paint, rubber, glass and trim.
// A conservative mask limits the extra clearcoat to bright or coloured surfaces.
uniform sampler2D base_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform float clearcoat_strength : hint_range(0.0, 1.0) = 0.48;

void fragment() {
	vec4 base = texture(base_color, UV);
	vec3 orm = texture(orm_map, UV).rgb;
	float high = max(base.r, max(base.g, base.b));
	float low = min(base.r, min(base.g, base.b));
	float colour_mask = smoothstep(0.045, 0.16, high - low) * smoothstep(0.10, 0.24, high);
	float white_mask = smoothstep(0.38, 0.65, low);
	// Very rough areas remain matte even when brightly coloured.
	float paint = max(colour_mask, white_mask) * (1.0 - smoothstep(0.70, 0.95, orm.g));
	ALBEDO = base.rgb;
	METALLIC = orm.b;
	ROUGHNESS = mix(orm.g, clamp(orm.g * 0.62, 0.18, 0.45), paint * 0.7);
	SPECULAR = 0.5;
	CLEARCOAT = paint * clearcoat_strength;
	CLEARCOAT_ROUGHNESS = 0.20;
	NORMAL_MAP = texture(normal_map, UV).rgb;
}
