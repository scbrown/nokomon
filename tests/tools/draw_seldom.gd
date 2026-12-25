extends RefCounted
## For tools that take pictures: a frame is drawn only when one waits for it, so that they
## are quick without a graphics card.
##
##     DrawSeldom.start(self)                            # in _initialize()
##     await DrawSeldom.save(self, folder.path_join("name.png"))
##
## A tool that takes many pictures makes only some of them when it is told so, and ends
## after the last: --only=name,name behind its other words. scripts/shown.py does that.

const ONLY := "--only="

## What is still to be taken, or empty for all of them.
static var _only: PackedStringArray


static func start(tree: SceneTree) -> void:
	for word in OS.get_cmdline_user_args():
		if word.begins_with(ONLY):
			_only = word.trim_prefix(ONLY).split(",")
	RenderingServer.render_loop_enabled = false
	tree.process_frame.connect(
		func() -> void:
			if not RenderingServer.frame_post_draw.get_connections().is_empty():
				RenderingServer.force_draw(false)
	)


## What the tool was told, without the names of the pictures.
static func words() -> PackedStringArray:
	var result := PackedStringArray()
	for word in OS.get_cmdline_user_args():
		if not word.begins_with(ONLY):
			result.append(word)
	return result


## Whether somebody asked for this picture. A tool may leave out whatever leads only to others.
static func wants(picture: String) -> bool:
	return _only.is_empty() or picture in _only


## Draws and saves this picture, if it is wanted.
static func save(tree: SceneTree, path: String) -> void:
	if not wants(path.get_file().get_basename()):
		return
	await RenderingServer.frame_post_draw
	keep(tree, tree.root.get_texture().get_image(), path)


## Saves what the tool has put together by itself, if it is wanted.
static func keep(tree: SceneTree, image: Image, path: String) -> void:
	var picture := path.get_file().get_basename()
	if not wants(picture):
		return
	if image.save_png(path) != OK:
		push_error("Cannot save " + path)
	if picture in _only:
		_only.remove_at(_only.find(picture))
		if _only.is_empty():
			# Nothing else is wanted, not even by a tool that goes on until the end of this frame.
			_only = ["-"]
			tree.quit()
