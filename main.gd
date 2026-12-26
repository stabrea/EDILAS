extends Node
## The composition root owns input, view visibility and save checkpoints.
## The session owns all simulation. No scene switch ever constructs a new game.
const Guide = preload("res://ui/guidance.gd")
const PathGuidance = preload("res://journey/path_guidance.gd")
const State = preload("res://core/state.gd")
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const CopyBookmark = preload("res://sync/copy_bookmark.gd")
const Transfer = preload("res://sync/transfer.gd")
const WebTransfer = preload("res://sync/web_transfer.gd")
const UpdateChecker = preload("res://updater/checker.gd")
const UpdateDownload = preload("res://updater/download.gd")
const UpdateInstaller = preload("res://updater/android_installer.gd")
const PLAY_LISTING := "https://play.google.com/store/apps/details?id=io.github.stabrea.edilas"
const Controls = preload("res://ui/controls.gd")
const Touch = preload("res://ui/touch.gd")
const Pages = preload("res://ui/pages.gd")
const Shell = preload("res://ui/shell.gd")
const Folio = preload("res://ui/folio.gd")
const Director = preload("res://audio/director.gd")
const Panorama = preload("res://title/panorama.gd")
const Field = preload("res://view/field.gd")
const Actors = preload("res://actors/actors.gd")
const Appearance = preload("res://actors/appearance.gd")
const Nutrition = preload("res://journey/nutrition.gd")
const Icons = preload("res://icons/icons.gd")
const Atlas = preload("res://cartography/map.gd")
const Terrain = preload("res://world/terrain.gd")
const KitchenStage = preload("res://pilgrimage3d/kitchen_scene.gd")
const Stance = preload("res://journey/stance.gd")
const MOVES := {KEY_Z:"jump",KEY_SHIFT:"sprint",KEY_X:"crouch",KEY_N:"prone",KEY_U:"stand"}
const Homelife = preload("res://journey/homelife.gd")

var path_guidance := PathGuidance.new()
var _path_3d := preload("res://journey/approach_guide.gd").new()
var session := Session.new()
var s: State
var archive := Archive.new()
var _home_archive: Archive
var _last_main_slot := 0
var _continue_preview: Dictionary = {}
var _transfer_dialog: FileDialog
var _web_transfer := WebTransfer.new()
var _update_checker: UpdateChecker = UpdateChecker.new() if _direct_updates() else null
var _update_download: UpdateDownload = UpdateDownload.new() if _direct_updates() else null
var _update_installer: UpdateInstaller = UpdateInstaller.new() if _direct_updates() else null
var _update_candidate: Dictionary = {}
var _update_path := ""
var _download_version := 0
var _install_after_download := false
var _update_handoff := false
var _update_installer_opened := false
var _file_review:=preload("res://sync/record_review.gd").new()
var _transfer_mode := ""
var _transfer_slot := 1
var _transfer_source := ""
var _notice_message := ""
var controls := Controls.new()
var touch := Touch.new()
const MineWalk = preload("res://world/mine_walk.gd")
var nearby := preload("res://ui/nearby_picker.gd").new()
var layout_editor := preload("res://ui/hand_layout.gd").new()
var touch_platform := OS.has_feature("mobile")
var pages := Pages.new()
var actors := Actors.new()
var icons := Icons.new()
var music := Director.new()
var backdrop := Panorama.new()
var field := Field.new()
var stage := Node2D.new()
var hud := Shell.new()
var folio := Folio.new()
var atlas := Atlas.new()
var stack: Array[String] = []
var target: Dictionary = {}
var targets: Array[Dictionary] = []
var build := ""
var cursor := Vector2i.ZERO
var preview := ""
var _choice := 0
var _chosen_object: Dictionary = {}
var _last_cell := Vector2i.MAX
var _last_location := ""
var _toast_location := ""
var _last_save := 0.0
var _receipt := ""
var _write_problem := ""
var _arena_note: Label
var _street_guide:=preload("res://world/southbank.gd").new()
var _door_hold:=0.0
var _view_return: Button
var _note_seconds := 0.0
var _rebind := ""
var _options_group := "Display"
var _keys: Dictionary
var _ignore_pointer := false
var _quitting := false
var _app_focused := true
var testing := false
var _journey_look := {}
var creator: Control
var _interface: CanvasLayer
var couch := preload("res://multiplayer/couch.gd").new()
var lan := preload("res://multiplayer/link.gd").new()
var link_panel := preload("res://ui/link_panel.gd").new()
var wayglass := preload("res://ui/wayglass.gd").new()

func _ready() -> void:
	Input.joy_connection_changed.connect(field.orbit.on_connection)
	get_tree().auto_accept_quit = false
	get_tree().quit_on_go_back = false
	if testing:
		var group := "test_%s_%s" % [OS.get_process_id(), Time.get_ticks_usec()]
		archive = Archive.new(group)
		controls.path = "user://" + group + ".cfg"
	controls.load_config(touch_platform)
	controls.touch = touch_platform
	_home_archive = archive
	pages.archive = archive
	pages.controls = controls
	pages.preview_build = _preview_build()
	pages.play_updates = not pages.preview_build and _play_store_enabled()
	if pages.preview_build:
		pages.update_status = "Private preview. Your main records are separate."
	elif pages.play_updates:
		pages.update_status = "Google Play manages updates for this edition."
	else:
		add_child(_update_checker)
		pages.mac_updates = _mac_updates_enabled()
		if pages.mac_updates:
			pages.update_status = "Check GitHub for a newer version."
		_update_checker.completed.connect(_update_checked)
		add_child(_update_download)
		_update_download.finished.connect(_update_downloaded)
		_update_installer.outcome.connect(_update_installer_outcome)
	add_child(music)
	add_child(backdrop)
	add_child(field)
	field.bind(session.world,actors,session.combat,session.craft,session.puzzle,session.cache_collected)
	add_child(stage)
	stage.draw.connect(_draw_arena)
	var interface := CanvasLayer.new()
	_interface = interface
	add_child(interface)
	interface.add_child(hud)
	hud.setup(icons)
	hud.action.connect(_action)
	hud.notice_requested.connect(_show_notice)
	_view_return = Folio.button("Reset view",18)
	_view_return.focus_mode = Control.FOCUS_NONE
	_view_return.pressed.connect(field.orbit.reset_view)
	_view_return.hide()
	interface.add_child(_view_return)
	get_viewport().size_changed.connect(field.orbit.cancel)
	_arena_note = Folio.ink("",18,Folio.PEARL)
	_arena_note.add_theme_stylebox_override("normal",Folio.box(Color("#071b24ed"),Folio.EDGE,1,9))
	_arena_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_arena_note.position = Vector2(24,116)
	_arena_note.size = Vector2(442,0)
	_arena_note.hide()
	interface.add_child(_arena_note)
	interface.add_child(folio)
	interface.add_child(wayglass)
	wayglass.dismissed.connect(_back)
	wayglass.action.connect(_select)
	interface.add_child(link_panel)
	link_panel.dismissed.connect(_back,CONNECT_DEFERRED)
	link_panel.host_requested.connect(_lan_host)
	link_panel.relay_requested.connect(_relay_request)
	link_panel.join_requested.connect(_lan_join)
	link_panel.resume_requested.connect(_resume,CONNECT_DEFERRED)
	link_panel.disconnect_requested.connect(_lan_disconnect)
	_transfer_dialog = FileDialog.new()
	_transfer_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_transfer_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_transfer_dialog.use_native_dialog = true
	_transfer_dialog.dir_selected.connect(_transfer_selected)
	_transfer_dialog.file_selected.connect(_transfer_file_selected)
	_transfer_dialog.canceled.connect(_transfer_dialog_cancelled)
	interface.add_child(_transfer_dialog)
	_web_transfer.selected.connect(_web_transfer_selected)
	_web_transfer.failed.connect(_web_transfer_failed)
	_web_transfer.cancelled.connect(_web_transfer_cancelled)
	folio.setup(icons,actors)
	folio.selected.connect(_select)
	folio.volume_changed.connect(_volume_changed)
	folio.dismissed.connect(_back)
	interface.add_child(atlas)
	interface.add_child(touch)
	interface.add_child(nearby)
	interface.add_child(layout_editor)
	touch.hearth_request.connect(_hearth_request)
	nearby.picked.connect(_pick_confirmed)
	nearby.dismissed.connect(_back)
	layout_editor.cancelled.connect(_back)
	layout_editor.applied.connect(_save_hand_layout)
	touch.interaction_started.connect(_touch_interaction_started)
	atlas.closed.connect(_resume)
	atlas.pinned.connect(_pin)
	atlas.travel.connect(_warp)
	session.checkpoint.connect(_checkpoint)
	session.berries_picked.connect(field.show_berries)
	session.social.served.connect(field.show_service)
	_apply()
	_title()
	if _direct_updates() and _android_updates_enabled():
		_check_update.call_deferred()

func _notification(what: int) -> void:
	if not is_node_ready() or _quitting:
		return
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if layout_editor.visible:
			layout_editor.cancel()
		elif nearby.visible:
			nearby.cancel()
		elif touch.hearth_skills:
			touch.close_skills()
		elif _transfer_dialog.visible:
			_transfer_dialog.hide()
			_transfer_dialog_cancelled()
		elif atlas.visible:
			_resume()
		elif link_panel.visible:
			link_panel._back()
		elif not stack.is_empty():
			_back()
		elif s:
			_open("root:pause")
		else:
			get_tree().quit()
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if s and not save():
			_open("root:pause")
			return
		_quitting = true
		await music.shutdown()
		get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		field.orbit.cancel()
		controls.lock()
		if lan.active: lan.stop("Link closed while suspended.")
		link_panel.release_touch()
		couch.release()
		# Android can reclaim the process without sending a window close.
		touch.set_active(false)
		if s:
			if not paused():
				_open("root:pause")
			save(false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		field.orbit.cancel()
		controls.lock()
		if lan.active: lan.stop("Link closed on focus loss.")
		link_panel.release_touch()
		couch.release()
		_app_focused = false
		touch.set_active(false)
		if s and not paused() and not testing:
			_open("root:pause")
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_app_focused = true

func _touch_interaction_started() -> void:
	if not controls.touch or controls.gamepad:
		controls.gamepad = false
		controls.touch = true
		_apply()

func _volume_changed(bus: String, value: float) -> void:
	if bus not in ["master","music","effects","ambient"] or stack.is_empty() or stack.back() != "root:settings" or not is_finite(value):
		return
	var level := clampf(value,0.0,1.0)
	if is_equal_approx(controls.get(bus),level):
		return
	controls.set(bus,level)
	# A drag must not rebind input, rebuild the HUD or steal slider focus.
	music.mix(controls.master,controls.music,controls.effects,controls.ambient)
	if not controls.save_config(false):
		folio.message("Volume applies until exit. Local storage was unavailable.")

func _apply() -> void:
	touch.set_hearth(controls.action_left,controls.action_size,controls.action_opacity)
	couch.refresh()
	music.mix(controls.master,controls.music,controls.effects,controls.ambient)
	if touch.has_method("set_high_contrast"):
		touch.call("set_high_contrast",controls.high_contrast)
	controls.compact_touch = controls.touch and Touch.compact_window()
	folio.reduced = controls.reduced
	folio.set_touch_mode(controls.touch and not controls.gamepad)
	folio.set_gamepad_mode(controls.gamepad)
	backdrop.reduced = controls.reduced
	_keys = controls.names()
	field.touch_markers=touch_platform
	field.dungeon_zoom = 2.0 + controls.dungeon_view
	session.arena.set_ui(controls.text_scale,_keys)
	if s:
		actors.pilgrim_style = Pages.Cloak.safe(s.flags.get("pilgrim_style",0))
		s.flags.reduced = controls.reduced
		s.flags.assist = controls.assists
		hud.play(controls.text_scale,_keys,touch_platform)

func _title() -> void:
	_view_return.hide()
	field.orbit.cancel()
	lan.stop()
	link_panel.close()
	wayglass.close()
	couch.stop()
	_close_creator()
	_cancel_web_transfer()
	if _home_archive:
		archive = _home_archive
		pages.archive = archive
	stack.clear()
	folio.close()
	atlas.hide()
	_arena_note.hide()
	_note_seconds = 0.0
	_write_problem = ""
	s = null
	session.s = null
	build = ""
	field.hide()
	stage.hide()
	backdrop.show()
	backdrop.set_process(not controls.reduced)
	hud.show()
	_continue_preview = CopyBookmark.preview(archive)
	if _continue_preview.is_empty():_continue_preview=archive.continue_preview(_last_main_slot)
	hud.show_title(not _continue_preview.is_empty(),controls.text_scale,str(_continue_preview.get("location","")))
	hud.set_update_available(pages.update_available)

func _activate() -> void:
	touch.set_combat(false)
	_door_hold=0.0
	field.orbit.reset_view(true)
	s = session.s
	CopyBookmark.choose(_home_archive,archive,s)
	if archive == _home_archive:
		_last_main_slot = s.slot
	_last_save = s.elapsed
	_last_cell = Vector2i.MAX
	_last_location = ""
	_toast_location = ""
	backdrop.hide()
	backdrop.set_process(false)
	_apply()
	_resume(false)
	_target()
	_render(0)

func paused() -> bool:
	return s == null or not stack.is_empty() or atlas.visible or build != ""

func save(report: bool = true) -> bool:
	if not s:
		return false
	s.hp = clampf(s.hp,0.0,s.max_hp)
	s.stamina = clampf(s.stamina,0.0,s.max_stamina)
	var ok := archive.write(s)
	_write_problem = "" if ok else archive.error
	var note := archive.error
	if ok:
		_last_save = s.elapsed
		if report:
			note = "Record %02d saved and checked. " % s.slot + archive.warning
			music.cue("save")
	if note:
		if folio.visible:
			_receipt = note
			folio.message(note)
		elif s.mode == "arena":
			_note_seconds = 4.0
			_arena_note.text = note
			_arena_note.size.y = 0.0
			_arena_note.show()
		else:
			hud.toast(note)
	return ok

func _checkpoint() -> void:
	if s:
		save(false)

func _resume(clear_story: bool = true) -> void:
	nearby.hide()
	layout_editor.hide()
	field.orbit.cancel()
	_leave_link()
	wayglass.close()
	_close_creator()
	_cancel_web_transfer()
	if clear_story and s and s.flags.erase("resume_story"):
		_checkpoint()
	stack.clear()
	folio.close()
	atlas.hide()
	_rebind = ""
	_receipt = ""
	controls.lock()
	_ignore_pointer = false
	if s == null:
		_title()
	else:
		hud.visible = s.mode != "arena"
		_choice = 0
		_target()

func _open(route: String, replace: bool = false) -> void:
	_view_return.hide()
	field.orbit.cancel()
	if route == "root:settings" and not replace and not stack.has(route):
		_options_group = "Display"
	if route not in ["root:transfer","root:review_file"]:
		_cancel_web_transfer()
	if replace and not stack.is_empty():
		stack.pop_back()
	var index := stack.find(route)
	if index >= 0:
		stack.resize(index + 1)
	else:
		stack.append(route)
	if route == "root:updates" and _direct_updates() and _android_updates_enabled() and not pages.update_available and not _update_checker.checking() and not _update_download.busy() and _update_path.is_empty():
		_check_update()
		return
	_show()

func _show_notice(text: String) -> void:
	if s == null or not stack.is_empty() or atlas.visible:
		return
	_notice_message = text
	_open("notice:details")

func _close_creator() -> void:
	if is_instance_valid(creator):
		creator.hide()
		creator.queue_free()
		creator = null
		if backdrop.visible:
			backdrop.set_process(not controls.reduced)

func _creator_screen(editing: bool) -> void:
	folio.close()
	_close_creator()
	field.hide()
	stage.hide()
	_arena_note.hide()
	backdrop.set_process(false)
	var panel: Control = load("res://ui/creator.gd").new()
	creator = panel
	_interface.add_child(panel)
	panel.connect("begin",_begin_journey)
	panel.connect("worn",_wear_look)
	panel.connect("reroll",_roll_world)
	panel.connect("dismissed",_back)
	var look := Appearance.from_state(s) if editing else Appearance.normalize(_journey_look)
	panel.call("present",look,s.seed_value if editing else pages.world_seed,
		s.slot if editing else pages.slot,editing,controls.text_scale,controls.reduced)
	if editing:
		panel.stage._model.set_years(preload("res://community/household.gd").age(s))

func _roll_world() -> void:
	if stack.is_empty() or stack.back() != "root:journey":
		return
	var prior := pages.world_seed
	while prior == pages.world_seed:
		pages.world_seed = randi_range(1,2147483646)
	if is_instance_valid(creator):
		creator.call("set_seed_value",pages.world_seed)
	music.cue("ui")

func _begin_journey(level: int, look: Dictionary) -> void:
	if stack.is_empty() or stack.back() != "root:journey" or level not in [0,1,2]:
		return
	_journey_look = Appearance.normalize(look)
	_select("begin:"+str(level))

func _wear_look(look: Dictionary) -> void:
	if s == null or stack.is_empty() or stack.back() != "root:tailor":
		return
	var prior := s.flags.duplicate(true)
	Appearance.apply(s,look)
	if not save(false):
		for key: String in ["appearance","pilgrim_style"]:
			if prior.has(key):
				s.flags[key] = prior[key]
			else:
				s.flags.erase(key)
		if is_instance_valid(creator):
			creator.call("save_failed",archive.error)
			return
	else:
		actors.pilgrim_style = s.flags.pilgrim_style
	_back()

func _show() -> void:
	nearby.hide()
	layout_editor.hide()
	_leave_link()
	couch.release()
	wayglass.close()
	touch.set_active(false)
	if stack.is_empty():
		_resume()
		return
	hud.hide()
	controls.lock()
	var route: String = stack.back()
	if route=="root:touch_layout":
		folio.close()
		layout_editor.open_layout(controls.action_left,controls.action_size,controls.action_opacity,controls.text_scale)
		return
	if route=="root:nearby":
		folio.close()
		var choices:Array[Dictionary]=[]
		for a:Dictionary in targets:
			var title:=short_target(a,str(a.name))
			choices.append({"title":title,"action":_touch_verb(a),"anchor":a})
		if choices.size()<=1:
			_back()
			return
		nearby.present(field,choices,_choice,controls.text_scale)
		return
	if route in ["root:link","root:visitor"]:
		var visitor := route=="root:visitor"
		if not _lan_available() or visitor!=(s==null):
			_back()
			return
		folio.close()
		link_panel.present(lan,controls.text_scale,controls,visitor)
		return
	if route=="root:wayglass" and s:
		folio.close()
		wayglass.present(s,controls.text_scale,controls.touch,controls.gamepad)
		return
	if route in ["root:journey","root:tailor"]:
		_creator_screen(route == "root:tailor")
		return
	_close_creator()
	var group := route.get_slice(":",0)
	var page := route.trim_prefix(group + ":")
	var data: Dictionary
	if group == "root":
		if page == "updates" and _direct_updates():
			pages.update_checking = _update_checker.checking()
			pages.update_pending = _update_handoff and not _update_installer_opened
			if not pages.mac_updates:
				pages.update_retained = _update_download.retained_paths()
			pages.update_current_path = _update_path
			pages.update_installer_active = _update_installer_opened
		data = _file_review.panel() if route=="root:review_file" else pages.make(s,page)
		if route=="root:load" and not s and _continue_preview.has("folder"):
			data.body=""
			data.rows.push_front(pages._preview.row("resume_copy","Resume imported journey",_continue_preview.location,"book"))
		if route=="root:load" and not s and _lan_available():
			# Keep record numbers and the existing first saved journey in place.
			data.rows.insert(data.rows.size()-1,{"id":"go:root:visitor","label":"Join a friend",
				"detail":"Guide their lantern. No local record needed.","icon":"lantern"})
		if route=="root:pause" and s and s.mode!="arena":
			data.rows.insert(2,s.row("go:root:wayglass","Wayglass","Crossings, family, magic and research","waystone"))
			if s.mode=="room" and s.place=="moon_walk":
				data.rows.insert(2,s.row("do:leave","Call the shuttle","Return to the Observatory","moon"))
			# The handbook is on the Wayglass. Preserve the fourth position for
			# the existing controller shortcut to Your life here.
			data.rows = data.rows.filter(func(r: Dictionary)->bool:return r.id!="page:guide")
			if field.use_3d:
				if lan.active:
					data.rows.insert(4,s.row("go:root:link","Manage lantern","Disconnect or resume","lantern"))
				elif not touch_platform:
					data.rows.insert(4,s.row("local_ally","Return to solo" if couch.enabled else "Local co-op","Two players · One screen","lantern"))
				if data.rows.size()>9:
					data.rows = data.rows.filter(func(r: Dictionary)->bool:return r.id!="go:beyond:chronicle")
		if route=="root:systems":
			data.rows.append(s.row("go:beyond:chronicle","The Chronicle","","book"))
			if _lan_available():
				data.rows.append(s.row("go:root:link","Lantern co-op","Local network or private relay · A friend guides the lantern","lantern"))
		if route=="root:rest" and Homelife.available(s):
			Homelife.decorate(s,data)
			if field.use_3d and s.flags.get("southbank",false) and s.near("bed"):
				data.rows.insert(1,s.row("do:daybreak","A morning in Haven","Wake at seven · Dress and make breakfast","bed"))
			data.beside_world = field.use_3d
			data.rows.insert(1,s.row("do:back_room","Cedar washroom","Rain cistern, shower and linen cupboard","door"))
			if preload("res://journey/waterworks.gd").can_wash(s):
				data.rows.insert(1,s.row("go:water:wash","Use the washbasin","","well"))
			data.rows.insert(1,s.row("go:family:home","By the fireside","","heart"))
		if page == "settings":
			data.section = _options_group
		if data.get("settings",false):
			data.update_available = pages.update_available
	elif group == "notice":
		data = {"title":"Message","body":_notice_message,"rows":[]}
	else:
		data = session.modules[group].panel(s,page)
	if route=="mark:lessons":
		data.body = str(data.get("body","")).replace("[Cast]",str(_keys.get("imprint","Imprint")))
	if route in ["science:signal","expedition:telescope"]:
		Session.Watch.offer(s,data)
	if route in ["science:desk","science:lab","root:systems","story:journal"]:
		var at_desk := route=="science:lab" and s.near("research_lab")
		data.rows.append(s.row("go:posts:desk" if at_desk else "go:posts:feed","Skyline terminal" if at_desk else "Wayglass messages","News and letters","journal"))
	if s:
		if route in ["root:systems","root:guide"]:
			data.rows.push_front(s.row("go:root:movement","Movement","Run, jump or take cover","lightning"))
		if route=="school:campus" and Session.Crossings.can_depart(s):
			data.rows.append(s.row("do:cross:academy","Walk to class","Practice at the training dummy","book"))
		if route in ["root:systems","family:home","social:town"]:
			data.rows.append(s.row("go:party:friends","Travelling party","Invite a second friend","heart"))
		if route=="social:npc:marcus":
			data.rows.append(s.row("go:school:campus","Haven Academy","Practice with a teacher","book"))
		if route=="social:npc:elena" and Session.Crossings.can_depart(s):
			data.rows.append(s.row("do:cross:clinic","Visit the infirmary","","poultice"))
		if route in ["root:systems","root:fallen","root:guide"]:
			data.rows.append(s.row("go:clinic:field","Check injuries","Treat sprains and reedlight","poultice"))
		if route in ["story:altar","story:renewal","social:npc:eldric"] and (s.near("altar") or s.near("eldric")):
			data.rows.append(s.row("go:covenant:altar","Say a prayer","","mark"))
		if route=="story:water" and preload("res://journey/waterworks.gd").near_well(s):
			data.rows.append(s.row("go:water:well","Draw a household pail","","gear"))
			if field.use_3d:data.beside_world=true
		if group in ["water","pantry","family","stable"] and field.use_3d and (route!="family:evening" or (s.mode=="room" and s.place=="home")):
			if route=="family:evening":
				data.erase("vignette")
				data.erase("portrait")
			data.beside_world = true
	if s and field.use_3d:
		if group=="expedition" and s.place=="rainmarket" and page.begins_with("market_") and s.near(page):
			data.beside_world=true
		if KitchenStage.active(s,route):
			data.beside_world = true
		elif route=="puzzle:shrine" and s.place=="dungeon0" and not session.world.lookup("shrine").is_empty():
			data.bank_view = true
	if group == "story":
		var chapter := session.story.resume_page(s,page)
		if chapter and chapter != str(s.flags.get("resume_story","")):
			s.flags.resume_story = chapter
			_checkpoint()
	if route == "social:npc:marcus" and Session.Community.can_spar(s):
		data.rows.append(s.row("do:rematch:marcus","Spar with Marcus","First to two guard breaks.","gear"))
	if s:
		while not s.messages.is_empty():
			_receipt = s.messages.pop_front()
	if _write_problem:
		_receipt = _write_problem
	elif OS.has_feature("web") and route in ["story:intro","root:pause","root:quit"] and archive.warning:
		_receipt = archive.warning
	if route == "social:tavern" and s and s.mode=="room" and s.place=="tavern":
		data["beside_world"] = true
	if route=="root:pause" and s:
		data.hearth_day=s.day
		data.hearth_minute=s.minute
		data.hearth_place=hud._heading if hud._heading!="" else Session.REGIONS[s.region]
		data.hearth_arena=s.mode=="arena"
	folio.open_panel(route,data,controls.text_scale,_receipt)
	_receipt = ""

func _back() -> void:
	_cancel_web_transfer()
	music.cue("ui")
	if not stack.is_empty() and stack.back() == "root:updates":
		_install_after_download = false
	if _rebind:
		_rebind = ""
		_show()
		return
	if stack.size() <= 1:
		_resume()
	else:
		stack.pop_back()
		_show()

func _dispatch(code: String, replace: bool = false) -> void:
	if code.begins_with("go:"):
		_open(code.trim_prefix("go:"),replace)
	elif code.begins_with("page:"):
		_open(str(stack.back()).get_slice(":",0)+":"+code.trim_prefix("page:"),replace)
	elif code.begins_with("do:"):
		_command(code.trim_prefix("do:"))
	elif code == "close":
		_resume()
	elif code == "back":
		_back()
	elif not stack.is_empty():
		_show()

func _settings_tab(section: String) -> void:
	# The tab strip is a single navigation level. Leaving the optional hardware
	# keyboard page must also remove its parent before changing sections.
	if section not in Folio.SettingsPanel.GROUPS or stack.is_empty() or stack.back() not in Folio.SETTINGS_ROUTES:
		return
	_rebind = ""
	if stack.back() == "root:keys_keyboard" and stack.size() > 1 and stack[-2] == "root:keys":
		stack.pop_back()
	var route := "root:settings"
	match section:
		"Controls": route = "root:keys"
		"Update": route = "root:updates"
		_: _options_group = section
	if route != "root:updates":
		_install_after_download = false
	_open(route,true)

func _select(id: String) -> void:
	if stack.is_empty():
		return
	if id=="touch_layout" and stack.back()=="root:pause":
		_open("root:touch_layout")
		return
	if id.begins_with("settings_tab:"):
		music.cue("ui")
		_settings_tab(id.trim_prefix("settings_tab:"))
		return
	if _rebind:
		return
	music.cue("ui")
	var route: String = stack.back()
	if id=="skywatch:start" and route in ["science:signal","expedition:telescope"]:
		if Session.Watch.start(s): _resume()
		return
	var group := route.get_slice(":",0)
	if id in ["close","back"] or id.begins_with("go:") or id.begins_with("page:") or id.begins_with("do:"):
		_dispatch(id)
	elif group == "root":
		_root(id)
	else:
		var result: String
		if route == "eco:fish" and id.begins_with("line:"):
			var cast: Dictionary = s.flags.eco.cast
			var fish: String = cast.get("species","")
			var pool: Vector2i = cast.get("p",Vector2i.ZERO)
			var caught: int = s.flags.eco.log.get(fish,{}).get("caught",0)
			result = session.eco.act(s,id)
			if int(s.flags.eco.log.get(fish,{}).get("caught",0)) > caught:
				field.angling.landed(pool,fish)
		else:
			if group=="craft" and Session.HavenDay.locked(s) and id.get_slice(":",0) in ["make","eat"]:
				_resume()
				hud.toast("Finish the current action first.")
				return
			if group=="craft" and id.begins_with("eat:") and id!="eat:poultice" and Nutrition.eat_phase(s)>=0.:
				folio.message("Finish this bite first.")
				return
			var exchange := group == "social" and id.begins_with("cash:")
			var quote: int = s.social.market.rev if exchange else -1
			var changing_kit := group == "craft" and id.get_slice(":",0) in ["gear-equip","gear-unequip"]
			var kit: Dictionary = s.craft.gear if changing_kit else {}
			var weapon: String = kit.get("equipped_weapon","")
			var armor: String = kit.get("equipped_armor","")
			result = session.modules[group].act(s,id)
			var crafted := group == "craft" and id.begins_with("make:") and result == "back"
			var equipped: bool = changing_kit and (kit.equipped_weapon != weapon or kit.equipped_armor != armor)
			if (exchange and s.social.market.rev != quote) or crafted or equipped or result == "plot_changed":
				_checkpoint()
			if group=="craft" and id.begins_with("eat:") and result=="back":
				# Successful meals begin in the world. Failed attempts and
				# medicine leave the pack open.
				_resume()
				_checkpoint()
				return
			if result=="close" and ((group=="craft" and id.begins_with("kindling:")) or (group=="social" and id.begins_with("bar:") and id.get_slice(":",2)=="broth") or (group=="social" and id.begins_with("coppice:"))):
				_checkpoint()
		if (group in ["street","family","water","stable","school","science","expedition","clinic","bath","party","posts"] and result!="do:shift") or (group=="covenant" and id.begins_with("vow:")) or (group=="pantry" and result=="page:store"):
			_checkpoint()
		if group=="social" and id.begins_with("blade:") and result=="close":
			_checkpoint()
		if group == "story" or (group=="mark" and id.begins_with("lesson:")) or (group == "social" and id.begins_with("remember:")) or (group == "mines" and id.get_slice(":",0) in ["pledge","keep","share","refund"]) or (group == "beyond" and (id.begins_with("shadow:") or id == "shadow_research")):
			_checkpoint()
		_dispatch(result,true)

func _cancel_web_transfer() -> void:
	_file_review.clear()
	if _transfer_mode == "web_import":
		_transfer_mode = ""
		_web_transfer.cancel_pending()
	elif _transfer_mode in ["android_import", "android_export", "single_file", "export_record", "import_record"]:
		_transfer_mode = ""
		if _transfer_dialog:
			_transfer_dialog.hide()

func _web_transfer_selected(bytes: PackedByteArray) -> void:
	if _transfer_mode != "web_import" or s != null or stack.is_empty() or stack.back() != "root:transfer":
		return
	_transfer_mode = ""
	_compare_file(bytes)

func _compare_file(bytes: PackedByteArray) -> void:
	_receipt = _file_review.stage(bytes,archive)
	if _receipt.is_empty():
		_open("root:review_file")
	else:
		_show()

func _web_transfer_failed(reason: String) -> void:
	if _transfer_mode == "web_import":
		_transfer_mode = ""
		_receipt = reason
		if not stack.is_empty() and stack.back() == "root:transfer":
			_show()

func _web_transfer_cancelled() -> void:
	if _transfer_mode == "web_import":
		_transfer_mode = ""
		_receipt = "File selection cancelled."
		if not stack.is_empty() and stack.back() == "root:transfer":
			_show()

func _transfer_android_export_ready() -> bool:
	var checked := Transfer.new()
	if checked.read_record(_transfer_source,_transfer_slot).is_empty():
		_transfer_mode = ""
		_receipt = checked.error
		return false
	return true

static func _transfer_should_hide_keyboard(platform: String, operation: String, focus: Control) -> bool:
	return platform == "Android" and operation in ["android_import", "android_export"] and not (focus is LineEdit or focus is TextEdit)

func _hide_transfer_keyboard(operation: String) -> void:
	if _transfer_should_hide_keyboard(OS.get_name(),operation,get_viewport().gui_get_focus_owner()):
		DisplayServer.virtual_keyboard_hide()

func _transfer_dialog_cancelled() -> void:
	var op := _transfer_mode
	_transfer_mode = ""
	if op in ["android_import", "android_export"]:
		_hide_transfer_keyboard.call_deferred(op)

func _transfer_file_selected(uri: String) -> void:
	if _transfer_mode not in ["android_import", "android_export", "single_file"]:
		return
	if s != null or stack.is_empty() or stack.back() != "root:transfer":
		_transfer_mode = ""
		return
	var op := _transfer_mode
	_transfer_mode = ""
	if op=="single_file":
		var clean:=uri.simplify_path()
		if OS.has_feature("mobile") or OS.has_feature("web") or not uri.is_absolute_path() or clean!=uri or uri.get_extension().to_lower()!="edilas" or uri.contains("://"):
			_receipt="Choose an exported .edilas file."
			_show()
			return
	else:
		_hide_transfer_keyboard.call_deferred(op)
	if op!="single_file" and not uri.begins_with("content://"):
		_receipt = "Android picker did not return a document. Nothing was transferred."
		_show()
		return
	var transfer := Transfer.new()
	if op in ["android_import","single_file"]:
		var input := FileAccess.open(uri,FileAccess.READ)
		if input == null:
			_receipt = "Document cannot be read."
		elif input.get_length() < 1 or input.get_length() > Archive.LIMIT:
			input.close()
			_receipt = "Document is empty or exceeds the save size limit."
		else:
			var length := input.get_length()
			var bytes := input.get_buffer(length)
			var read_ok := bytes.size() == length and input.get_error() == OK
			input.close()
			if read_ok:
				_compare_file(bytes)
				return
			_receipt = "Incomplete document read. Nothing was imported."
	else:
		var bytes := transfer.read_record(_transfer_source,_transfer_slot)
		if bytes.is_empty():
			_receipt = transfer.error
		else:
			# ACTION_CREATE_DOCUMENT supplies a newly created empty document.
			# Refuse nonempty or unreadable selections before opening with WRITE.
			var existing := FileAccess.open(uri,FileAccess.READ)
			if existing == null:
				_receipt = "Selected document cannot be checked. Nothing was written."
			elif existing.get_length() != 0:
				existing.close()
				_receipt = "Selected document is not empty. Nothing was written."
			else:
				existing.close()
				var output := FileAccess.open(uri,FileAccess.WRITE)
				if output == null:
					_receipt = "Cannot open the selected document for writing."
				else:
					var wrote := output.store_buffer(bytes)
					output.flush()
					var okay := wrote and output.get_error() == OK
					output.close()
					var check := FileAccess.open(uri,FileAccess.READ)
					if check == null:
						okay = false
					elif check.get_length() != bytes.size():
						check.close()
						okay = false
					else:
						okay = okay and check.get_buffer(bytes.size()) == bytes and check.get_error() == OK
						check.close()
					_receipt = "Export written and checked in the selected document." if okay else "Export could not be verified. Check the selected document."
	_show()

func _transfer_selected(folder: String) -> void:
	if _transfer_mode not in ["export_record","import_record"]:return
	var op := _transfer_mode
	_transfer_mode = ""
	if s!=null or stack.is_empty() or stack.back()!="root:transfer":return
	var id := Crypto.new().generate_random_bytes(12).hex_encode()
	var transfer := Transfer.new()
	if op == "export_record":
		var destination := folder.path_join("EDILAS-export-" + id)
		_receipt = "Export saved to " + destination if transfer.export_record(_transfer_source,_transfer_slot,destination) else transfer.error
		_show()
	elif op == "import_record":
		var bytes := transfer.read_export(folder)
		if bytes.is_empty():
			_receipt = transfer.error
			_show()
		else:
			_compare_file(bytes)

func _update_checked(result: Dictionary) -> void:
	pages.update_status = str(result.get("message","Update check failed."))
	_update_candidate = result.duplicate(true) if result.get("state", "") == "available" else {}
	pages.update_available = not _update_candidate.is_empty()
	hud.set_update_available(pages.update_available)
	if not stack.is_empty() and stack.back() == "root:updates":
		_show()

func _play_store_enabled() -> bool:
	return OS.has_feature("edilas_play")

func _preview_build() -> bool:
	return OS.has_feature("edilas_preview")

func _direct_updates() -> bool:
	return not _preview_build() and not _play_store_enabled()

func _android_updates_enabled() -> bool:
	return OS.has_feature("android")

func _mac_updates_enabled() -> bool:
	return OS.get_name() == "macOS" and not _android_updates_enabled()

func _mac_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version",""))

func _open_release_page(url: String) -> Error:
	return OS.shell_open(url)

func _open_mac_update() -> void:
	if not pages.mac_updates or not pages.update_available or _update_checker.checking():
		return
	if stack.is_empty() or stack.back() != "root:updates":
		return
	var url := UpdateChecker.Release.mac_page(str(_update_candidate.get("mac_tag","")),_mac_version())
	if url.is_empty():
		pages.update_status = "Check for updates again."
	elif _open_release_page(url) != OK:
		pages.update_status = "Could not open GitHub in your browser. Try again."
	else:
		pages.update_status = "Download EDILAS-macOS.zip on GitHub. Save and quit, unzip it, then replace EDILAS.app in the same folder."
	_update_refresh()

func _release_source() -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string("res://updater/source.json"))

func _installed_update_code() -> int:
	var info: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://updater/build.json")) if FileAccess.file_exists("res://updater/build.json") else {}
	return int(info.get("android_version_code",0)) if info is Dictionary else 0

func _check_update() -> void:
	if not _direct_updates() or _update_checker.checking() or _update_download.busy() or not _update_path.is_empty():
		return
	_update_candidate.clear()
	pages.update_available = false
	hud.set_update_available(false)
	var source: Variant = _release_source()
	if source is not Dictionary:
		pages.update_status = "Release source configuration is invalid."
	elif str(source.get("owner", "")).is_empty() or str(source.get("repo", "")).is_empty():
		pages.update_status = "No official release source is configured."
	elif pages.mac_updates:
		var result: Dictionary = _update_checker.check_mac(str(source.owner),str(source.repo),_mac_version())
		pages.update_status = str(result.get("message","Update check failed."))
	elif not _android_updates_enabled():
		pages.update_status = "Game updates are available on Mac and Android."
	else:
		var result: Dictionary = _update_checker.check(str(source.owner),str(source.repo),_installed_update_code())
		pages.update_status = str(result.get("message","Update check failed."))
	_update_refresh()

func _update_refresh() -> void:
	if not stack.is_empty() and stack.back() == "root:updates":
		_show()

func _update_downloaded(result: Dictionary) -> void:
	pages.update_downloading = false
	pages.update_status = str(result.get("message", "Update download failed."))
	if result.get("state", "") == "ready":
		_update_path = str(result.get("path", ""))
		pages.update_downloaded = not _update_path.is_empty()
	var open_now: bool = _install_after_download and pages.update_downloaded and _app_focused and not stack.is_empty() and stack.back() == "root:updates"
	_install_after_download = false
	if open_now:
		_update_action("install_update")
		return
	_update_refresh()

func _update_installer_outcome(state: String, message: String) -> void:
	pages.update_status = message
	pages.needs_install_permission = state == "permission_required"
	_update_handoff = state == "installer_opened"
	_update_installer_opened = state == "installer_opened"
	_update_refresh()

func _update_action(action: String) -> void:
	if not _direct_updates():
		return
	match action:
		"download_update":
			if _update_candidate.is_empty() or _update_download.busy() or not _update_path.is_empty():
				return
			var source: Variant = _release_source()
			if source is not Dictionary:
				pages.update_status = "Release source configuration is invalid."
			else:
				# Android can close the game while the user reviews a permission.
				# Reuse only an exact match for the newly checked release.
				var owner := str(source.get("owner",""))
				var repo := str(source.get("repo",""))
				var version := int(_update_candidate.get("version",0))
				var url := str(_update_candidate.get("asset_url",""))
				var bytes := int(_update_candidate.get("asset_size",0))
				var digest := str(_update_candidate.get("sha256",""))
				var tag := str(_update_candidate.get("tag",""))
				if UpdateDownload.valid_request(owner,repo,version,url,bytes,digest,tag):
					var existing := _update_download.find_verified(bytes,digest)
					if existing != "":
						_download_version = version
						_install_after_download = true
						_update_downloaded({"state":"ready","path":existing,"message":"Verified the saved download."})
						return
				var result: Dictionary = _update_download.begin(owner,repo,version,url,bytes,digest,tag)
				pages.update_status = str(result.get("message", "Update download failed."))
				pages.update_downloading = result.get("state", "") == "downloading"
				if pages.update_downloading:
					_download_version = int(_update_candidate.version)
					_install_after_download = true
		"cancel_update":
			_update_download.cancel()
			_install_after_download = false
			pages.update_downloading = false
			pages.update_status = "Update download canceled."
		"install_update":
			if _update_path.is_empty() or _update_handoff:
				return
			pages.needs_install_permission = false
			if OS.has_feature("android") and s and not save(false):
				pages.update_status = "Could not save your journey. Retry after resolving the save error."
				_update_refresh()
				return
			var result: Dictionary = _update_installer.open_installer(_update_path,_download_version)
			pages.update_status = str(result.get("message", "Installer unavailable."))
			_update_handoff = result.get("state", "") == "pending"
		"discard_update":
			if _update_download.discard_retained(_update_path,_update_handoff):
				_update_path = ""
				pages.needs_install_permission = false
				pages.update_downloaded = false
				pages.update_status = "Downloaded update discarded."
			else:
				pages.update_status = "Cannot discard while an installer is using the file."
	_update_refresh()

func _load_main_record(slot: int, direct: bool = false) -> void:
	var origin:=archive
	if direct and _continue_preview.has("folder"):
		origin=CopyBookmark.open(_home_archive,_continue_preview)
		if not origin:
			_receipt="This copy changed. Choose it again under Transfer records."
			_open("root:load")
			return
	var loaded := origin.resume_preview(_continue_preview) if direct else origin.read_slot(slot)
	if not loaded:
		_receipt = origin.error
		_open("root:load")
		return
	_restore_record(origin,loaded)

func _restore_record(origin: Archive, loaded: State) -> void:
	archive=origin
	pages.archive=origin
	session.restore(loaded)
	_activate()
	hud.toast(archive.warning)
	if s.flags.has("resume_story") and s.mode != "arena":
		var saved_page := session.story.resume_page(s,str(s.flags.resume_story))
		if saved_page != "":
			_open("story:" + saved_page)

# A pressed row advances one step. A segment picks its exact value.
func _choice_index(id: String, current: int, count: int) -> int:
	if not id.contains(":"):
		return (current + 1) % count
	var choice := id.get_slice(":",1)
	if id.count(":") != 1 or not choice.is_valid_int() or str(int(choice)) != choice:
		return current
	var index := int(choice)
	return index if index >= 0 and index < count else current

func _root(id: String) -> void:
	var kind := id.get_slice(":",0)
	var value := id.get_slice(":",1)
	match kind:
		"recover":
			if s != null or stack.is_empty(): return
			var outcome: Dictionary = pages.recovery.act(archive, str(stack.back()), id)
			if outcome.has("state"):
				_restore_record(archive, outcome.state)
			elif outcome.has("route"):
				_open(outcome.route)
			elif outcome.has("error"):
				_receipt = outcome.error
				_open("root:load")
			return
		"posture":
			if s and stack.back()=="root:movement":
				_resume()
				Stance.choose(s,value)
			return
		"local_ally":
			if s and field.use_3d and not lan.active and stack.back()=="root:pause":
				var line:=couch.toggle(s,controls)
				_resume()
				hud.toast(line)
			return
		"home_decor":
			if not stack.is_empty() and stack.back()=="root:rest" and Homelife.change(s,id):
				_checkpoint()
				_show()
			return
		"play_store":
			if pages.play_updates and not stack.is_empty() and stack.back() == "root:updates":
				var opened := _open_release_page(PLAY_LISTING) == OK
				pages.update_status = "Check the listing for updates." if opened else "Could not open Google Play. Search for EDILAS in the Play Store."
				_update_refresh()
			return
		"source_settings":
			if not _direct_updates() or not pages.needs_install_permission or _update_path.is_empty() or _update_handoff or stack.is_empty() or stack.back() != "root:updates":
				return
			if _update_installer.show_source_settings():
				pages.update_status = "Return here and tap Open installer when ready."
			else:
				pages.update_status = "Open Install unknown apps in Android settings and choose EDILAS."
			_update_refresh()
			return
		"download_update", "cancel_update", "install_update", "discard_update":
			_update_action(kind)
			return
		"installer_closed":
			if not _update_installer_opened:
				return
			_update_installer_opened = false
			_update_handoff = false
			pages.update_status = "Installer marked closed. You may retry or discard the download."
			_update_refresh()
			return
		"discard_old_update":
			if not _direct_updates():
				return
			var old_path := "user://updates/" + value
			if _update_download.discard_retained(old_path,_update_handoff):
				pages.update_status = "Previous download discarded."
			else:
				pages.update_status = "Could not discard the download. Close the Android installer first."
			_update_refresh()
			return
		"check_update":
			_check_update()
			return
		"mac_update":
			_open_mac_update()
			return
		"confirm_copy","play_copy","play_here":
			if s!=null or stack.is_empty() or stack.back()!="root:review_file":return
			var choice := _file_review.choose(id,archive)
			if choice.has("state"):
				_restore_record(choice.archive,choice.state)
			elif choice.has("message"):
				_receipt=choice.message
				_back()
			return
		"single_file":
			if s!=null or stack.is_empty() or stack.back()!="root:transfer" or not _transfer_mode.is_empty() or OS.has_feature("mobile") or OS.has_feature("web"):return
			_transfer_mode="single_file"
			_transfer_dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE
			_transfer_dialog.filters=PackedStringArray(["*.edilas ; EDILAS"])
			_transfer_dialog.current_file=""
			_transfer_dialog.title="Choose an EDILAS save file"
			_transfer_dialog.popup_centered_ratio(0.8)
			return
		"import_record", "export_record", "export_branch":
			_transfer_dialog.clear_filters()
			if s != null or (OS.has_feature("mobile") and not OS.has_feature("android") and not OS.has_feature("web")):
				_receipt = "Manual transfer is unavailable here."
				_show()
			elif OS.has_feature("web"):
				if _transfer_mode == "web_import":
					_receipt = "A file selection is already open. Return to cancel it."
					_show()
					return
				var exporting := kind != "import_record"
				_transfer_source = value if kind == "export_branch" else archive._directory.trim_prefix("user://")
				_transfer_slot = int(id.get_slice(":",2)) if kind == "export_branch" else int(value) if kind == "export_record" else 1
				if exporting:
					var transfer := Transfer.new()
					var bytes := transfer.read_record(_transfer_source,_transfer_slot)
					if bytes.is_empty():
						_receipt = transfer.error
					elif _web_transfer.download(bytes):
						_receipt = "Download requested. Check your browser downloads."
					else:
						_receipt = "The browser download could not be requested."
					_show()
				else:
					_transfer_mode = "web_import"
					_web_transfer.pick()
			elif OS.has_feature("android") and not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
				_receipt = "This Android device does not offer a supported document picker."
				_show()
			else:
				var exporting := kind != "import_record"
				_transfer_mode = ("android_export" if exporting else "android_import") if OS.has_feature("android") else ("export_record" if exporting else "import_record")
				_transfer_source = value if kind == "export_branch" else archive._directory.trim_prefix("user://")
				_transfer_slot = int(id.get_slice(":",2)) if kind == "export_branch" else int(value) if kind == "export_record" else 1
				if OS.has_feature("android") and exporting and not _transfer_android_export_ready():
					_show()
					return
				_transfer_dialog.file_mode = (FileDialog.FILE_MODE_SAVE_FILE if exporting else FileDialog.FILE_MODE_OPEN_FILE) if OS.has_feature("android") else FileDialog.FILE_MODE_OPEN_DIR
				_transfer_dialog.current_file = "EDILAS-pilgrimage.edilas" if OS.has_feature("android") and exporting else ""
				_transfer_dialog.title = "Choose a document" if OS.has_feature("android") else ("Choose an export parent folder" if exporting else "Choose the folder containing pilgrimage.edilas")
				_transfer_dialog.popup_centered_ratio(0.8)
			return
		"resume_copy":
			if not s and stack.back()=="root:load" and _continue_preview.has("folder"):
				_load_main_record(_continue_preview.slot,true)
			return
		"open_transfer":
			if s != null or not value.begins_with("sync_branch_") or not value.is_valid_ascii_identifier():
				return
			var candidate := Archive.new(value,true)
			var branch_slot := int(id.get_slice(":",2))
			var loaded_branch := candidate.read_slot(branch_slot)
			if loaded_branch == null:
				_receipt = candidate.error
				_show()
				return
			_restore_record(candidate,loaded_branch)
			return
		"slot":
			pages.slot = int(value)
			_journey_look = Appearance.from_state(s) if pages.branch and s else Appearance.preset(0)
			pages.world_seed = randi_range(1,2147483646)
			_open("root:journey")
			return
		"begin":
			if stack.is_empty() or stack.back()!="root:journey" or value not in ["0","1","2"]:
				return
			if archive.occupied(pages.slot):
				_receipt = "Record already in use. Pick an empty one."
				_back()
				return
			if pages.branch and not save(false):
				if is_instance_valid(creator):
					creator.call("save_failed",archive.error)
				return
			session.begin(pages.slot,pages.world_seed,int(value),s if pages.branch else null,field.use_3d)
			Appearance.apply(session.s,_journey_look)
			session.s.flags.resume_story = session.story.resume_page(session.s,"intro")
			session.s.flags.assist = controls.assists
			session.s.flags.reduced = controls.reduced
			# One verified first generation, including the intro. Keep the draft
			# editable and the original session bound if storage is unavailable.
			if not archive.write(session.s):
				var reason := archive.error
				if s:
					session.restore(s)
				else:
					session.s = null
				if is_instance_valid(creator):
					creator.call("save_failed",reason)
				return
			_write_problem = ""
			_activate()
			_open("story:intro")
			return
		"load":
			_load_main_record(int(value))
			return
		"reroll":
			_roll_world()
			return
		"tailor":
			if s:
				_open("root:tailor")
			return
		"save":
			save()
			return
		"save_quit","discard":
			if id == "discard":
				_title()
			elif save(false):
				if OS.has_feature("web") and not OS.is_userfs_persistent():
					_open("root:temporary")
				else:
					_title()
			return
		"difficulty":
			if s == null or s.mode == "arena":
				return
			var level := _choice_index(id,s.difficulty,Pages.LEVELS.size())
			if level == s.difficulty:
				return
			s.difficulty = level
		"bind":
			if not controls.keys.has(value) or value == "pause":
				return
			_rebind = value
			folio.capture_key(value)
			return
		"reset_keys": controls.keys = Controls.DEFAULTS.duplicate()
		"font":
			var previous := Pages.SCALES.find(controls.text_scale)
			var index := _choice_index(id,previous,Pages.SCALES.size())
			if index == previous:
				return
			controls.text_scale = Pages.SCALES[index]
		"dungeon_view":
			var index := _choice_index(id,controls.dungeon_view,Controls.DUNGEON_VIEWS.size())
			if index == controls.dungeon_view:
				return
			controls.dungeon_view = index
		"motion": controls.reduced = not controls.reduced
		"contrast": controls.high_contrast = not controls.high_contrast
		"hints":
			if not s:
				return
			s.flags.hints = not s.flags.get("hints",true)
		"assist": controls.assists = not controls.assists
		"sound": return # Sliders supply their own continuous values.
	if kind in ["font","dungeon_view","motion","contrast","reset_keys","assist"]:
		_settings()
	_show()

func _settings() -> void:
	if not controls.save_config():
		_receipt = "Settings apply until exit. Local storage was unavailable."
	_apply()

func _command(id: String) -> void:
	var kind := id.get_slice(":",0)
	var value := id.get_slice(":",1)
	_resume()
	match kind:
		"land":
			if not session.land_on_lys():hud.toast("Dock at Lys and finish Skywatch before landing.")
			_target()
			_render(0)
		"back_room":
			session.back_room()
			_target()
		"cross":
			if not session.cross(value):
				hud.toast("Return to Haven and leave combat to cross.")
			_target()
			_render(0)
		"shift":
			if s.mode=="room" and s.place=="skyline" and s.near("tram"):
				session.spend_time(60,true)
				s.flags.crossing_tram=s.day
				s.notify("Tram shift complete · +18 gold")
				_checkpoint()
			elif s.mode=="room" and s.place=="rainmarket" and s.near("market_bus"):
				session.spend_time(60,true)
				s.flags.market_shift=s.day
				s.notify("Platform shift complete · +12 gold")
				_checkpoint()
		"exit": session.leave()
		"home": session.go_home()
		"daybreak":
			if s.mode=="room" and s.place=="home" and s.near("bed") and s.flags.get("southbank",false):
				session.rest(true)
				field.orbit.reset_view(true)
				_choice=0
				_target()
		"sleep":
			if s.near("bed") or s.near("hearth"):
				session.rest()
		"boss", "rematch": session.fight(value,kind == "rematch")
		"retry":
			var origin: Dictionary = s.travel.encounter
			session.fight(origin.boss,origin.again)
		"leave":
			if s.mode == "arena":
				if s.arena.get("state","") != "death":
					session._resolve_match("lost")
					_checkpoint()
			else:
				session.leave()
		"shadow_world": session.enter_shadow_world()
		"depth": session.descend(int(value))
		"enter": session.enter(value)
		"build":
			if s.mode == "field" and not s.battle.get("aggro",false):
				build = value
				cursor = Vector2i(s.pos.round())+Vector2i(s.facing.round())
				_preview()
			else:
				hud.toast("Build outdoors, clear of combat.")
		"map": _map()

func _dungeon_objective(track:String) -> String:
	var objective := "Find the shrine" if track == "shrine" else "Reach the stairs"
	if track == "shrine" and s.place == "dungeon0" and s.floor_no == 2 and session.puzzle._rule(s) == 1:
		objective = "Open the three drains"
	if track == "stairs" and s.difficulty > 0 and not session.combat.cleared(s):
		objective = "Defeat one foe to open the stairs"
	if session.beyond.status(s) != "":
		objective += "   ·   " + session.beyond.status(s)
	return objective

func _map() -> void:
	_view_return.hide()
	field.orbit.cancel()
	touch.set_active(false)
	controls.lock()
	hud.hide()
	field.hide()
	var target_id := "shadow_exit" if s.mode == "shadow_field" else session.story.target(s)
	var objective := "Return through the gate at the crossroads" if s.mode == "shadow_field" else session.story.objective(s)
	if field.use_3d and s.mode=="dungeon":
		target_id="stairs" if session.puzzle.solved(s) else "shrine"
		objective=_dungeon_objective(target_id)
	atlas.open_map(s,session.world,target_id,objective,controls.text_scale,field.use_3d)

func _pin(id: String) -> void:
	_choice=0
	s.flags.pin = id
	_resume()

func _warp(id: String) -> void:
	_resume()
	session.warp(id)

func _preview() -> void:
	preview = session.craft.can_place(s,cursor,build)

func _place() -> void:
	if session.craft.place_block(s,cursor,build):
		_checkpoint()
	_preview()

func _target() -> void:
	if s == null or s.mode == "arena":
		targets.clear()
		target = {}
		_choice = 0
		_chosen_object = {}
		touch.set_target_count(0)
		return
	var cell := Vector2i(s.pos.round())
	if _last_cell != cell or _last_location != s.place:
		_choice = 0
		_last_cell = cell
		_last_location = s.place
	targets = session.candidates()
	touch.set_target_count(targets.size())
	# Turning can change the proximity order without leaving the cell.
	# Keep the deliberately chosen object until it leaves reach.
	if _choice != 0 and not _chosen_object.is_empty():
		var index := targets.find(_chosen_object)
		_choice = maxi(0,index)
	target = targets[_choice % targets.size()] if targets.size() else {}
	_chosen_object = target if _choice != 0 else {}

func _save_hand_layout(left:bool,percent:int,opacity:int)->void:
	var old:=[controls.action_left,controls.action_size,controls.action_opacity]
	controls.action_left=left
	controls.action_size=percent
	controls.action_opacity=opacity
	if not controls.save_config(false):
		controls.action_left=old[0]
		controls.action_size=old[1]
		controls.action_opacity=old[2]
		_receipt="Could not save touch settings. Check available storage."
	_apply()
	_back()

func _walk_action(a:Dictionary)->bool:
	if not field.use_3d:return false
	if a.id=="dungeon0" and s.mode=="field" and s.story.arrivals.has(0) and s.unlocked==0 and int(s.travel.get("floor:dungeon0",1))==1:
		hud.toast("Walk between the rails to descend.")
		return true
	if a.id=="exit" and MineWalk.first(s):
		hud.toast("Follow the rising rails back to daylight.")
		return true
	return false

func _touch_verb(a:Dictionary)->String:
	if a.id=="dungeon0" and s.story.arrivals.has(0) and s.unlocked==0:
		return "Mine lift" if s.travel.get("floor:dungeon0",1)>1 else "Mine path"
	if a.id=="exit" and MineWalk.first(s):return "Way out"
	match a.id:
		"well":return "Draw water" if not s.story.get("water",false) or session.water.stage(s)==0 else "Use well"
		"home":return "Enter farmhouse"
		"hearth":return "Use hearth" if s.story.get("ember",false) else "Take ember"
		"workbench":return "Use bench"
		"bed":return "Rest"
		"exit":return "Leave"
		"tree":return session.eco.timber.label(s)
		"stairs":return "Descend"
	var label:=short_target(a,str(a.name))
	match a.kind:
		"npc":return "Talk to "+label.get_slice("  ",0).get_slice(" •",0)
		"dungeon":return "Enter "+label
	return label

func _hearth_request(id:String)->void:
	if not s or paused() or Session.HavenDay.locked(s):return
	if id=="nearby":
		_target()
		if targets.size()>1:_open("root:nearby")
		return
	if id in ["pause","inventory"]:_action(id)

func _pick_confirmed(chosen:Dictionary)->void:
	if stack.is_empty() or stack.back()!="root:nearby":return
	var candidate:Dictionary={}
	for a:Dictionary in session.candidates():
		if a.id==chosen.id and a.kind==chosen.kind and a.p==chosen.p:
			candidate=a
			break
	_resume()
	if candidate.is_empty() or Session.HavenDay.locked(s):
		hud.toast("Out of reach")
		return
	touch.set_combat(false)
	_target()
	_choice=targets.find(candidate)
	if _choice<0:
		_choice=0
		return
	target=targets[_choice]
	_chosen_object=target
	if not _walk_action(target):_dispatch(session.eco.timber.use(session,target))

func _action(id: String) -> void:
	if not stack.is_empty() or atlas.visible:
		return
	if s == null:
		if id == "continue" or id in Pages.LINKS:
			music.cue("ui")
		if id == "continue":
			var slot := int(_continue_preview.get("slot",0))
			if slot > 0:
				_load_main_record(slot,true)
			else:
				_open("root:load")
		elif id in Pages.LINKS:
			_dispatch(Pages.LINKS[id])
		return
	if id == "eat_quick":
		if not paused() and not Session.HavenDay.locked(s) and s.mode != "arena" and Nutrition.eat_best(s):
			_checkpoint()
		return
	if build:
		if id == "interact":
			_place()
			return
		build = ""
		controls.lock()
		if id in ["pause","build"]:
			return
	if s.mode == "arena" and id not in ["pause","quick"]:
		return
	match id:
		"interact":
			if Session.HavenDay.locked(s):return
			if Session.Watch.interact(s):
				_checkpoint()
				return
			_target()
			if not target.is_empty() and not _walk_action(target):
				_dispatch(session.eco.timber.use(session,target))
		"next":
			_target()
			if targets.size()>1:
				_choice = (_choice+1)%targets.size()
				target = targets[_choice]
				_chosen_object = target if _choice else {}
				_teach_control("next")
		"map": _map()
		"quick": save()
		_:
			if Pages.LINKS.has(id):
				_dispatch(Pages.LINKS[id])

func _allow_orbit() -> bool:
	return field.use_3d and _app_focused and not paused() and s.mode!="arena" and not folio.visible and not link_panel.visible and not wayglass.visible

func _orbit_capture(event: InputEvent) -> bool:
	var orbit := field.orbit
	var bounds := get_viewport().get_visible_rect().size
	if event is InputEventScreenDrag and orbit.owns(event.index):
		orbit.slide(event.index,event.position,bounds)
		return true
	if event is InputEventScreenTouch and (not event.pressed or event.canceled) and orbit.owns(event.index):
		if orbit.end(event.index,event.position,event.canceled):
			_pick_near(event.position,false)
		return true
	if event is InputEventKey and event.keycode==KEY_HOME and event.pressed and not controls.keys.values().has(KEY_HOME):
		if not event.echo:orbit.reset_view()
		return true
	if not (couch.enabled and not couch.remote_control) and orbit.controller(event):
		if event is InputEventJoypadMotion and absf(event.axis_value)>orbit.DEAD_ZONE and not controls.gamepad:
			controls.gamepad=true
			controls.touch=false
			_apply()
		return true
	return orbit.pointer(event,bounds,false)

func _input(event: InputEvent) -> void:
	if nearby.visible or layout_editor.visible:return
	if touch.hearth_skills and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("ed_pause")):
		touch.close_skills()
		get_viewport().set_input_as_handled()
		return
	# A release over a GUI control must end a physical attack as well.
	if event is InputEventMouseButton and (not event.pressed or event.canceled):
		controls.pointer(event)
	if _quitting:
		return
	if link_panel.visible:
		if link_panel.shortcut(event):get_viewport().set_input_as_handled()
		return
	if couch.input(event,paused()):
		get_viewport().set_input_as_handled()
		return
	if wayglass.visible:
		if wayglass.shortcut(event): get_viewport().set_input_as_handled()
		return
	if event.is_pressed() and not event.is_echo():
		music.activate()
		var touch_input := event is InputEventScreenTouch
		var pad_input := event is InputEventJoypadButton
		var key_input := event is InputEventKey
		if touch_input or pad_input or key_input:
			if controls.gamepad != pad_input or controls.touch != touch_input:
				controls.gamepad = pad_input
				controls.touch = touch_input
				_apply()
				if not stack.is_empty() and stack.back() == "root:keys" and _rebind.is_empty():
					# A new input device changes the visible controls in place.
					_show()
	if _allow_orbit() and _orbit_capture(event):
		get_viewport().set_input_as_handled()
		return
	if s and not Session.HavenDay.locked(s) and not paused() and s.mode!="arena" and event is InputEventKey and event.pressed and not event.echo and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
		if not controls.keys.values().has(event.keycode) and (MOVES.has(event.keycode) or event.keycode==KEY_L):
			if event.keycode==KEY_L:
				_open("root:wayglass")
			else:
				Stance.choose(s,MOVES[event.keycode])
			get_viewport().set_input_as_handled()
			return
	if is_instance_valid(creator) and creator.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ed_pause"):
			get_viewport().set_input_as_handled()
			_back()
		return
	if atlas.visible:
		if event.is_action_pressed("ed_map"):
			_resume()
			get_viewport().set_input_as_handled()
		return
	if _rebind and event is InputEventKey and event.pressed:
		get_viewport().set_input_as_handled()
		if event.echo:
			return
		if event.keycode == KEY_ESCAPE:
			_back()
			return
		if event.keycode in [KEY_NONE,KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_META,KEY_SHIFT,KEY_CTRL,KEY_ALT] or event.is_command_or_control_pressed():
			folio.message("Choose a different key. Back cancels.")
			return
		var previous: String = str(controls.keys.find_key(event.keycode)) if controls.keys.values().has(event.keycode) else ""
		if previous and previous != _rebind:
			_receipt = "Swapped %s and %s." % [_rebind.capitalize(),previous.capitalize()]
		controls.change(_rebind,event.keycode)
		_rebind = ""
		_settings()
		_show()
		return
	if folio.visible:
		if folio.shortcut(event):
			get_viewport().set_input_as_handled()
		return
	if not s:
		return
	if event is InputEventMouseButton and not event.pressed:
		_ignore_pointer = false
	if build:
		if event is InputEventMouseMotion and event.device!=InputEvent.DEVICE_ID_EMULATION:
			cursor = Vector2i(field.unproject(event.position).round())
			_preview()
		if event.is_action_pressed("ed_imprint"):
			session.craft.rotate(s)
			_preview()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("ed_touch_undo") or (event is InputEventJoypadButton and event.is_action_pressed("ed_switch")) or (event is InputEventKey and event.pressed and event.ctrl_pressed and event.keycode == KEY_Z):
			session.craft.undo(s)
			_preview()
			get_viewport().set_input_as_handled()
			return
		for name_id: String in ["up","left","down","right"]:
			if event.is_action_pressed("ed_"+name_id,true):
				cursor += {"up":Vector2i.UP,"down":Vector2i.DOWN,"right":Vector2i.RIGHT,"left":Vector2i.LEFT}[name_id]
				_preview()
				get_viewport().set_input_as_handled()
				return
	for a: String in ["interact","next","map","quick","inventory","gear","craft","build","journal","settlement","mark","pause"]:
		if event.is_action_pressed("ed_"+a):
			get_viewport().set_input_as_handled()
			_action(a)
			return

func _unhandled_input(event: InputEvent) -> void:
	if not s or not stack.is_empty() or folio.visible or atlas.visible or not _app_focused:
		return
	if _allow_orbit():
		# Waiting until GUI routing completes keeps map, prompt and toolbar
		# taps out of the camera gesture. Once captured, drags stay ours.
		if event is InputEventScreenTouch and event.pressed and not event.canceled:
			if touch.owns_point(event.position):return
			field.orbit.begin(event.index,event.position)
			get_viewport().set_input_as_handled()
			return
		if field.orbit.pointer(event,get_viewport().get_visible_rect().size,true):
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.pressed and not event.canceled:
		# Keep deliberate taps on nearby world objects. An emulated click
		# must never steer combat, place a block or fall through the pad.
		var synthetic := event.device == InputEvent.DEVICE_ID_EMULATION
		if synthetic and (field.use_3d or build or touch.owns_point(event.position)):return
		if not build and not synthetic:controls.pointer(event)
		if s.mode=="arena":return
		if build:
			if event.button_index == MOUSE_BUTTON_LEFT:
				cursor = Vector2i(field.unproject(event.position).round())
				_place()
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				_action("pause")
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			_pick_near(event.position,not synthetic)

func _pick_near(point_screen: Vector2, physical: bool) -> void:
	if Session.HavenDay.locked(s):return
	var nearest := 58.0
	var hit: Dictionary = {}
	var sign_id := ""
	if field.use_3d and s.mode=="room" and is_instance_valid(field._scene):
		sign_id = preload("res://pilgrimage3d/shop_signs.gd").pick(s.place,point_screen,field._scene.project)
	if sign_id!="" and physical: _ignore_pointer = true
	for a: Dictionary in targets:
		if sign_id!="":
			if a.kind=="district" and a.id==sign_id and s.near(sign_id):
				hit = a
				break
			continue
		var foot := field.project(Vector2(a.p))
		var door := field.interaction_point(a)
		var point: Vector2 = point_screen + Vector2(0,28)
		var distance := minf(point.distance_to(foot),point.distance_to(door))
		if field.use_3d and a.has("approach") and is_instance_valid(field._scene):
			# Accept a touch on the actual opening, from threshold to lintel.
			var lip:Vector2=field._scene.interaction(a)
			var head:Vector2=field._scene.project(lip,1.86)
			if field.get_viewport_rect().has_point(door) and head.is_finite():
				distance=minf(distance,point_screen.distance_to(Geometry2D.get_closest_point_to_segment(point_screen,door,head)))
		if distance < nearest:
			nearest = distance
			hit = a
	if not hit.is_empty():
		if physical:_ignore_pointer = true
		if not _walk_action(hit):_dispatch(session.eco.timber.use(session,hit))

func _teach_control(action:String)->void:
	if not controls.touch or not s or s.mode=="arena" or build or not s.flags.get("hints",true):return
	var flag:="learned_control_"+action
	if s.flags.get(flag,false):return
	var tip:=""
	match action:
		"switch":tip="Swap switches between weapons in your pack."
		"imprint":tip="Mark casts your spell. See Mark › Field magic."
		"next":tip="Next highlights another target. Confirm the named action."
		_:return
	s.flags[flag]=true
	hud.teach(tip)

# Hold the same direction through the threshold. The visible door and road
# stay in place. The controls keep their current ownership and lens heading.
func _threshold(dt:float,move:Vector2)->void:
	if field.use_3d and not paused() and MineWalk.step(session,move):
		_door_hold=0.
		_choice=0
		_chosen_object={}
		_target()
		return
	if not field.use_3d or s.mode=="arena" or paused() or s.battle.get("aggro",false) or s.battle.swing>0:
		_door_hold=0.0
		return
	var door:=""
	var large:bool=s.flags.get("southbank",false)
	if s.mode=="field" and move.length()>.12 and move.normalized().y<-.74:
		for id:String in ["home","tavern","shop"]:
			var building:=session.world.lookup(id)
			if building.is_empty():continue
			var offset:=s.pos-Vector2(building.p)
			if absf(offset.x)<.50 and offset.y>1.4 and offset.y<1.97:
				door=id
				break
	var entering:=door!=""
	var leaving:=s.mode=="room" and s.place in ["home","tavern","shop"] and absf(s.pos.x)<.5 and s.pos.y>(4.94 if large else 3.0) and move.length()>.12 and move.normalized().y>.74
	if not entering and not leaving:
		_door_hold=0.0
		return
	_door_hold+=dt
	if _door_hold<.24:return
	_door_hold=0.0
	if entering:
		session.enter(door)
		s.facing=Vector2.UP
	else:
		session.leave()
		s.facing=Vector2.DOWN
	if not large:
		field.orbit.reset_view(true)
		controls.lock()
	_choice=0
	_target()

func _physics_process(dt: float) -> void:
	if _quitting:
		return
	if paused():
		return
	var move := controls.motion()
	if s.mode != "arena":
		if field.use_3d:
			move=touch.travel_axis(move)
		move = field.direction(move)*minf(1.,move.length())
	var aim := field.aim_at(s.pos, get_viewport().get_mouse_position())
	var click := not _ignore_pointer and get_viewport().gui_get_hovered_control() == null
	var command := controls.read(move,aim,click)
	if Session.Bath.bathing(s): command={"move":Vector2.ZERO}
	couch.step(s,field,dt)
	if command.get("switch",false):_teach_control("switch")
	if command.get("imprint",false):_teach_control("imprint")
	s.set_meta(&"listener_right", Vector2.RIGHT if s.mode == "arena" else field.direction(Vector2.RIGHT))
	var response := session.step(dt,command)
	if response.is_empty():_threshold(dt,command.get("move",Vector2.ZERO))
	session.eco.timber.step(session,dt)
	if s.mode != "arena" and Engine.get_physics_frames() % 15 == 0 and hud.quiet():
		var line := Guide.cue(s,_keys,controls.gamepad,controls.touch,field.use_3d)
		if line:
			hud.toast(line)
	if response != "":
		_dispatch(response)
	if s.elapsed - _last_save >= 120.0 and not s.battle.get("aggro", false):
		_last_save = s.elapsed
		_checkpoint()

func _process(dt: float) -> void:
	if _quitting:
		return
	if lan.active:
		if link_panel.guest_controls():
			var stick:Vector2=link_panel.touch_axis()
			var taps:int=link_panel.touch_buttons()
			if stick.is_zero_approx():
				stick=Input.get_vector("ed_left","ed_right","ed_up","ed_down")
			lan.feed(stick,controls.held("attack") or (taps&1)!=0,controls.held("guard") or (taps&2)!=0)
		lan.poll(s,couch,paused())
	if link_panel.visible:link_panel.refresh()
	if pages.update_downloading and not stack.is_empty() and stack.back() == "root:updates" and is_instance_valid(folio.content):
		var progress := folio.content.get_node_or_null("DownloadProgress") as ProgressBar
		if progress:
			progress.value = _update_download.progress_percent()
	var compact_input := controls.touch and Touch.compact_window()
	if controls.compact_touch != compact_input:
		_apply()
	music.update(s,not stack.is_empty() or atlas.visible)
	touch.set_arena_mode(s!=null and s.mode=="arena")
	touch.set_build_mode(not build.is_empty())
	touch.set_active(touch_platform and _app_focused and s != null and stack.is_empty() and not atlas.visible and not Session.HavenDay.locked(s))
	if s:
		_render(dt)

static func short_target(candidate:Dictionary,fallback:String)->String:
	match candidate.id:
		"home":return "Farmhouse"
		"well":return "Haven’s well"
		"hearth":return "Hearth"
		"workbench":return "Joiner’s bench" if candidate.get("name","").contains("Joiner") else fallback
	return fallback

func _draw_arena() -> void:
	if s and s.mode == "arena":
		session.arena.draw(stage,s,get_viewport().get_visible_rect().size,actors,controls.reduced)

func _render(dt: float) -> void:
	if is_instance_valid(creator) and creator.visible:
		return
	if _allow_orbit():
		if couch.enabled and not couch.remote_control:field.orbit.cancel_pad()
		field.orbit.advance(dt,controls.reduced)
		# Close inspection must never obscure an ambush.
		if s.battle.get("aggro",false):
			field.orbit.zoom=minf(field.orbit.zoom,1.68)
			field.orbit.target_zoom=minf(field.orbit.target_zoom,1.68)
	else:
		field.orbit.cancel()
	# Shrine-completion guidance belongs only to the floor where it was issued.
	var location := "%s|%s|%d" % [s.mode,s.place,s.floor_no]
	if _toast_location != "" and location != _toast_location:
		var old_hint := "The seal opens. Find the stairs."
		while s.messages.has(old_hint):
			s.messages.erase(old_hint)
		hud.dismiss_toast(old_hint)
	_toast_location = location
	if atlas.visible:
		return
	var solo := s.mode == "arena"
	var free := stack.is_empty() and not atlas.visible
	stage.visible = solo
	_note_seconds = maxf(0.0,_note_seconds-dt)
	_arena_note.visible = solo and _note_seconds > 0.0 and free
	field.visible = not solo
	var close: bool = field.use_3d and not solo and free and build.is_empty() and field.orbit.zoom>=3.72 and not s.battle.get("aggro",false)
	hud.visible = not solo and free and not close
	_view_return.visible = close
	if close:
		var safe := Touch.safe_bounds(get_viewport().get_visible_rect().size)
		var scale_ui := maxf(1.0,controls.text_scale)
		var edge := 192.0 if touch.compact_mode() else 108.0 if touch_platform else 48.0
		_view_return.add_theme_font_size_override("font_size",roundi(maxf(18.0*scale_ui,edge*0.225)))
		_view_return.size=Vector2(maxf(edge*1.75,136*scale_ui),edge)
		_view_return.position=Vector2(safe.end.x-14-_view_return.size.x,safe.position.y+14)
	if solo:
		hud.relief.hide()
		session.arena.present_3d(stage,s,get_viewport().get_visible_rect().size,controls.reduced,field.use_3d)
		stage.queue_redraw()
		return
	if free:
		_target()
	var fishing: bool = not stack.is_empty() and stack.back() == "eco:fish" and folio.visible
	var sheet := str(stack.back()) if not stack.is_empty() and folio.visible else ""
	field.kitchen_route = sheet if field.use_3d and KitchenStage.active(s,sheet) else ""
	field.market_focus = Vector2.INF
	if field.use_3d and s.place=="rainmarket" and sheet.begins_with("expedition:market_"):
		var station_id:=sheet.get_slice(":",1)
		var stop:=session.world.lookup(station_id)
		if not stop.is_empty() and s.near(station_id):
			field.market_focus=Vector2(stop.p)
	field.kitchen_dt = dt
	var first_draw := sheet=="story:water" and preload("res://journey/waterworks.gd").near_well(s)
	field.water_route = sheet if field.use_3d and (first_draw or sheet.begins_with("water:")) else ""
	field.water_dt = dt
	field.pantry_open = field.use_3d and sheet.begins_with("pantry:") and preload("res://craft/pantry.gd").available(s)
	field.family_open = field.use_3d and sheet.begins_with("family:") and s.mode=="room" and s.place=="home"
	field.evening_open = field.family_open and sheet=="family:evening"
	field.yard_open = field.use_3d and sheet.begins_with("stable:") and Session.Paddock.near_yard(s)
	field.bedside = sheet=="root:rest" and field.use_3d and Homelife.available(s)
	field.angling.update(s,fishing,dt)
	field.valve_board = not stack.is_empty() and stack.back() == "puzzle:shrine" and folio.visible and folio._source_data.get("bank_view",false)
	field.service_board = not stack.is_empty() and stack.back()=="social:tavern" and folio.visible and folio._source_data.get("beside_world",false)
	field.update_service(s,dt)
	field.update_valves(s,dt,controls.reduced)
	if field.market_focus.is_finite() or fishing or field.valve_board or field.service_board or field.bedside or field.pantry_open or field.family_open or field.yard_open or not field.water_route.is_empty() or not field.kitchen_route.is_empty():
		var edge := folio.book.position
		var viewport_size := get_viewport().get_visible_rect().size
		field.interaction_center = Vector2(edge.x,viewport_size.y)*0.5 if viewport_size.x >= viewport_size.y else Vector2(viewport_size.x,edge.y)*0.5
		if folio.book.has_method("scene_center"):
			field.interaction_center=folio.book.scene_center()
	if field.use_3d and is_instance_valid(field._scene) and is_instance_valid(field._scene._cast):
		var direct_touch:=touch_platform and controls.touch and not controls.gamepad
		field._scene._cast.hearth_sheathed=direct_touch and not touch.hearth_combat
		field._scene._cast.hearth_combat=direct_touch and touch.hearth_combat
	field.refresh(s,target,build,cursor,preview == "",controls.reduced)
	couch.draw(s,field,controls.reduced)
	if not free or close:
		field.set_guidance({},false)
		return
	while not s.messages.is_empty():
		hud.toast(s.messages.pop_front())
	var title: String = Session.REGIONS[s.region]
	if s.mode=="field" and session.world.atlas.northgate and Rect2(preload("res://community/northgate.gd").bounds(s)).has_point(s.pos):
		title="Northgate"
	var prompt := ""
	var warning := Session.Wilds.status(s)
	var illness := Session.Clinic.status(s)
	if illness and Session.Wilds.hazard(s).is_empty():warning=illness
	if warning.is_empty(): warning = session.eco.status(s)
	elif s.exposure>70: warning+=" · Exposure %d%%"%roundi(s.exposure)
	var objective := session.story.objective(s)
	var track: String = s.flags.get("pin","") if s.mode=="field" else ""
	if track == "":
		track = session.story.target(s)
	if s.mode == "shadow_field":
		title = "Shadow World"
		track = "shadow_exit"
		objective = "Return through the gate at the crossroads"
	elif s.mode == "room":
		title = {"home":"Farmhouse","shop":"Provisions","tavern":"Rusty Tankard"}.get(s.place,Session.Crossings.title(s.place))
		if Session.Crossings.STOPS.has(s.place):
			track = Session.Crossings.STOPS[s.place][1][0]
			objective = str(Session.Crossings.STOPS[s.place][1][1])
			if s.place=="rainmarket":
				var route:=Session.Crossings.RainRoute.objective(s)
				track=route[0]
				objective=route[1]
			if s.place=="moon_walk" or (s.place in ["skyline","starport"] and Session.Crossings.MoonWalk.pending(s)):
				var lead:=Session.Crossings.MoonWalk.objective(s)
				track=lead[0]
				objective=lead[1]
			if s.place=="starport":
				title = Session.Crossings.SKIES[s.flags.get("sky_destination",0)]
				if Session.Watch.active(s):
					track=Session.Watch.station(s)
					objective=Session.Watch.objective(s)
		else:
			track = "hearth" if track == "hearth" else "exit"
	elif s.mode == "dungeon":
		var dungeon := s.place.trim_prefix("dungeon")
		title = (str(Terrain.DUNGEONS[int(dungeon)]) if dungeon.is_valid_int() else s.place.capitalize()) + "  ·  %d" % s.floor_no
		if s.place == "strata":
			title = session.mines.status(s) + "  ·  %d" % s.floor_no
		track = "stairs" if session.puzzle.solved(s) else "shrine"
		objective = _dungeon_objective(track)
		if MineWalk.first(s) and s.pos.y>11.5:
			objective="Descend the rails" if s.facing.y<=0. else "Return to Haven"
			if s.facing.y>0.:track=""
	var morning:=Session.HavenDay.hint(s)
	if not morning.is_empty():
		track=""
		objective=morning
	var destination := session.world.lookup(track)
	var turn:=_street_guide.guide(s,destination)
	var route3d:Dictionary=_path_3d.guide(s,session.world,destination,dt) if field.use_3d else {}
	var nav_point:=Vector2(turn.p) if field.use_3d and turn.get("id","")=="turn" else Vector2.INF
	if not route3d.is_empty():
		nav_point=Vector2(route3d.p)
		var at_lip:bool=route3d.status=="arrived" or (route3d.status=="route" and route3d.remaining==1)
		if at_lip and route3d.status!="arrived":
			nav_point=Vector2(_path_3d.lip(destination,session.world.interior))
		turn={"id":destination.id,"name":destination.name,"kind":"passage","p":nav_point}
		if route3d.status=="route" and not at_lip and nav_point.distance_to(Vector2(destination.p))>1.05:
			turn.id="passage"
			turn.name="Passage" if s.mode=="dungeon" else "Approach"
	# Road turns are already in the objective ribbon. Floating a second
	# town label here obscured the person standing at the anvil.
	var quiet_turn:bool=Session.HavenDay.active(s) and (turn.get("id","")=="turn" or s.battle.get("aggro",false)==true)
	field.set_guidance(turn,free and not quiet_turn,controls.text_scale)
	var vector := Vector2.ZERO
	if destination:
		vector = field.interaction_point(turn) - field.project(s.pos)
		if field.use_3d and is_instance_valid(field._scene) and field._scene.following:
			var delta3:Vector2=field._scene.interaction(turn)-s.pos
			var azimuth:=Vector2(delta3.dot(field._scene._right),delta3.dot(field._scene._down))
			vector=azimuth.normalized()*100. if delta3.length_squared()>.0001 and route3d.get("status")!="arrived" else Vector2.ZERO
		if s.mode == "field" and s.flags.get("pin","") != "":
			objective = "Pinned  ·  " + destination.name
		var distance := ceili(s.pos.distance_to(Vector2(destination.p)))
		if turn.get("id","")=="turn":
			objective+="  ·  "+str(turn.name)
		if not route3d.is_empty():
			if route3d.status=="route":
				objective+="  ·  %d m"%route3d.remaining
			elif route3d.status=="unreachable":
				objective+="  ·  Path blocked"
				field.set_guidance({},false)
				vector=Vector2.ZERO
			elif route3d.status=="bearing":
				objective+="  ·  %d m direct"%distance
		elif s.mode == "dungeon":
			var route: Dictionary = path_guidance.guidance(s,session.world,Vector2i(destination.p),dt)
			if route.status == "route" and not route.path.is_empty():
				var direction: Vector2 = field.project(Vector2(route.path[0])) - field.project(s.pos)
				if not direction.is_zero_approx():
					vector = direction.normalized() * maxf(81.0,vector.length())
				objective += "   ·   via passages   ·   %dm direct" % distance
			elif route.status == "unreachable":
				objective += "   ·   %dm straight line" % distance
			else:
				objective += "   ·   %dm direct" % distance
		else:
			objective += "   ·   %dm" % distance
	if build:
		title = "Build   ·   " + build.capitalize()
		objective = "Choose a tile  •  %s rotate  •  Undo  •  %s finish" % [_keys.imprint,_keys.pause] if controls.touch else ("Choose a tile  •  %s rotate  •  D-left undo  •  %s finish" % [_keys.imprint,_keys.pause] if controls.gamepad else "Choose a tile  •  %s rotate  •  Ctrl Z undo  •  Esc finish" % _keys.imprint)
		prompt = "%s    %s" % [_keys.interact,"Place "+build.capitalize() if build != "remove" else "Salvage"]
		warning = preview if preview != "" else "Ready   ·   " + str(cursor)
		vector = Vector2.ZERO
	elif target:
		var verb: String = session.eco.timber.label(s) if target.id=="tree" else target.name
		if controls.touch:
			verb=short_target(target,verb)
		if target.id=="bed" and Homelife.quilt(s)>0:
			verb = Homelife.QUILTS[Homelife.quilt(s)]+" bed"
		prompt = "%s    %s" % [_keys.interact,verb]
		if targets.size() > 1 and controls.touch:
			prompt += "   %d/%d"%[_choice%targets.size()+1,targets.size()]
		elif targets.size() > 1:
			prompt += "     ·     %s  %d/%d" % [_keys.next,_choice%targets.size()+1,targets.size()]
	if s.battle.aggro and warning == "":
		warning = "Watch the marked ground." if controls.touch else "%s strike   ·   %s guard   ·   %s roll" % [_keys.attack,_keys.guard,_keys.dodge]
	hud.progress = clampf(float(s.xp) / session.mark.next_xp(s),0.0,1.0) if s.level < 50 else 1.0
	if touch_platform:
		var focus := "npc" if target.get("kind","")=="npc" else str(target.get("id",""))
		touch.show_context(s.weapon,"build" if build else focus)
		prompt = prompt.replace("     ·     "," · ").replace("    ","  ")
	if Session.Watch.in_reach(s):
		prompt=_keys.interact+"  ·  Pulse shield"
	if Session.HavenDay.locked(s):prompt=""
	if touch_platform and build.is_empty():
		var label:="Pulse shield" if Session.Watch.in_reach(s) else _touch_verb(target) if target else ""
		touch.hearth_focus(label,prompt!="",targets.size()>1)
	hud.hearth_combat=touch.hearth_combat
	hud.hearth_contrast=controls.high_contrast
	hud.refresh(s,title,vector,objective,prompt,warning,dt)
	hud.relief.set_heading(field._scene._down if field.use_3d and is_instance_valid(field._scene) else hud.relief.DOWN)
	hud.relief.sync(s,session.world,"" if route3d.get("status")=="unreachable" else track,hud._region,hud._mobile,controls.reduced,
		field.use_3d and build.is_empty() and (hud._mobile or not hud._alert.visible),hud._text,
		field._scene if field.use_3d else null,nav_point)
	var avoid := field.marker_exclusions
	avoid.clear()
	if destination and touch_platform:
		avoid.append(hud._status)
		avoid.append(hud._region)
		for control: Control in [hud._task,hud._text,hud._alert,hud._prompt,hud.relief]:
			if control.visible:avoid.append(control.get_rect())
		for shortcut:Button in [hud.hearth.pack,hud.hearth.pause,hud._meal]:
			if is_instance_valid(shortcut) and shortcut.visible:avoid.append(shortcut.get_rect())
		for id: String in touch.visible_ids():
			avoid.append(touch.button_rect(id))
		var pad := touch.button_rect("left").merge(touch.button_rect("right"))
		avoid.append(pad)

func _lan_available() -> bool:
	if OS.has_feature("android") and _preview_build() and not OS.has_feature("edilas_lantern"):
		return false
	return field.use_3d and (OS.has_feature("pc") or OS.has_feature("android")) and not OS.has_feature("web")

func _relay_request(server:String, offer:bool, invitation:String) -> void:
	if not link_panel.visible or not _lan_available() or lan.active or (offer and not s):return
	lan.via_relay(s,couch,server,offer,invitation)
	link_panel.refresh.call_deferred()

func _lan_host(address: String) -> void:
	if s and link_panel.visible and _lan_available() and not lan.active:
		lan.host(s,couch,address)
		link_panel.refresh.call_deferred()

func _lan_join(address: String, code: String) -> void:
	if link_panel.visible and _lan_available() and not lan.active and not couch.enabled:
		lan.join(address,code)
		link_panel.refresh.call_deferred()

func _lan_disconnect() -> void:
	lan.stop()
	link_panel.refresh.call_deferred()

func _leave_link() -> void:
	if lan.active and not lan.hosting: lan.stop()
	if link_panel.visible: link_panel.close()

func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(field.orbit.on_connection):
		Input.joy_connection_changed.disconnect(field.orbit.on_connection)
	lan.stop()
	couch.stop()
