extends SceneTree
## Real Control layout with the shipped fonts and portrait atlases. This checks
## geometry and keyboard reachability, not the literary quality of the writing.
const Folio = preload("res://ui/folio.gd")
const Story = preload("res://story/story.gd")
const State = preload("res://core/state.gd")
const Actors = preload("res://actors/actors.gd")
const Icons = preload("res://icons/icons.gd")

var plates := {}
var failures := 0
var reads := 0
var count := 0

func _check(condition: bool, line: String) -> void:
	if not condition:
		failures += 1
		if failures < 50:
			printerr("Failed • ", line)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var shell := Control.new()
	shell.size = Vector2(1280,720)
	root.add_child(shell)
	var page := Folio.new()
	shell.add_child(page)
	page.setup(Icons.new(), Actors.new())
	var game := Story.new()
	var s := State.new()
	game.start(s)
	s.cycle = 3
	s.chapter = 7
	s.unlocked = 6
	s.story.song = 13
	s.story.source = true
	s.flags.betrayal = "banish"
	s.flags.faction = "unity"
	s.flags.deal = true
	s.flags.injured = true
	s.near_fn = func(id: String) -> bool: return id == "marcus"
	for i: int in 7:
		s.story.arrivals[i] = true
		s.story.clears[i] = true
	for i: int in 12:
		s.story.leaves[i] = true
	for scale: float in [1.0,1.25,1.5,2.0]:
		page.reduced = scale >= 1.5
		for section: String in ["intro","altar","arrival:0","arrival:1","arrival:2","arrival:3","arrival:4","arrival:5","arrival:6","gate:5","found:4","fate","confirm:paradise","harbor","betrayal","leaf:11","journal","chronicle","grandmother","ballad","martha","marcus_choice","marcus_followup","marcus_done","paradise","sacrifice","ascension"]:
			var path_name := section
			if section.begins_with("marcus_"):
				page.close() # Independent entry into each saved state.
				path_name = "marcus_watch"
				s.story.erase("marcus_watch")
				s.story.erase("marcus_watch_heard")
				if section != "marcus_choice":
					s.story.marcus_watch = "roads"
				if section == "marcus_done":
					s.story.marcus_watch_heard = true
			if section in ["paradise","sacrifice","ascension"]:
				page.close()
				s.ending = section
				s.flags.law = "mercy"
				path_name = "ending:0"
			else:
				s.ending = ""
			var model := game.panel(s,path_name)
			page.open_panel("story:" + path_name, model, scale)
			for frame: int in 5:
				await process_frame
			var context := "%s at %.2f" % [section,scale]
			if DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args() and section in ["intro","gate:5","arrival:4","fate","journal","harbor"] and scale == 1.0:
				await RenderingServer.frame_post_draw
				var path := "user://plate-%d-%s.png" % [OS.get_process_id(),section.replace(":","_")]
				if not FileAccess.file_exists(path):
					_check(root.get_texture().get_image().save_png(path) == OK,"capture " + context)
					print(ProjectSettings.globalize_path(path))
			var box := page.book.get_global_rect()
			_check(box.end.x <= shell.size.x and box.end.y <= shell.size.y and box.position.x >= 0 and box.position.y >= 0, "panel bounds " + context)
			_check(page.scroll.scroll_vertical <= 1,"body starts at top " + context)
			_check(page.scroll.size.y >= 150.0, "body height " + context)
			_check(page.content.size.x <= page.scroll.size.x, "content width " + context)
			var index := 0
			if model.has("vignette"):
				_check(page.content.get_child(0) is Folio.Vignette and page.content.get_child(0).visible, "plate " + context)
				var plate: Folio.Vignette = page.content.get_child(0)
				_check(plate.is_processing() != page.reduced, "reduced motion " + context)
				_check(plate._atlas.get_size() == Vector2(360,864), "atlas dimensions")
				plates[model.vignette] = true
				index += 1
			if not str(model.get("portrait","")).is_empty():
				_check(page.content.get_child(index).get_child(0) is TextureRect,"portrait " + context)
			var last := 0.0
			for button: Button in page.rows:
				_check(button.position.y >= last, "rows overlap " + context)
				_check(button.size.y >= button.get_child(0).get_combined_minimum_size().y, "row height " + context)
				last = button.position.y + button.size.y
				count += 1
			var final: Button = page.rows.back()
			if scale == 1.0 and section in ["intro", "fate", "harbor"]:
				_check(final.get_global_rect().end.y <= page.scroll.get_global_rect().end.y + 2, "main choice requires scrolling " + context)
			if final.has_focus():
				final.release_focus()
				await process_frame
			final.grab_focus()
			await process_frame
			await process_frame
			_check(final.has_focus() and final.get_global_rect().end.y <= page.scroll.get_global_rect().end.y + 2, "last row unreachable " + context)
			reads += 1
	_check(plates.size() == Folio.Vignette.CELS.size(), "missing plate")
	shell.queue_free()
	await process_frame
	print("STORY LAYOUT  %d panels  %d rows  %d failures" % [reads,count,failures])
	quit(1 if failures > 0 else 0)
