extends SceneTree
## godot --headless --path . -s res://tools/render_portraits.gd -- <Ordner mit den SVG>
## Schreibt assets/ui/portraits/face_XX.png.


func _initialize() -> void:
	var from := OS.get_cmdline_user_args()[0]
	var to := ProjectSettings.globalize_path("res://assets/ui/portraits")
	DirAccess.make_dir_recursive_absolute(to)
	for file in DirAccess.get_files_at(from):
		if not file.ends_with(".svg"):
			continue
		var img := Image.new()
		if img.load_svg_from_string(FileAccess.get_file_as_string(from.path_join(file)), 2.0) != OK:
			push_error("SVG nicht lesbar: " + file)
			continue
		img.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		img.save_png(to.path_join(file.get_basename() + ".png"))
	quit()
