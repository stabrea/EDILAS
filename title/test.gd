extends SceneTree

const Scene = preload("res://title/panorama.gd")


func _initialize() -> void:
	call_deferred("_check")


func _check() -> void:
	var art := Scene.new()
	root.add_child(art)
	await process_frame
	assert(art.VIEW.get_size() == art.ART_SIZE)
	assert(art.WIND.get_size() == art.CELL_SIZE * Vector2(4, 6))
	for viewport_size: Vector2 in [Vector2(1280,720), Vector2(1280,960), Vector2(1440,900), Vector2(1920,1080), Vector2(2560,1080), Vector2(1777,919)]:
		var layout: Transform2D = Scene.fit(viewport_size)
		var painted: Rect2 = layout * Rect2(-Scene.BLEED, Scene.ART_SIZE)
		assert(painted.grow(0.001).encloses(Rect2(Vector2.ZERO, viewport_size)))
		var hero: Vector2 = layout * Vector2(359, 210)
		assert(hero.x > viewport_size.x * 0.46 and hero.x < viewport_size.x * 0.75)
	art.reduced = true
	var t: float = art._elapsed
	await process_frame
	await process_frame
	assert(art._elapsed == t)
	art.reduced = false
	await process_frame
	await process_frame
	assert(art._elapsed > t)
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		assert(image.save_png("res://title/source/capture.png") == OK)
		print("CAPTURE ", image.get_size())
		var first: int = hash(image.get_data())
		art._elapsed = 0.7
		art.queue_redraw()
		await RenderingServer.frame_post_draw
		var later: int = hash(root.get_texture().get_image().get_data())
		assert(first != later)
		art.reduced = true
		await RenderingServer.frame_post_draw
		var still: int = hash(root.get_texture().get_image().get_data())
		art._elapsed = 1.9
		art.queue_redraw()
		await RenderingServer.frame_post_draw
		assert(still == hash(root.get_texture().get_image().get_data()))
		print("PANORAMA: rendered animation changes and reduced frame stays identical")
	print("PANORAMA: texture dimensions, 6 viewport layouts and motion toggle pass")
	quit()
