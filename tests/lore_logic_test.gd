extends SceneTree
## Exercise the same story routes as play, including saved freight and
## in-world receipt permissions. Fixtures position the actor at named sites.
const Main=preload("res://main.gd")
const Session=preload("res://core/session.gd")
const Cargo=preload("res://depths/cargo.gd")
const Echo=preload("res://beyond/shadow.gd")
const Courts=preload("res://beyond/courts.gd")
const Memory=preload("res://beyond/memories.gd")
var game:=Main.new()
var checks:=0
var failures:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL lore ",label)

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func has(page:Dictionary,id:String)->bool:
	for item:Dictionary in page.rows:
		if item.id==id:return true
	return false

func memorial()->void:
	for memory:String in ["","bowl","spoon"]:
		var run:=Session.new()
		run.begin(1,1927,0)
		var s:=run.s
		if memory!="":s.story.gate_memory=memory
		s.pos=Vector2(run.world.lookup("thomas").p)
		check(run.interact(run.world.lookup("thomas"))=="go:story:arrival:0","meet Thomas")
		var place:="schoolhouse" if memory=="" else "bedroom"
		var spoken:String=run.story.panel(s,"arrival:0").body
		check(spoken.contains(place),"thorn location")
		s.cycle=2
		var before:=var_to_bytes(s.story)
		var replay:=run.story.panel(s,"read:arrival:0")
		check(replay.body.contains(spoken) and not replay.body.contains("paving stone"),"same incident in journal")
		check(replay.body.contains("Willowbrook") and replay.body.contains("Architects"),"retain grandmother and cycle accounts")
		check(replay.rows.size()==1 and replay.rows[0].id=="back" and before==var_to_bytes(s.story),"read only")

func expedition()->void:
	var run:=Session.new()
	run.begin(1,1927,0)
	var s:=run.s
	for i in 7:s.visited["town%d"%i]=i!=5
	var prior:int=s.mark.resolve
	run.beyond.act(s,"medal:road")
	check(s.mark.resolve==prior,"a false visit is not a visit")
	s.visited.town5=true
	for i in 2:run.beyond.act(s,"medal:road")
	check(s.mark.resolve==prior+1,"road reward once")
	var log:Dictionary=s.flags.beyond
	log.shadow_echoes={"0":{"choice":"a","delivered":false}}
	check(Echo.record(s,0).body.contains("Find the spool"),"uncollected lead")
	log.finds.shadow=true
	for payment in [false,true]:
		log.settled.shadow=payment
		check(not Echo.record(s,0).body.contains("Find the spool") and Echo.record(s,0).body.contains("Eldric"),"no second spool after return")
		check(not Echo.panel(s).body.contains("after finding"),"no stale panel")
	s.ending="sacrifice"
	check(Courts.panel(s,"dungeon8").body.contains("Recover"),"court opening condition")
	log.finds.dungeon8=true
	check(Courts.panel(s,"dungeon8").body.contains("alone"),"a witness is optional")
	log.settled.dungeon8=false
	check(Courts.panel(s,"dungeon8").body.contains("have a witness"),"paid return also earns trust")
	log.receipt={"place":"dungeon8","title":"Report","body":"Collected."}
	s.unlocked=1
	run.move_to("dungeon","dungeon8",1,3)
	check(not s.near("stairs"),"start away from landing")
	check(not has(run.beyond.panel(s,"receipt"),"do:exit"),"no instant retreat via old receipt")
	s.pos=Vector2(run.world.lookup("stairs").p)
	var receipt:=run.beyond.panel(s,"receipt")
	check(has(receipt,"do:exit") and has(receipt,"page:court:dungeon8"),"real landing still grants exit and hearing")
	s.cycle=3
	s.companion="garrett"
	log.answer="a"
	check(is_equal_approx(Memory.bonus(s,"power"),.2),"friend bonus traveling")
	run.fight("harvest",true)
	check(s.mode=="arena" and Memory.bonus(s,"power")==0.,"solo arena has no companion power")
	run._resolve_match("lost")
	check(is_equal_approx(Memory.bonus(s,"power"),.2),"friend bonus on return")

func freight()->void:
	game.session.begin(2,1927,0)
	var s:=game.session.s
	s.chapter=2
	s.unlocked=1
	s.story.arrivals[0]=true
	s.story.clears[0]=true
	s.flags.ritual=true
	var d:Dictionary=s.flags.depths
	game._activate()
	game.session.move_to("dungeon","strata",1,6)
	var ledger:=game.session.world.lookup("ledger")
	s.pos=game.session.safe_point(Vector2(ledger.p)+Vector2.DOWN)
	check(game.save(false),"baseline before finding Nell's record")
	check(game.session.interact(ledger)=="go:mines:ledger:6","read found ledger")
	var stored:=game.archive.read_slot(2)
	check(stored!=null and stored.flags.depths.found.has(6),"record saved before next movement")
	game.session.move_to("field","",0,1,Vector2(14,-5))
	s.pos=Vector2(game.session.world.lookup("dungeon0").p)+Vector2.DOWN
	d.highest=15
	d.hauls={10:"sealed",15:"sealed"}
	check(game.save(false),"hoist and stock fixture")
	for action:String in ["keep:10","refund:10","share:15"]:
		var f:=action.get_slice(":",1)
		game._open("mines:hold:"+f)
		check(has(game.folio._source_data,action),"offered "+action)
		game._select(action)
		stored=game.archive.read_slot(2)
		check(d.hauls[int(f)]==("kept" if action=="keep:10" else "sent"),"actual decision "+action)
		check(stored!=null and stored.flags.depths==d and stored.bag==s.bag and stored.social.bonds==s.social.bonds,"atomic saved shipment "+action)
		game._resume()
	check(d.restored.get(1,false) and Cargo.RESTORE[1][4].contains("crop"),"seed house effect describes every crop")

func run()->void:
	game.testing=true
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	if not game.archive._directory.begins_with("user://test_") or game.archive.occupied(2):
		quit(2)
		return
	memorial()
	expedition()
	freight()
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Lore routes ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
