extends RefCounted
const State = preload("res://core/state.gd")
const Controls = preload("res://ui/controls.gd")
const Archive = preload("res://core/archive.gd")
const LEVELS := ["Story","Normal","Hard"]
const SCALES := [1.0,1.25,1.5,2.0]
const Cloak = preload("res://actors/cloak.gd")
var new_style := 0
var draft_style := 0
var preview_heading := 1
const GUIDANCE := [
	"The Mark steadies your hand in fights. Hold attack to approach a boss. A shrine opens each floor without requiring a kill.",
	"Enemy tells matter. Defeat a foe and solve each floor’s shrine. Falling costs 5% of gold, up to 50.",
	"Stronger enemies and harsher exposure. Falling costs 10% of gold, up to 50. Gear and quest materials are safe."]
const LINKS := {
	"inventory":"go:craft:bag", "gear":"go:combat:gear", "craft":"go:craft:recipes", "build":"go:craft:build",
	"journal":"go:story:journal", "mark":"go:mark:sheet", "settlement":"go:social:town", "pause":"go:root:pause",
	"continue":"go:root:load", "transfer":"go:root:transfer", "start":"go:root:new", "options":"go:root:settings", "credits":"go:root:credits"
}
var archive: Archive
var controls: Controls
var slot := 1
var world_seed := 0
var branch := false
var _preview := State.new()
var update_status := "Check for the latest EDILAS release."
var mac_updates := false
var update_available := false
var update_downloaded := false
var update_downloading := false
var update_retained: Array[String] = []
var update_current_path := ""
var update_installer_active := false

func make(s: State, page: String) -> Dictionary:
	var rows: Array = []
	var title := ""
	var body := ""
	var r := _preview
	match page:
		"new","load","branch":
			title = "Choose a record" if page == "load" else "A new pilgrimage"
			branch = page == "branch"
			if branch:
				title = "A different dawn"
				body = "Continue in a fresh world with your training. Leave your home, friendships, equipment and choices in this record. You can always return to it."
			elif page == "new":
				body = "Each world has a separate record. The game saves at doorways, completed battles and rest. Save from the pause menu anywhere."
			else:
				body = "Resume from your most recent checkpoint in any occupied record."
			var empty := 0
			for n: int in range(1,Archive.SLOT_COUNT+1):
				if archive.occupied(n):
					if page == "load":
						rows.append(r.row("load:%d" % n,"Record %02d" % n,archive.summary(n),"book"))
				elif page != "load" and empty < 3:
					rows.append(r.row("slot:%d" % n,"Record %02d" % n,"Empty","book"))
					empty += 1
			if rows.is_empty():
				body += "\nNo available records."
				rows.append(r.row("back","Return"))
		"transfer":
			title = "Transfer records"
			body = "Manual files only. No account or cloud sync. Imported records are separate branches and never replace your normal records. Close other game copies before exporting."
			if OS.has_feature("mobile") and not OS.has_feature("android") and not OS.has_feature("web"):
				body += "\n\nFile transfer is unavailable on this platform."
			else:
				rows.append(r.row("import_record","Import a record","Choose a record file." if OS.has_feature("android") or OS.has_feature("web") else "Choose an exported folder. Create a separate local branch.","book"))
				for n: int in range(1,Archive.SLOT_COUNT+1):
					if archive.occupied(n):
						rows.append(r.row("export_record:%d" % n,"Export record %02d" % n,"Request a browser download." if OS.has_feature("web") else "Create a new document." if OS.has_feature("android") else "Choose a parent folder. A new export folder will be created.","save"))
			var folders := DirAccess.open("user://")
			if folders:
				folders.list_dir_begin()
				var entry := folders.get_next()
				while not entry.is_empty():
					if folders.current_is_dir() and entry.begins_with("sync_branch_") and entry.is_valid_ascii_identifier():
						var branch_db := Archive.new(entry,true)
						for branch_slot: int in range(1,Archive.SLOT_COUNT+1):
							if branch_db.occupied(branch_slot):
								var description := "Branch %s · Record %02d · %s" % [entry.trim_prefix("sync_branch_").left(8),branch_slot,branch_db.summary(branch_slot)]
								rows.append(r.row("open_transfer:%s:%d" % [entry,branch_slot],"Open imported branch",description,"book"))
								if not OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("web"):
									rows.append(r.row("export_branch:%s:%d" % [entry,branch_slot],"Export imported branch",description,"save"))
					entry = folders.get_next()
				folders.list_dir_end()
			rows.append(r.row("back","Return"))
		"journey":
			title = "Choose your road"
			body = "Record %02d     •     World %d\nChoose your appearance or begin on a difficulty below." % [slot,world_seed]
			rows.append(r.row("tailor","Pilgrim appearance",Cloak.DYES[floori(new_style/3.0)]+" cloak","gear"))
			for level: int in [1,0,2]:
				rows.append(r.row("begin:%d"%level,LEVELS[level],GUIDANCE[level],["heart","gear","quest"][level]))
			rows.append(r.row("reroll","Roll another world","Landmarks stay in place. Terrain and resources change.","map"))
		"tailor":
			var dye := floori(draft_style/float(Cloak.PINS.size()))
			return {"title":"Dress your pilgrim","body":"","pilgrim_style":draft_style,"preview_heading":preview_heading,"rows":[
				r.row("dye","Cloak · "+Cloak.DYES[dye],"Choose cloth colors","gear"),
				r.row("clasp","Fastener · "+Cloak.PINS[draft_style%Cloak.PINS.size()],"Choose a shape","mark"),
				r.row("view_pilgrim","Turn preview","View from eight directions","map"),
				r.row("wear_style","Wear this look","","save")]}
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
			title = "Settings"
			if s: rows.append(r.row("tailor","Pilgrim appearance","Change this record’s cloak and fastener.","gear"))
			if s and s.mode != "arena":
				rows.append(r.row("difficulty","Difficulty    ·    " + LEVELS[s.difficulty],GUIDANCE[s.difficulty]))
			rows.append(r.row("font","Text size    ·    %d%%" % roundi(controls.text_scale*100),"Cycle through 100%, 125%, 150% and 200%."))
			rows.append(r.row("dungeon_view","Dungeon view    ·    "+Controls.DUNGEON_VIEWS[controls.dungeon_view],"Choose Wide, Trail or Close. The map always shows the floor.","map"))
			rows.append(r.row("motion","Reduced effects    ·    " + ("On" if controls.reduced else "Off")))
			rows.append(r.row("contrast","High contrast controls    ·    " + ("On" if controls.high_contrast else "Off"),"Increase touch control contrast."))
			rows.append(r.row("assist","Field timing assist    ·    " + ("On" if controls.assists else "Off"),"Double the parry window and add 0.1 seconds of dodge protection outside duels."))
			rows.append(r.row("page:keys","Controls and key bindings","","key"))
			rows.append(r.row("page:updates","Update available" if update_available else "Update game","Check GitHub for new releases.","save"))
			if s:
				rows.append(r.row("hints","Travel hints    ·    " + ("On" if s.flags.get("hints",true) else "Off"),"Show one-time reminders while exploring."))
			for b: String in ["master","music","effects","ambient"]:
				rows.append({"id":"sound:"+b,"label":b.capitalize(),"detail":"","kind":"slider","value":roundi(controls.get(b)*100)})
		"updates":
			title = "Update game"
			body = update_status
			rows = []
			if not update_downloading and not update_downloaded:
				rows.append(r.row("check_update","Check for updates","Look for a newer release.","save"))
			if update_available and not update_downloading and not update_downloaded:
				if mac_updates:
					rows.append(r.row("mac_update","Update","Open GitHub. Download the Mac ZIP, then quit and replace EDILAS.app.","save"))
				else:
					rows.append(r.row("download_update","Update","Download the release, save your journey and open Android's confirmation screen.","save"))
			if update_downloading:
				rows.append(r.row("cancel_update","Cancel download","Remove the partial update file."))
			if update_installer_active:
				rows.append(r.row("installer_closed","Android installer is closed","Only choose this after closing the Android installer."))
			if update_downloaded:
				rows.append(r.row("install_update","Open Android installer","Save your journey and review the update in Android."))
				rows.append(r.row("discard_update","Discard downloaded update","Remove this update file from private app storage."))
			for path: String in update_retained:
				if path != update_current_path:
					rows.append(r.row("discard_old_update:" + path.get_file(),"Discard previous download","Only after closing Android's installer. This removes the downloaded APK, not your saves."))
			rows.append(r.row("back","Return"))
		"keys", "keys_keyboard":
			title = "Controls"
			var touch_help := "Touch    •    Use the arrows on the left to move. The buttons on the right strike, guard, roll, use nearby objects and open Pause. Tap a menu choice and swipe to scroll."
			var pad_help := "Gamepad    •    Left stick moves, A interacts, X attacks, Y hits hard, B rolls, LB guards and RB cycles targets. D-pad down opens the pack and up opens the journal. View opens the map. Start, then Your life here, opens the other tools. Push up to jump in duels. Gamepad bindings are fixed."
			var key_help := "Keyboard    •    Choose an action below to change its key. Duplicates swap keys. Escape goes back. Mouse click strikes or interacts with a nearby target. Right button guards."
			if page == "keys_keyboard" or (not controls.touch and not controls.gamepad):
				body = key_help
				rows = [r.row("reset_keys","Restore default keyboard keys")]
				for a: String in controls.keys:
					if a != "pause":
						rows.append(r.row("bind:"+a,"Keyboard  ·  %s     ·     %s" % [Controls.HELP.get(a,a.capitalize()),OS.get_keycode_string(controls.keys[a])]))
			elif controls.touch:
				body = touch_help
				rows = [r.row("page:keys_keyboard","Keyboard bindings","For an attached keyboard.","key")]
			else:
				body = pad_help
				rows = [r.row("page:keys_keyboard","Keyboard bindings","For an attached keyboard.","key")]
		"rest":
			title = "Time by the fire"
			body = "Sleep until seven. Recover health and stamina, clear exposure and let your plots grow overnight. Sleeping saves your record."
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
