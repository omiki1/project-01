class_name InkExporter
extends RefCounted

const DEFAULT_SIZE := Vector2i(1600, 800)


static func export_png(host: Node, doc: InkScrollDoc, path: String, pixel_size: Vector2i = DEFAULT_SIZE) -> Dictionary:
	if doc == null:
		return {"ok": false, "error": "empty_document", "path": ""}
	if host == null or not host.is_inside_tree():
		return {"ok": false, "error": "no_renderer", "path": ""}
	if DisplayServer.get_name() == "headless":
		return {"ok": false, "error": "headless_renderer_unavailable", "path": ""}
	if path.is_empty() or not path.to_lower().ends_with(".png"):
		return {"ok": false, "error": "invalid_export_path", "path": ""}
	var global_dir := ProjectSettings.globalize_path(path.get_base_dir())
	if not DirAccess.dir_exists_absolute(global_dir):
		var dir_error := DirAccess.make_dir_recursive_absolute(global_dir)
		if dir_error != OK:
			return {"ok": false, "error": "export_dir_unavailable", "path": ""}

	var viewport := SubViewport.new()
	viewport.size = pixel_size
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	host.add_child(viewport)
	var view := InkScrollView.new()
	view.position = Vector2.ZERO
	view.size = Vector2(pixel_size)
	viewport.add_child(view)
	view.set_model(doc)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var texture := viewport.get_texture()
	var image := texture.get_image() if texture != null else null
	viewport.queue_free()
	if image == null or image.is_empty():
		return {"ok": false, "error": "empty_render", "path": ""}
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	var full_path := ProjectSettings.globalize_path(path)
	var save_error := image.save_png(full_path)
	if save_error != OK:
		return {"ok": false, "error": "png_write_failed", "path": ""}
	return {"ok": true, "error": "", "path": full_path, "size": pixel_size}
