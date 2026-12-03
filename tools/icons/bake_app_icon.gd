extends SceneTree
## Bakes the game's own icon (IconPainter's "app" design) for the window and
## the exes: icon.png (256 pixels, the project's config/icon) and icon.ico
## (16 to 256 pixels, each a PNG inside), which the Windows export
## (export_presets.cfg's application/icon) and the launcher
## (tools/release/build_release.py, csc's -win32icon) put in their exes. Run
## with a window (it renders):
##   <console exe> --path C:/ai-rpg -s res://tools/icons/bake_app_icon.gd
## then re-import.

const RENDER := 512
const SIZES: Array[int] = [16, 24, 32, 48, 64, 128, 256]


func _initialize() -> void:
	await process_frame
	var painter_script: GDScript = load("res://tools/icons/icon_painter.gd")
	var viewport := SubViewport.new()
	viewport.size = Vector2i(RENDER, RENDER)
	viewport.msaa_2d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	await process_frame
	viewport.canvas_transform = Transform2D(0.0, Vector2.ONE * RENDER / 256.0, 0.0, Vector2.ZERO)
	var painter: Node2D = painter_script.new()
	painter.key = "app"
	viewport.add_child(painter)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var full := viewport.get_texture().get_image()
	full.convert(Image.FORMAT_RGBA8)
	var pngs: Array[PackedByteArray] = []
	for size in SIZES:
		var image := full.duplicate() as Image
		image.resize(size, size, Image.INTERPOLATE_LANCZOS)
		if size == 256:
			image.save_png(ProjectSettings.globalize_path("res://icon.png"))
		pngs.append(image.save_png_to_buffer())
	# ICO: a 6-byte header, a 16-byte entry per picture, then the PNGs.
	var ico := StreamPeerBuffer.new()
	ico.big_endian = false
	ico.put_u16(0)
	ico.put_u16(1)
	ico.put_u16(SIZES.size())
	var offset := 6 + 16 * SIZES.size()
	for i in SIZES.size():
		var side := SIZES[i] % 256
		ico.put_u8(side)
		ico.put_u8(side)
		ico.put_u8(0)
		ico.put_u8(0)
		ico.put_u16(1)
		ico.put_u16(32)
		ico.put_u32(pngs[i].size())
		ico.put_u32(offset)
		offset += pngs[i].size()
	for png in pngs:
		ico.put_data(png)
	var file := FileAccess.open(ProjectSettings.globalize_path("res://icon.ico"), FileAccess.WRITE)
	file.store_buffer(ico.data_array)
	file.close()
	print("Baked icon.png and icon.ico")
	quit()
