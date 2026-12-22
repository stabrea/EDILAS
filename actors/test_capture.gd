extends SceneTree
## Synthetic display-only fixtures. Save four native Godot captures in the
## editor-only source folder. No world or user profiles are created.
const Actors = preload("res://actors/actors.gd")
const Atlas = preload("res://actors/atlas.gd")
const Species = preload("res://actors/species.gd")
const Catalog = preload("res://combat/catalog.gd")
const PAGE := ["kits", "octants", "encounters", "community"]
const DIR := [Vector2.DOWN, Vector2(1, 1), Vector2.RIGHT, Vector2(1, -1),
	Vector2.UP, Vector2(-1, -1), Vector2.LEFT, Vector2(-1, 1)]
var _library := Actors.new()
var _canvas := Node2D.new()
var _target := SubViewport.new()
var _page := 0
var _samples := 0
var _failures := 0

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("The sprite image test requires a rendering display.")
		quit(1)
		return
	_target.size = Vector2i(1280, 720)
	_target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_target.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	root.add_child(_target)
	_canvas.draw.connect(_draw)
	_target.add_child(_canvas)
	var screen := Sprite2D.new()
	screen.centered = false
	screen.texture = _target.get_texture()
	root.add_child(screen)
	call_deferred("_check")

func _draw() -> void:
	_canvas.draw_rect(Rect2(0, 0, 1280, 720), Color("43364b"))
	_samples = 0
	match _page:
		0:
			_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2(2,2))
			for index: int in Atlas.WEAPONS.size():
				for j: int in 3:
					var pos := Vector2(34 + (index % 9) * 70, 50 + 60 * (j + floori(index / 9.0) * 3))
					var state: String = ["idle","guard","attack"][j]
					_library.draw_actor(_canvas, pos, "hero", Vector2.RIGHT, state, 0.5, Atlas.WEAPONS[index])
					_samples += 1
		1:
			for index: int in Atlas.WEAPONS.size():
				for j: int in 8:
					var pos := Vector2(35 + index * 71, 58 + 88 * j)
					_library.draw_actor(_canvas, pos, "hero", DIR[j], "attack", 0.5, Atlas.WEAPONS[index])
					_samples += 1
		2:
			_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2(2,2))
			for id: String in Species.INDEX:
				var location: Array = Species.INDEX[id]
				var cell := Vector2(38 + 78 * location[1], 43 + 51 * location[0])
				_library.draw_actor(_canvas, cell, Catalog.SPECIES[id][0], Vector2.RIGHT, "walk", 0.31, "", Color.WHITE, id)
				_samples += 1
		3:
			_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2(2,2))
			for i: int in Actors.PORTRAITS.size():
				var cell := Vector2(12 + 62 * (i % 10), 12 + 68 * floori(i / 10.0))
				var photo := _library.portrait(Actors.PORTRAITS[i])
				_canvas.draw_texture_rect(photo, Rect2(cell,Vector2(59,59)), false)
				_samples += 1
			var people: Array = Atlas.PEOPLE + Atlas.STAFF + Atlas.GUESTS
			for i: int in people.size():
				var cell := Vector2(38 + 70 * (i % 9), 194 + 70 * floori(i / 9.0))
				_library.draw_actor(_canvas, cell, people[i], Vector2(1, 1), "idle", 0.35)
				_samples += 1

func _check() -> void:
	for page: int in PAGE.size():
		_page = page
		_canvas.queue_redraw()
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := _target.get_texture().get_image()
		var path := "res://actors/source/render_%s.png" % PAGE[page]
		if image == null or image.get_size() != _target.size or image.save_png(path) != OK:
			_failures += 1
			continue
		if _samples != [54, 144, 44, 47][page]:
			_failures += 1
		print("ACTORS captured ", PAGE[page], " samples=", _samples)
	print("ACTORS capture failures=", _failures)
	quit(1 if _failures > 0 else 0)
