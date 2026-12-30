class_name Ui
## Cyberpunk-UI-Theme für Neon-Crash: dunkles Carbon-Glas, Neon-Cyan, Magenta und Warn-Gelb.

const CYAN := Color("00f0ff")
const MAGENTA := Color("ff2a85")
const AMBER := Color("ffb833")
const GREEN := Color("33ff99")
const TEXT := Color("e6f4ff")
const MUTED := Color("7d98b3")
const DARK := Color("090e17")
const PANEL := Color(0.055, 0.078, 0.125, 0.92)

static var _theme: Theme
static var _font: FontVariation
static var _title_mat: ShaderMaterial


static func font() -> Font:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = ThemeDB.fallback_font
		_font.variation_embolden = 0.5
		_font.variation_transform = Transform2D(Vector2(0.9, 0), Vector2(0, 1), Vector2.ZERO)
	return _font


static func box_style(bg: Color, border: Color, pad := 14, corner := 6, border_w := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.corner_radius_top_left = corner
	s.corner_radius_bottom_right = corner
	s.corner_radius_top_right = 2
	s.corner_radius_bottom_left = 2
	s.set_content_margin_all(pad)
	# A restrained drop shadow separates dark glass from the bright 3D world.
	if bg.a > 0.75 and pad >= 8:
		s.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
		s.shadow_size = 8
		s.shadow_offset = Vector2(0, 3)
	return s


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 19
	for c in ["Button", "OptionButton"]:
		t.set_stylebox("normal", c, box_style(Color(0.055, 0.085, 0.14, 0.96), Color("29435a"), 11, 8, 2))
		t.set_stylebox("hover", c, box_style(Color(0.075, 0.19, 0.25, 0.98), CYAN, 11, 8, 2))
		t.set_stylebox("focus", c, box_style(Color(0.06, 0.25, 0.36, 0.95), Color("88faff"), 11, 8, 3))
		t.set_stylebox("pressed", c, box_style(Color(0.32, 0.08, 0.22, 0.96), MAGENTA, 11, 8, 2))
		t.set_stylebox("disabled", c, box_style(Color(0.05, 0.07, 0.10, 0.72), Color("1f2b38"), 11, 8, 1))
		t.set_color("font_color", c, TEXT)
		for st in ["hover", "focus", "pressed", "hover_pressed"]:
			t.set_color("font_%s_color" % st, c, Color("ffffff"))
		t.set_color("font_disabled_color", c, Color("4b6178"))
		t.set_font_size("font_size", c, 20)
	t.set_stylebox("normal", "LineEdit", box_style(Color(0.04, 0.06, 0.10, 0.95), Color("214e6b"), 10, 6, 2))
	t.set_stylebox("focus", "LineEdit", box_style(Color(0.06, 0.11, 0.18, 0.98), CYAN, 10, 6, 2))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", Color("506b85"))
	t.set_color("caret_color", "LineEdit", CYAN)
	t.set_stylebox("panel", "PanelContainer", box_style(PANEL, Color("1a5f7a"), 22, 10, 2))
	t.set_stylebox("panel", "PopupMenu", box_style(Color(0.06, 0.09, 0.15, 0.98), CYAN, 8, 6, 2))
	t.set_stylebox("hover", "PopupMenu", box_style(Color(0.26, 0.09, 0.21, 0.96), MAGENTA, 6, 4, 1))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_constant("v_separation", "PopupMenu", 12)
	var bar_bg := box_style(Color("05080f"), Color("1f4660"), 0, 3, 2)
	var bar_fill := box_style(CYAN, Color("99fbff"), 0, 3, 1)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fill)
	# Regler: Die Leiste braucht eine Höhe, sonst ist sie unsichtbar; Auswahl mit hellem Rahmen.
	var styles := {
		"slider": box_style(Color("05080f"), Color("2b5a78"), 0, 4, 2),
		"grabber_area": box_style(Color(CYAN, 0.6), CYAN, 0, 4, 1),
		"grabber_area_highlight": box_style(MAGENTA, Color("ff99c2"), 0, 4, 1),
	}
	for part: String in styles:
		var sb: StyleBox = styles[part]
		sb.content_margin_top = 5
		sb.content_margin_bottom = 5
		t.set_stylebox(part, "HSlider", sb)
	t.set_stylebox("focus", "HSlider", box_style(Color(0, 0, 0, 0), Color("88faff"), 4, 6, 2))
	t.set_color("font_color", "Label", TEXT)
	t.set_color("default_color", "RichTextLabel", TEXT)
	_theme = t
	return t


static func label(text: String, size := 19, col := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


static func title(text: String, size := 46) -> Label:
	var l := label(text, size, Color.WHITE)
	if _title_mat == null:
		var sh := Shader.new()
		sh.code = """shader_type canvas_item;
varying vec2 p;
void vertex(){ p = VERTEX; }
void fragment(){
	float a = texture(TEXTURE, UV).a;
	float scan = 0.88 + 0.12 * sin(p.y * 1.4 + TIME * 4.0);
	vec3 c = mix(vec3(0.0, 0.94, 1.0), vec3(1.0, 0.16, 0.52), clamp(p.y / 64.0, 0.0, 1.0));
	COLOR = vec4(c * scan, a);
}"""
		_title_mat = ShaderMaterial.new()
		_title_mat.shader = sh
	l.material = _title_mat
	return l


static func neon_bar(col := CYAN, h := 3.0) -> Control:
	var c := ColorRect.new()
	c.custom_minimum_size = Vector2(0, h)
	c.color = col
	return c


static func button(text: String, action: Callable, width := 0, accent := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 46)
	if accent:
		b.add_theme_stylebox_override("normal", box_style(Color(0.06, 0.22, 0.32, 0.95), CYAN, 11, 8, 2))
	b.mouse_entered.connect(func() -> void: _sfx(b, "tick", -16.0))
	b.focus_entered.connect(func() -> void: _sfx(b, "tick", -16.0))
	b.pressed.connect(func() -> void:
		_sfx(b, "click", -8.0)
		if action.is_valid():
			action.call())
	return b


static func _sfx(node: Node, kind: String, db: float) -> void:
	var sfx := node.get_node_or_null("/root/Sfx")
	if sfx and sfx.has_method("ui"):
		sfx.ui(kind, db)


static func notch(c: Control) -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win.x <= 0 or safe.size.x <= 0:
		return Vector2.ZERO
	var k := c.get_viewport_rect().size.x / win.x
	return Vector2(maxf(0.0, safe.position.x), maxf(0.0, win.x - safe.end.x)) * k
