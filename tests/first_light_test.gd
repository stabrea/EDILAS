extends SceneTree
## Purchase through the real menu, restart, then simulate losing the
## newest generation. Only use the temporary QA archive created for this test.
const Game=preload("res://main.gd")
const Forge=preload("res://community/forge_trade.gd")
const Water=preload("res://journey/waterworks.gd")
var checks:=0
var failures:=0
var g:=Game.new()

func expect(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL First Light ",label)

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func run()->void:
	root.size=Vector2i(1280,720)
	g.testing=true
	g.touch_platform=true
	g.field.use_3d=true
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	await process_frame
	var book:=g.archive
	if not book._directory.begins_with("user://test_") or book.occupied(1):
		quit(2)
		return
	g.session.begin(1,1927,0)
	g._activate()
	var s:=g.s
	var opening_gold:=s.gold
	var old_count:=s.count("sword")
	s.story.ember=true
	s.story.water=true
	s.story.arrivals[0]=true
	s.story.gate_memory="spoon"
	s.pos=Vector2(3,2)
	g.session.water.act(s,"pail:draw:0")
	g.session.water.act(s,"pail:sip:1")
	expect(Water.amount(s)==7,"drank one")
	s.pos=Vector2(7,1)
	for n in 750:g.session.step(1./30.,{"move":Vector2.ZERO})
	expect(Forge.on_tray(s),"finished sword")
	g._target()
	g._render(.1)
	g.field.refresh(s,g.session.world.lookup("garrett"),"",Vector2i.ZERO,true,false)
	g.field.set_guidance({"kind":"passage","id":"passage","p":Vector2(8,1),"name":"Approach"},true)
	var marker:=g.field._marker_layout()
	expect(marker.has("selected") and not marker.has("label"),"no route text over smith")
	expect(book.write(s),"first intact generation")
	g._open("social:npc:garrett")
	g._select("page:forge")
	g._select("blade:buy:1")
	expect(g.stack.is_empty(),"sale closes sheet")
	var bought:=book.read_slot(1)
	expect(bought!=null and bought.gold==opening_gold-Forge.PRICE and bought.count("sword")==old_count+1,"automatic post-sale checkpoint")
	if bought!=null:
		expect(not Forge.on_tray(bought) and Water.amount(bought)==7,"same stock and volume after load")
		var stale:=book.read_slot(1)
		expect(book.write(bought),"second complete generation")
		expect(not book.write(stale),"outdated copy protected")
		var latest:=book._current(1)
		if not latest.is_empty():
			var torn:=FileAccess.open(book._path(1,latest.copy),FileAccess.WRITE)
			if torn!=null:
				torn.store_8(1)
				torn.close()
			var recovered:=book.read_slot(1)
			expect(recovered!=null and not book.warning.is_empty(),"fallen back with warning")
			if recovered!=null:
				expect(recovered.gold==opening_gold-42 and recovered.count("sword")==old_count+1,"money and item atomic")
				expect(recovered.story.gate_memory=="spoon" and Water.amount(recovered)==7,"memory and water survive fallback")
				g.session.restore(recovered)
				expect(Forge.act(recovered,"blade:buy:1")=="" and not Forge.on_tray(recovered),"no second purchase")
				expect(book.write(recovered),"repair damaged generation")
				expect(book.read_slot(1)!=null and book.warning.is_empty(),"both copies intact")
	expect(not book.occupied(2),"other slot unchanged")
	await g.music.shutdown()
	g.queue_free()
	await process_frame
	print("First Light ",checks," checks, ",failures," failures")
	quit(int(failures>0))
