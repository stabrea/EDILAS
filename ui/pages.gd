extends RefCounted
const State = preload("res://core/state.gd")
const Controls = preload("res://ui/controls.gd")
const Archive = preload("res://core/archive.gd")
const Transfer = preload("res://sync/transfer.gd")
const LEVELS := ["Story","Normal","Hard"]
const SCALES := [1.0,1.25,1.5,2.0]
const Cloak = preload("res://actors/cloak.gd")
const Appearance = preload("res://actors/appearance.gd")
const GUIDANCE := [
	"The Mark steadies your hand in fights. Hold attack to approach a boss. A shrine opens each floor without requiring a kill.",
	"Enemy tells matter. Defeat a foe and solve each floor’s shrine. Falling costs 5% of gold, up to 50.",
	"Stronger enemies and harsher exposure. Falling costs 10% of gold, up to 50. Gear and quest materials are safe."]
const LINKS := {
	"inventory":"go:craft:bag", "gear":"go:combat:gear", "craft":"go:craft:recipes", "build":"go:craft:build",
	"journal":"go:story:journal", "mark":"go:mark:sheet", "settlement":"go:social:town", "pause":"go:root:pause",
	"records":"go:root:load", "transfer":"go:root:transfer", "start":"go:root:new", "options":"go:root:settings", "credits":"go:root:credits"
}
var archive: Archive
var recovery := preload("res://sync/checkpoint_recovery.gd").new()
var controls: Controls
var slot := 1
var world_seed := 0
var branch := false
var _preview := State.new()
var update_status := "Check for the latest EDILAS release."
var mac_updates := false
var play_updates := false
var preview_build := false
var update_available := false
var update_downloaded := false
var update_downloading := false
var update_retained: Array[String] = []
var update_current_path := ""
var update_installer_active := false
var update_checking := false
var update_pending := false
var needs_install_permission := false

func _updates_page(s: State) -> Dictionary:
	var actions: Array[Dictionary] = []
	if preview_build:
		actions.append(_preview.row("back","Back to game"))
	elif play_updates:
		actions.append(_preview.row("play_store","Open Google Play"))
	elif update_pending or update_checking:
		var wait := _preview.row("update_busy","Opening installer…" if update_pending else "Checking…")
		wait.busy = true
		actions.append(wait)
	elif update_downloading:
		actions.append(_preview.row("cancel_update","Cancel download"))
	elif update_installer_active:
		actions.append(_preview.row("installer_closed","Installer closed","Choose this only after closing Android’s installer."))
	elif update_downloaded:
		if needs_install_permission:
			actions.append(_preview.row("source_settings","Android install settings","Review “Allow from this source” for EDILAS, then return and tap Open installer."))
		actions.append(_preview.row("install_update","Open installer","Review and confirm the update in Android."))
		actions.append(_preview.row("discard_update","Discard download"))
	else:
		if update_available:
			if mac_updates:
				actions.append(_preview.row("mac_update","Update via GitHub","Download the Mac ZIP, quit and replace EDILAS.app."))
			else:
				actions.append(_preview.row("download_update","Update","Download now, then confirm in Android."))
		actions.append(_preview.row("check_update","Check again" if update_available else "Check for updates"))
	# A retained file must never become the default action while checking.
	if not play_updates and not update_installer_active and not update_pending and not update_checking:
		var previous := 0
		for path: String in update_retained:
			if path != update_current_path:
				previous += 1
				var label := "Discard previous download"
				if update_retained.size() > 1 and update_current_path.is_empty():
					label += " %d" % previous
				actions.append(_preview.row("discard_old_update:"+path.get_file(),label,"Close the installer first. Your saves will stay intact."))
	return {"title":"Update","section":"Update","settings":true,"in_game":s!=null,
		"version":str(ProjectSettings.get_setting_with_override("application/config/version")),
		"body":update_status,"rows":actions,"downloading":update_downloading}

func _choice(id: String, label: String, options: Array, value: int, detail: String = "") -> Dictionary:
	return {"id":id,"label":label,"kind":"choice","options":options,"value":value,"detail":detail}

func _toggle(id: String, label: String, value: bool, detail: String = "") -> Dictionary:
	return {"id":id,"label":label,"kind":"toggle","value":value,"detail":detail}

func _settings_page(s: State) -> Dictionary:
	var sizes: Array[String] = []
	for scale: float in SCALES:
		sizes.append("%d%%" % roundi(scale*100))
	var rows: Array = [
		_choice("font","Text size",sizes,SCALES.find(controls.text_scale)),
		_choice("dungeon_view","Camera",Controls.DUNGEON_VIEWS,controls.dungeon_view,"Zoom while exploring. Building and duels keep their own framing."),
		_toggle("motion","Reduced motion",controls.reduced,"Still title art and fewer effects in play.")
	]
	if controls.touch or OS.has_feature("mobile"):
		rows.append(_toggle("contrast","Touch contrast",controls.high_contrast,"Keep touch controls bright when idle."))
	if s:
		rows.append(_preview.row("tailor","Appearance","Dress and rotate your pilgrim.","gear"))
		if s.mode != "arena":
			rows.append(_choice("difficulty","Difficulty",LEVELS,s.difficulty,GUIDANCE[s.difficulty]))
		rows.append(_toggle("hints","Travel hints",s.flags.get("hints",true),"Show one-time reminders while exploring."))
	rows.append(_toggle("assist","Timing assist",controls.assists,"Longer parries and safer dodges outside duels."))
	for bus: String in ["master","music","effects","ambient"]:
		rows.append({"id":"sound:"+bus,"label":bus.capitalize(),"detail":"","kind":"slider","value":roundi(controls.get(bus)*100)})
	return {"title":"Settings","body":"","rows":rows,"settings":true,"in_game":s != null}

func _control_page(s: State, keyboard: bool) -> Dictionary:
	var device := "Keyboard & mouse"
	if not keyboard:
		if controls.touch:
			device = "Touch"
		elif controls.gamepad:
			device = "Gamepad"
	var rows: Array[Dictionary] = []
	if device == "Keyboard & mouse":
		for action: String in Controls.DEFAULTS:
			if action != "pause":
				rows.append({"id":"bind:"+action, "action":action, "label":Controls.HELP.get(action,action.capitalize()),
					"key":OS.get_keycode_string(controls.keys[action])})
		rows.append({"id":"reset_keys","label":"Restore default keys"})
	else:
		rows.append({"id":"page:keys_keyboard","label":"Keyboard bindings"})
	return {"title":"Controls","device":device,"body":device,"rows":rows,"settings":true,
		"section":"Controls","in_game":s!=null,"compact_touch":controls.compact_touch,"bindings":controls.names()}

func _saved_record(n: int) -> Dictionary:
	# Decode each occupied slot once. The sheet only retains its caption and dyes.
	var row := _preview.row("load:%d" % n,"Record %02d" % n,"","book")
	var saved := archive.read_slot(n)
	if not saved:
		if archive.conflict:
			return _preview.row("recover:open:%d"%n,"Record %02d · Compare copies"%n,"Choose a path to keep in a new record.","book")
		row.detail = archive.error
		return row
	var chapter := "Ch. %d" % saved.chapter if not saved.ending else saved.ending.capitalize()
	row.look = Appearance.from_state(saved)
	row.location = Archive.area_label(saved)
	row.detail = "%sDay %d · %s · Lv. %d · %s" % ["Recovered · " if archive.warning else "",
		saved.day, chapter, saved.level, LEVELS[saved.difficulty]]
	return row

func make(s: State, page: String) -> Dictionary:
	var rows: Array = []
	var title := ""
	var body := ""
	var r := _preview
	match page:
		"recover","recover_slot","recover_confirm":
			return recovery.panel(archive,page)
		"new","load","branch":
			if page=="load":recovery.clear()
			title = "Records" if page == "load" else "A new pilgrimage"
			branch = page == "branch"
			if branch:
				title = "A different dawn"
				body = "Continue in a fresh world with your training. Leave your home, friendships, equipment and choices in this record. You can always return to it."
			elif page == "new":
				title = "New pilgrimage"
				body = "Choose an empty record."
			else:
				body = ""
			for n: int in range(1,Archive.SLOT_COUNT+1):
				if archive.occupied(n):
					if page == "load":
						rows.append(_saved_record(n))
				elif page != "load":
					rows.append(r.row("slot:%d" % n,"Record %02d" % n,"Empty","book"))
			if page == "load":
				if rows.is_empty():
					body = "No local records yet."
				rows.append(r.row("page:transfer","Transfer records","Import or export a save file.","return"))
			elif rows.is_empty():
				body = "All records are in use."
				rows.append(r.row("back","Return"))
		"transfer":
			title = "Transfer records"
			body = "Send your .edilas file to the other device. Compare before importing. Saved copies stay separate."
			var copies := {}
			if OS.has_feature("mobile") and not OS.has_feature("android") and not OS.has_feature("web"):
				body += "\n\nFile transfer is unavailable on this platform."
			else:
				if not OS.has_feature("mobile") and not OS.has_feature("web"):
					rows.append(r.row("single_file","Import a save file","Compare a .edilas file from your phone or computer.","book"))
					rows.append(r.row("import_record","Import an exported folder","Use a folder containing pilgrimage.edilas.","book"))
				else:
					rows.append(r.row("import_record","Import a record","Compare an .edilas file with your progress.","book"))
				for n: int in range(1,Archive.SLOT_COUNT+1):
					if archive.occupied(n):
						var saved := archive.read_slot(n)
						var trail := Transfer.History.get_trail(saved)
						if not trail.is_empty():
							copies[trail.back().journey] = [trail, "Record %02d" % n]
						var info := Transfer.tag(trail)+" · Day %d · %s" % [saved.day,Archive.area_label(saved,false)] if saved else archive.error
						rows.append(r.row("export_record:%d" % n,"Export record %02d" % n,info,"save"))
			var folders := DirAccess.open("user://")
			if folders:
				for entry: String in folders.get_directories():
					if entry.begins_with("sync_branch_") and entry.is_valid_ascii_identifier():
						var branch_db := Archive.new(entry,true)
						for branch_slot: int in range(1,Archive.SLOT_COUNT+1):
							if branch_db.occupied(branch_slot):
								var saved := branch_db.read_slot(branch_slot)
								var trail := Transfer.History.get_trail(saved)
								var branch_name := "%s / %02d" % [entry.trim_prefix("sync_branch_").left(6).to_upper(),branch_slot]
								var description := branch_db.error
								if saved:
									var chapter := "Ch. %d" % saved.chapter if saved.ending.is_empty() else saved.ending.capitalize()
									description = "%s · Day %d · %s · %s" % [Transfer.tag(trail),saved.day,chapter,Archive.area_label(saved,false)]
									if not branch_db.warning.is_empty():
										description = "Recovered · "+description
									if not trail.is_empty():
										var key: String = trail.back().journey
										if copies.has(key):
											description += "\n"+Transfer.comparison(copies[key][0],trail,copies[key][1])
										else:
											copies[key] = [trail,"copy "+branch_name]
								rows.append(r.row("open_transfer:%s:%d" % [entry,branch_slot],"Open copy "+branch_name,description,"book"))
								if not OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("web"):
									rows.append(r.row("export_branch:%s:%d" % [entry,branch_slot],"Export copy "+branch_name,"Create a new file.","save"))
			rows.append(r.row("back","Return"))
		"pause":
			title = "Pilgrimage paused"
			body = "Record %02d    •    Chapter %d    •    Day %d    •    %s" % [s.slot,s.chapter,s.day,LEVELS[s.difficulty]]
			if archive._directory.get_file().begins_with("sync_branch_"):
				body += "\nImported branch. Your normal records are separate."
			rows = [r.row("close","Resume","","play"),r.row("save","Save game","Write and check record %02d." % s.slot,"save")]
			if s.mode == "arena":
				if s.arena.get("state","") != "death":
					rows.append(r.row("page:withdraw","Withdraw from the arena","Retry after preparing.","return"))
			else:
				rows.append(r.row("page:guide","Traveller’s handbook","Controls, preparation and survival","book"))
				rows.append(r.row("page:systems","Your life here","Pack, workshop, Mark and community","mark"))
				rows.append(r.row("go:beyond:chronicle","The Chronicle","Contracts, challenges and other discoveries","map"))
				if s.mode != "field":
					rows.append(r.row("page:withdraw","Leave this place","Return to the entrance in the field.","return"))
				if s.ending != "":
					rows.append(r.row("page:branch","New Game +","Keep this record and begin in another.","quest"))
			rows.append(r.row("page:settings","Settings","","settings"))
			rows.append(r.row("page:quit","Return to title","","return"))
		"movement":
			title="Movement"
			body="Select a pace again to stand. Combat cancels stealth."
			for move: Array in [["jump","Jump","Z","8 stamina"],["sprint","Sprint","Shift","Faster travel · Drains stamina"],["crouch","Crouch","X","Move quietly"],["prone","Lie low","N","Lowest detection range"],["stand","Stand","U","Walk normally"]]:
				var shortcut := "" if controls.touch or controls.gamepad or controls.keys.values().has(OS.find_keycode_from_string(move[2])) else "  ·  "+str(move[2])
				rows.append(r.row("posture:"+str(move[0]),str(move[1])+shortcut,str(move[3]),"lightning"))
		"systems":
			title = "Your life here"
			for id: String in ["journal","inventory","gear","craft","build","mark","settlement"]:
				rows.append(r.row(LINKS[id],id.capitalize(),"",id if id != "inventory" else "bag"))
			rows.append(r.row("do:map","Surveyed map","","map"))
		"guide":
			title = "Traveller’s handbook"
			var k := controls.names()
			body = "Follow the gold arrow. %s uses the nearby target. %s cycles targets." % [k.interact,k.next]
			if s and s.mode == "dungeon":
				body = "Find the floor mechanism, then the stairs. %s shows the floor map." % k.map
			rows = [r.row("go:craft:bag","Open your pack","Choose a meal or equip gear.","bag"),r.row("page:guide_notes","Field notes","Combat, cooking and home.","book"),r.row("page:keys","Controls","","settings"),r.row("go:eco:guide","Weather, survival and fishing","","map"),r.row("go:story:journal","Journal","","journal")]
		"guide_notes":
			title = "Field notes"
			var k := controls.names()
			body = "Hold %s to strike. Tap %s just before a hit to parry, or roll with %s. Companions wait outside duels.\n\nBring food from the Rusty Tankard. Cook a fish at the campfire or plant a garden south of the farmhouse. Water it and sleep before harvesting." % [k.attack,k.guard,k.dodge]
			rows = [r.row("back","Close notes")]
		"settings":
			return _settings_page(s)
		"updates":
			return _updates_page(s)
		"keys", "keys_keyboard":
			return _control_page(s,page=="keys_keyboard")
		"rest":
			title = "Time by the fire"
			body = preload("res://journey/haven_day.gd").rest_summary(s)
			rows = [r.row("do:sleep","Sleep until dawn","","rest"),r.row("back","Stay up")]
		"city":
			title = "The town square"
			rows = [r.row("go:social:market","Local merchants","","gold"),r.row("go:social:town","Community","","town"),r.row("go:story:journal","Check your journal","","book")]
			if s.region in [2,4,5]:
				var opponent: String = {2:"grimm",4:"steel",5:"wanderer"}[s.region]
				if opponent != "grimm" or s.flags.get("betrayal","") in ["","forgive"]:
					rows.append(r.row("do:rematch:"+opponent,"Challenge " + opponent.capitalize(),"First to two breaks. A friendly contest.","gear"))
		"retry":
			title = "Draw breath"
			body = "Your health and stamina have returned to their values before this encounter. No gold or items lost."
			rows = [r.row("do:retry","Try again","","gear"),r.row("page:settings","Change difficulty"),r.row("close","Return and prepare")]
		"fallen":
			title = "Carried home"
			body = "The lanterns of Haven are still burning. Your gear and pack are safe. The rescue cost %d gold." % int(s.flags.get("loss",0))
			rows = [r.row("close","Stand up"),r.row("go:eco:guide","Read the survival notes")]
		"withdraw":
			title = "Withdraw?"
			body = "Keep your gear and discoveries. The current fight and any active challenge will end without a reward."
			rows = [r.row("do:leave","Withdraw"),r.row("back","Stay here")]
		"quit":
			title = "Return to title?"
			rows = [r.row("save_quit","Save and return","","save"),r.row("back","Keep playing"),r.row("page:discard","Leave without saving")]
		"temporary":
			title = "Temporary record"
			body = "Your browser could read this save in the current tab, but it cannot keep the file between sessions. Closing or reloading this tab may erase it."
			rows = [r.row("close","Keep playing"),r.row("discard","Return to title for this session")]
		"discard":
			title = "Leave recent changes?"
			body = "Any progress since your last checkpoint will be lost."
			rows = [r.row("back","Go back"),r.row("discard","Return without saving")]
		"credits":
			title = "EDILAS"
			body = "World and creative direction    ·    stabrea\n\nCinzel by the Cinzel Project Authors. SIL Open Font License 1.1.\nBuilt with Godot Engine. © Godot Engine contributors.\nhttps://godotengine.org/license"
			rows = [r.row("page:license","Font and engine licenses"),r.row("back","Return")]
		"license":
			title = "Licenses"
			body = Engine.get_license_text() + "\n\n" + FileAccess.get_file_as_string("res://fonts/Cinzel-OFL.txt")
			rows = [r.row("back","Return")]
	return {"title":title,"body":body,"rows":rows}
