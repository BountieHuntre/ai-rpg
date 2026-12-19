extends SceneTree
## Renders a zone concept's layout.svg with its labels (labels.json) to
## layout.png. Godot's SVG renderer draws no text, so the labels are laid
## over it here. Needs a window:
##   <console exe> --path C:/ai-rpg -s res://docs/concepts/zones/render_layout.gd -- <concept folder>

const SCALE := 1.0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var dir := "res://docs/concepts/zones/%s/" % (args[0] if args.size() > 0 else "sunburnt_steppe")
	var img := Image.new()
	img.load_svg_from_string(FileAccess.get_file_as_string(dir + "layout.svg"), SCALE)
	root.size = img.get_size()
	var view := TextureRect.new()
	view.texture = ImageTexture.create_from_image(img)
	root.add_child(view)
	var regular := SystemFont.new()
	regular.font_names = ["Georgia"]
	var bold := SystemFont.new()
	bold.font_names = ["Georgia"]
	bold.font_weight = 700
	for label: Array in JSON.parse_string(FileAccess.get_file_as_string(dir + "labels.json")):
		var text := Label.new()
		text.text = label[2]
		var font: Font = bold if label[5] else regular
		var pixels := roundi(float(label[3]) * SCALE)
		text.add_theme_font_override("font", font)
		text.add_theme_font_size_override("font_size", pixels)
		text.add_theme_color_override("font_color", Color(label[4]))
		text.add_theme_color_override("font_outline_color", Color(1, 0.97, 0.88, 0.8))
		text.add_theme_constant_override("outline_size", 4)
		var width := font.get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
		var at := Vector2(float(label[0]), float(label[1])) * SCALE - Vector2(0, pixels * 0.9)
		if label[6] == "middle":
			at.x -= width / 2.0
		text.position = at
		root.add_child(text)
	for i in 10:
		await process_frame
	root.get_texture().get_image().get_region(Rect2i(Vector2i.ZERO, img.get_size())).save_png(ProjectSettings.globalize_path(dir + "layout.png"))
	quit()
