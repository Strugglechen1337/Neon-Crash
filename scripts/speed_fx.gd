class_name SpeedFx
extends ColorRect
## Tempogefühl über dem Rennbild: Linien bei hoher Fahrt, kräftiger beim Boost.

var game: Node3D
var _mat := ShaderMaterial.new()
var _lines := 0.0
var _boost := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat.shader = load("res://shaders/speed_lines.gdshader")
	material = _mat
	visible = false


func _process(dt: float) -> void:
	var lines := 0.0
	var boost := 0.0
	var tint := Ui.CYAN
	if game != null and game.active and is_instance_valid(game.local_racer):
		var r: Racer = game.local_racer
		if not r.eliminated and r.wreck_t <= 0.0:
			var pace := r.speed / (46.0 * Data.TEMPO)
			lines = clampf((pace - 0.62) / 0.4, 0.0, 1.0) * 0.6
			if r.boost_t > 0.0:
				lines = 1.0
				boost = 1.0
				tint = Data.DRIFT_TIERS[clampi(r.boost_tier - 1, 0, Data.DRIFT_TIERS.size() - 1)].color
	else:
		_lines = 0.0
		_boost = 0.0
	_lines = move_toward(_lines, lines, dt * (7.0 if lines > _lines else 2.2))
	_boost = move_toward(_boost, boost, dt * (8.0 if boost > _boost else 2.0))
	visible = _lines > 0.01 or _boost > 0.01
	if not visible:
		return
	_mat.set_shader_parameter("intensity", _lines)
	_mat.set_shader_parameter("boost", _boost)
	_mat.set_shader_parameter("aspect", size.x / maxf(1.0, size.y))
	if boost > 0.0:
		_mat.set_shader_parameter("tint", tint)
