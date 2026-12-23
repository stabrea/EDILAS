extends SceneTree
## A player must be able to reach every station from the normal entrance.
const Game = preload("res://main.gd")
const Routes = preload("res://world/crossings.gd")
var g := Game.new()
var checks := 0
var errors := 0
var capture := false

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	capture=DisplayServer.get_name()!="headless" and "--capture" in OS.get_cmdline_user_args()
	run.call_deferred()

func expect(ok: bool, what: String) -> void:
	checks+=1
	if not ok:
		errors+=1
		printerr("FAIL crossing ",what)

func settle() -> void:
	for i in 5: await process_frame

func snap(name: String) -> void:
	if not capture:return
	await settle()
	await RenderingServer.frame_post_draw
	expect(root.get_texture().get_image().save_png("res://evidence/check-"+name+".png")==OK,"photo")

func click_choice(key: String) -> bool:
	for b: Button in g.folio.rows:
		if str(b.get_meta("id","")).begins_with(key):
			b.pressed.emit()
			return true
	printerr("Missing choice ",key," in ",g.stack)
	return false

func walk(dest: Vector2) -> bool:
	for i in 240:
		var delta:=dest-g.s.pos
		if delta.length()<=0.086:return true
		g.session.step(1.0/60.0,{"move":delta.normalized()})
	return false

func interact(id: String) -> void:
	var anchor := g.session.world.lookup(id)
	if not anchor.is_empty():
		var reply:=g.session.interact(anchor)
		g._dispatch(reply)
	else:
		expect(false,"no anchor "+id)

func run() -> void:
	g.testing=true
	root.add_child(g)
	await settle()
	g.field.use_3d=true
	g.session.begin(1,1927,1)
	g._activate()
	g.set_process(false)
	g.set_physics_process(false)
	g.s.flags.hints=false
	var origin:=g.s.pos
	g.s.battle.aggro=true
	expect(not g.session.cross("world_tree"),"no escape from combat")
	g.s.battle.aggro=false
	expect(not g.session.cross("unknown"),"reject unknown")
	for place: String in ["hours_palace","world_tree","starport","beast_market","skyline","clinic","academy"]:
		g._open("root:pause")
		expect(click_choice("go:root:wayglass"),"pause offers Wayglass")
		await settle()
		expect(g.wayglass.visible,"screen visible")
		g.wayglass.rows[0].pressed.emit()
		expect(g.stack.back()=="expedition:routes" and not g.wayglass.visible,"routes")
		expect(click_choice("do:cross:"+place),"cross to "+place)
		if g.s.place!=place:
			expect(false,"arrival "+place)
			break
		expect(not g.paused() and g.s.mode=="room","in control")
		g._render(0.033)
		await snap(place)
		var restored:=g.archive.read_slot(1)
		expect(restored!=null and restored.place==place and restored.mode=="room","checkpoint "+place)
		expect(not g.session.cross("world_tree"),"no nested portal")
		for i in 3:
			var id: String=Routes.STOPS[place][i][0]
			var target:=Vector2(Routes.TARGETS[i])+Vector2.DOWN
			expect(g.session.interact(g.session.world.lookup(id))=="","reach rejection "+id)
			expect(walk(Vector2(0,1)) and walk(Vector2(target.x,1)) and walk(target),"approach "+id)
			g._render(0.016)
			interact(id)
			expect(not g.stack.is_empty(),"open station "+id)
			if id=="demon_palace":
				expect(click_choice("vow:review:"),"ask about pact")
				expect(click_choice("vow:accept:"),"accept pact")
				expect(g.s.flags.covenant.branch=="bound","pact is real")
			elif id=="yggdrasil":
				expect(click_choice("vow:meet:"),"meet guardian")
				expect(click_choice("vow:review:"),"read terms")
				expect(click_choice("vow:cut:"),"permanent release")
				expect(g.s.flags.covenant.branch=="freed","mortal")
			elif id=="shuttle":
				expect(click_choice("site:shuttle:%d:fly1"%g.s.day),"fly to Lys")
				expect(g.s.flags.get("sky_destination")==1,"Lys orbit")
			elif id=="tram":
				var gold:=g.s.gold
				var minute:=g.s.minute
				expect(click_choice("site:tram:"),"start shift")
				expect(g.s.gold==gold+18 and g.s.minute==minute+60,"one shift")
				expect(g.session.modules.expedition.act(g.s,"site:tram:%d:shift"%g.s.day)=="" and g.s.gold==gold+18,"no duplicate wages")
			elif id=="practice":
				g._resume()
				for hit in 3:
					g.session.step(1.0/60,{"aim":Vector2.UP,"attack":true,"heavy":hit==2})
					for tick in 53:g.session.step(1.0/60,{})
				expect(g.s.flags.get("crossing_practice")==g.s.day,"live dummy combo")
			g._resume()
			expect(walk(Vector2(target.x,1)) and walk(Vector2(0,1)),"return from "+id)
		expect(walk(Vector2(0,3)),"exit approach")
		interact("exit")
		expect(g.s.mode=="field" and g.s.pos.is_equal_approx(origin),"home without warp")
		g._render(0.016)
	expect(g.save(false),"save after excursions")
	g._title()
	g._action("continue")
	await settle()
	expect(g.s!=null and g.s.flags.get("covenant",{}).get("branch")=="freed","reopen after release")
	expect(not g.archive.occupied(2),"neighbouring record untouched")
	await g.music.shutdown()
	g.queue_free()
	await process_frame
	print("Crossings ",checks," checks, ",errors," failures")
	quit(1 if errors else 0)
