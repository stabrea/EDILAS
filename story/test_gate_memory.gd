extends SceneTree
## Fresh journeys, interrupted conversations, and older saves with no kept item.
const Game = preload("res://main.gd")
const Memory = preload("res://story/gate_memory.gd")
const Dialogue = preload("res://ui/hearth_dialogue.gd")
const Plate = preload("res://story/vignette.gd")
var game := Game.new()
var checks := 0
var failures := 0

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures+=1
		printerr("FAIL gate memory ",label)

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func settle() -> void:
	for _i in 5:
		await process_frame

func advance_dialogue() -> void:
	var d:=game.folio.book as Dialogue
	check(d!=null,"mobile conversation")
	if not d:return
	for i in d.pages_left():
		var before:=d.pages_left()
		check(d._advance.is_visible_in_tree() and not game.folio.scroll.is_visible_in_tree(),"continue before choices")
		d._advance.pressed.emit()
		await settle()
		check(d.pages_left()==before-1,"moved one beat")
	check(game.folio.scroll.is_visible_in_tree(),"reply list revealed")

func press(id: String) -> void:
	await advance_dialogue()
	for button: Button in game.folio.rows:
		if button.get_meta("id")!=id: continue
		game.folio.scroll.ensure_control_visible(button)
		await settle()
		check(button.is_visible_in_tree() and not button.disabled and game.folio.scroll.get_global_rect().has_point(button.get_global_rect().get_center()),"reachable "+id)
		button.pressed.emit()
		await settle()
		return
	check(false,"missing "+id)

func passage(slot: int, choice: String, water_first: bool) -> void:
	game.session.begin(slot,1927,1)
	game._activate()
	var story := game.session.story
	var s := game.s
	game._open("story:intro")
	await settle()
	var intro: Dictionary = game.folio._source_data
	check(intro.body.contains("wake") and intro.body.contains("scavenger") and intro.body.contains("name"),"amnesia, occupation, awakening")
	check(intro.body.contains("Mark") and intro.body.contains("Marcus"),"a rescue and a mystery")
	check(intro.rows[0].id=="close","first reply leaves the gate")
	await advance_dialogue()
	check(game.folio.footer.text.contains("Tap"),"touch-only guidance")
	print("Mobile intro scroll end ",game.folio.scroll.get_global_rect().end.y,", first button end ",game.folio.rows[0].get_global_rect().end.y,", last ",game.folio.rows[-1].get_global_rect().end.y)
	check(game.folio.rows[0].get_global_rect().end.y<=game.folio.scroll.get_global_rect().end.y+1,"first button above fold")
	var item_before:=var_to_bytes([s.bag,s.gold,s.hp,s.xp,s.story.seals])
	if choice!="":
		await press("page:rescue")
		check(game.folio._source_data.body.contains("firewood"),"why the pilgrim was outside")
		var before := var_to_bytes(s.story)
		check(story.act(s,"rescue:forged")=="" and before==var_to_bytes(s.story),"unknown action")
		await press("rescue:"+choice)
		check(Memory.memory(s)==choice,"kept "+choice)
		check(story.act(s,"rescue:spoon")=="" and story.act(s,"rescue:bowl")=="" and Memory.memory(s)==choice,"cannot change with stale press")
		check(game.folio._source_data.rows[0].id=="close","single choice then leave")
		check(game.archive.read_slot(slot).story.get("gate_memory","")==choice,"remember across interrupted conversation")
	await press("close")
	check(game.stack.is_empty() and story.target(s)=="home","leave for farmhouse")
	check(item_before==var_to_bytes([s.bag,s.gold,s.hp,s.xp,s.story.seals]),"memory does not spawn gear or change progress")
	check(game.save(false),"save the introduction")
	var restored:=game.archive.read_slot(slot)
	check(restored!=null and Memory.memory(restored)==choice,"restore choice")
	if not restored:return
	game.session.restore(restored)
	game._activate()
	s=game.s
	var first := ["well","hearth"] if water_first else ["hearth","well"]
	for goal: String in first:
		var hearth := goal=="hearth"
		if hearth: game.session.move_to("room","home",0,1,Vector2(2,-3))
		else: game.session.move_to("field","",0,1,Vector2(3,-1))
		var anchor := game.session.world.lookup(goal)
		check(game.session.near(goal),"reachable "+goal)
		game._dispatch(game.session.interact(anchor))
		await settle()
		var page:= "ember" if hearth else "water"
		var model: Dictionary = game.folio._source_data
		check(game.stack.back()=="story:"+page,"route "+page)
		check(story.resume_page(s,page)==page,"restore story "+page)
		check(model.body.contains("water") or model.body.contains("Water"),"water purpose")
		if hearth:
			check(model.body.contains("ward") and model.body.contains("every door") and model.body.contains("Crystal Dust"),"all three materials have a reason")
			check(model.body.contains("at your belt")==water_first,"existing water is acknowledged")
			if choice=="bowl":check(model.body.contains("chipped"),"bowl callback")
			if choice=="spoon":check(model.body.contains("Two taps"),"spoon callback")
		else:
			check(model.vignette==("well_first" if water_first else "well"),"only the lit ember shows the village")
			var dialogue:=game.folio.book as Dialogue
			check(dialogue!=null and dialogue._journal.is_visible_in_tree(),"well journal available")
			if dialogue:
				var page_before:=dialogue.pages_left()
				dialogue._journal.pressed.emit()
				await settle()
				var plate:=dialogue._entry.get_child(1) as Plate
				check(plate and plate.is_visible_in_tree() and plate.is_processing()!=game.controls.reduced,"well plate motion preference")
				check(plate and plate._scene==model.vignette,"well illustration matches scene")
				dialogue._close.pressed.emit()
				await settle()
				check(not dialogue._reader.visible and page_before==dialogue.pages_left(),"reader restores position")
			check(model.body.contains("standing stones"),"well purification")
			check(model.body.contains("spark")==water_first,"missing ember acknowledged")
		await press("close")
	check(story.target(s)=="town0" and s.story.leaves.has(6) and s.story.leaves.has(0),"quest and journals")
	check(story.act(s,"rescue:spoon")=="" and Memory.memory(s)==choice,"choice closed after leaving")
	var before_read:=var_to_bytes(s.story)
	var record:=story.panel(s,"chronicle")
	for key: String in ["intro","rescue","ember","water"]:
		check(record.rows.any(func(row:Dictionary)->bool:return row.id=="page:read:"+key),"chronicle "+key)
		var history:=story.panel(s,"read:"+key)
		check(history.rows.size()==1 and history.rows[0].id=="back","safe history "+key)
		if key=="water":check(history.body.contains("spark")==water_first,"well memory retains original order")
	check(before_read==var_to_bytes(s.story),"history is read only")
	game.session.move_to("field","",0,1,Vector2(-8,-4))
	game.session.interact(game.session.world.lookup("thomas"))
	var meeting:=story.panel(s,"arrival:0")
	check(meeting.body.contains("grandchildren")==(not choice.is_empty()),"Thomas recognises the incident")
	check(story.target(s)=="dungeon0","Old Mines objective")
	s.story.clears[0]=true
	s.story.seals=2
	var phrase: String={"":"sound of a spoon","spoon":"two taps","bowl":"chipped bowl"}[choice]
	check(story.panel(s,"altar").body.contains(phrase),"the memory the ritual takes")
	var return_phrase: String={"":"last dark window","spoon":"two taps","bowl":"chipped bowl"}[choice]
	check(story.panel(s,"renewal").body.contains(return_phrase),"ward consequence")
	print("Gate test ",slot," ",choice," well first ",water_first)

func run()->void:
	root.size=Vector2i(1280,720)
	game.testing=true
	game.touch_platform=true
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await settle()
	await passage(1,"bowl",false)
	game.controls.reduced=true
	await passage(2,"spoon",false)
	await passage(3,"",true)
	await game.music.shutdown()
	game.queue_free()
	await settle()
	print("Gate memory ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
