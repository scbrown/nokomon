extends RefCounted
## For tools that take pictures: only every tenth frame is drawn, so that they are quick
## without a graphics card. RenderingServer.frame_post_draw still comes after each drawing.

const EVERY := 10


static func start(tree: SceneTree) -> void:
	RenderingServer.render_loop_enabled = false
	tree.process_frame.connect(
		func() -> void:
			if Engine.get_process_frames() % EVERY == 0:
				RenderingServer.force_draw(false)
	)
