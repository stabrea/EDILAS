extends SceneTree

const Scene = preload("res://title/panorama.gd")


func _initialize() -> void:
	call_deferred("_check")


func _check_wind(art: Scene) -> void:
	# The dummy renderer has no texture readback. Inspect the authored pixels
	# via the very same atlas rectangles selected for display.
	var atlas := Image.new()
	var view := Image.new()
	var atlas_status := atlas.load_png_from_buffer(FileAccess.get_file_as_bytes("res://title/wind.png"))
	var view_status := view.load_png_from_buffer(FileAccess.get_file_as_bytes("res://title/haven.png"))
	assert(atlas_status == OK and view_status == OK)
	for target: Rect2 in [Scene.MILL, Scene.SCARF]:
		var frames := {}
		for tick in Scene.PANORAMA_FPS * 3:
			art._elapsed = (float(tick) + 0.01) / Scene.PANORAMA_FPS
			var region := Rect2i(art.wind_region(target))
			var pixels := atlas.get_region(region).get_data()
			if tick == 0:
				var base := Rect2i(target.position + Scene.BLEED, target.size)
				assert(pixels == view.get_region(base).get_data())
			frames[hash(pixels)] = true
		assert(frames.size() == Scene.CELS, "Missing motion frames in %s" % target)
	art._elapsed = 0.08
	assert(art.wind_region(Scene.MILL).position == Vector2.ZERO)
	assert(art.wind_region(Scene.SCARF).position == Vector2(224,0))
	art.reduced = true
	art._elapsed = 0.6
	assert(art.wind_region(Scene.MILL).position == Vector2.ZERO)
	assert(art.wind_region(Scene.SCARF).position == Vector2(64,0))
	art._elapsed = 0
	art.reduced = false


func _changed_pixels(first: Image, later: Image, target: Rect2) -> int:
	var rect := Rect2i(Scene.fit(Vector2(first.get_size())) * target)
	var count := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if absf(first.get_pixel(x,y).r - later.get_pixel(x,y).r) > 0.12:
				count += 1
	# Count strong red-channel changes, so passing sparks cannot stand in
	# for a rotating sail or the moving edge of the crimson scarf.
	assert(count > rect.get_area() * 0.025, "Static wind region %s" % rect)
	return count


func _check() -> void:
	var art := Scene.new()
	root.add_child(art)
	await process_frame
	assert(art.VIEW.get_size() == art.ART_SIZE)
	assert(art.WIND.get_size() == art.CELL_SIZE * Vector2(4, 6))
	_check_wind(art)
	assert(is_equal_approx(Scene.fit(Vector2(1280,720)).x.x * Scene.ART_SIZE.x / 1280.0, 1.28))
	for viewport_size: Vector2 in [Vector2(1280,720), Vector2(1280,960), Vector2(1440,900), Vector2(1920,1080), Vector2(2560,1080), Vector2(1777,919)]:
		var layout: Transform2D = Scene.fit(viewport_size)
		var painted: Rect2 = layout * Rect2(-Scene.BLEED, Scene.ART_SIZE)
		assert(painted.grow(0.001).encloses(Rect2(Vector2.ZERO, viewport_size)))
		var hero: Vector2 = layout * Vector2(359, 210)
		assert(hero.x > viewport_size.x * 0.46 and hero.x < viewport_size.x * 0.75)
	art.reduced = true
	art.hide()
	art.show()
	assert(not art.is_processing())
	var t: float = art._elapsed
	await process_frame
	await process_frame
	assert(art._elapsed == t)
	art.reduced = false
	await process_frame
	await process_frame
	assert(art._elapsed > t)
	art.hide()
	assert(not art.is_processing())
	t = art._elapsed
	await process_frame
	assert(art._elapsed == t)
	art.show()
	await process_frame
	await process_frame
	assert(art.is_processing() and art._elapsed > t)
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		art.set_process(false)
		art._elapsed = 0.0
		art.queue_redraw()
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		assert(image.save_png("res://title/source/capture.png") == OK)
		print("CAPTURE ", image.get_size())
		art._elapsed = 0.7
		art.queue_redraw()
		await RenderingServer.frame_post_draw
		var later := root.get_texture().get_image()
		print("WIND changed pixels, mill ",_changed_pixels(image,later,Scene.MILL),
			", scarf ",_changed_pixels(image,later,Scene.SCARF))
		art.reduced = true
		await RenderingServer.frame_post_draw
		var still: int = hash(root.get_texture().get_image().get_data())
		art._elapsed = 1.9
		art.queue_redraw()
		await RenderingServer.frame_post_draw
		assert(still == hash(root.get_texture().get_image().get_data()))
		print("PANORAMA: rendered animation changes and reduced frame stays identical")
	print("PANORAMA: 24 unique frames each for mill and scarf, 6 viewport layouts, visibility and motion toggle pass")
	quit()
