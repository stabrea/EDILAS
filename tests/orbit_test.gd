extends SceneTree
## No disk writes. Travel uses the normal shuttle routes and the existing
## station reach gate. Run each half of the search in either order.
const Science=preload("res://community/science.gd")
const Session=preload("res://core/session.gd")
const Port=preload("res://pilgrimage3d/starport.gd")
const Archive=preload("res://core/archive.gd")
const Stock=preload("res://craft/stock.gd")
const Watch=preload("res://journey/contact.gd")
var session:=Session.new()
var lab:=Science.new()
var port:=Port.new()
var count:=0
var failures:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->void:
	count+=1
	if not ok:
		failures+=1
		printerr("FAIL orbit ",label)

func row(page:String,ending:String)->String:
	for r:Dictionary in lab.panel(session.s,page).rows:
		if r.id.ends_with(ending):return r.id
	return ""

func fly(stop:int)->void:
	var s:=session.s
	s.pos=Vector2(4,-1)
	check(session.modules.expedition.act(s,"site:shuttle:%d:fly%d"%[s.day,stop])=="close","legal flight")
	s.pos=Vector2(-4,-1)
	check(session.interact(session.world.lookup("signal_array"))=="go:science:signal","legal signal array")
	check(row("signal","page:tern")!="","discovery row")
	port.sync(s,false)
	check(port._tern.visible,"visible courier")

func restore()->void:
	var db:=Archive.new("orbit_fixture",true)
	var s:=session.s
	var fields:Dictionary={}
	for name:String in db._types:fields[name]=s.get(name)
	var serialized:=db._encode(s.slot,1,var_to_bytes(fields))
	var loaded:=db._hydrate(serialized,s.slot)
	check(loaded!=null and loaded.flags[Science.RUN]==s.flags[Science.RUN],"save safe")
	if loaded:session.restore(loaded)

func exercise(stop:int)->void:
	session.begin(1,1927,1)
	check(lab.act(session.s,"tern:1:0:1:listen")=="","no remote access")
	check(session.cross("starport"),"reach orbit")
	session.s.pos=Vector2(-4,-1)
	check(row("tern",":6")=="","no premature rescue")
	port.sync(session.s,false)
	check(not port._tern.visible,"no stray ship")
	fly(stop)
	var cmd:=row("tern",":listen")
	check(cmd!="" and Watch.start(session.s),"watch still available")
	check(lab.act(session.s,cmd)=="" and row("signal","page:tern")=="","no overlap with Skywatch")
	session.s.elapsed+=40
	Watch.tick(session.s)
	session.s.elapsed+=4
	Watch.tick(session.s)
	check(not Watch.active(session.s),"end watch")
	check(lab.act(session.s,cmd)=="close" and session.s.flags.get(Science.RUN)==stop,"register signal")
	check(lab.act(session.s,cmd)=="" and row("tern",":listen")=="","duplicate rejected")
	var first:=port._tern.mesh
	var where:=port._tern.position
	session.s.elapsed+=.5
	port.sync(session.s,false)
	check(port._tern.position!=where,"travelling cutter")
	restore()
	fly(3-stop)
	check(port._tern.mesh!=first,"lights distinguish stops")
	check(lab.act(session.s,cmd)=="","stale site")
	check(lab.act(session.s,row("tern",":listen"))=="close","second measurement")
	check(row("tern",":6")=="","cannot transmit off site")
	fly(0)
	port.sync(session.s,true)
	var still:=port._tern.transform
	session.s.elapsed+=1
	port.sync(session.s,true)
	check(port._tern.transform==still,"reduced motion honors stillness")
	var s:=session.s
	var before:=s.bag.duplicate()
	for ending in [":4",":5"]:
		var wrong:=row("tern",ending)
		check(wrong!="" and lab.act(s,wrong)=="" and s.bag==before and s.flags[Science.RUN]==3,"free retry")
	var solve:=row("tern",":6")
	s.pos=Vector2(0,3)
	check(lab.act(s,solve)=="","no reward from exit")
	s.pos=Vector2(-4,-1)
	s.bag={"sword":1,"wood":99*(Stock.CAPACITY-1)}
	check(lab.act(s,solve)=="" and s.flags[Science.RUN]==3,"keep observations when pack full")
	s.bag=before
	var crystals:=s.count("crystal")
	check(lab.act(s,solve)=="close" and s.count("crystal")==crystals+1,"rescue")
	check(lab.act(s,solve)=="" and s.count("crystal")==crystals+1,"single payment")
	port.sync(s,false)
	check(port._tern_mark==7 and port._tern.mesh!=first,"homebound running lights")
	restore()
	check(row("tern",":6")=="" and session.s.count("crystal")==crystals+1,"reward persists")
	check(lab.panel(session.s,"tern").body.contains("grandmother"),"letter")
	session.begin(2,2026,1)
	check(not session.s.flags.has(Science.RUN),"other record unaffected")

func run()->void:
	quit(1)
	root.add_child(port)
	for invalid:Variant in [-1,4,5,6,8,true,null,{},[],1.5,"7"]:
		check(not Science.valid({Science.RUN:invalid}),"malformed mission")
	for stop:int in [1,2]:exercise(stop)
	port.queue_free()
	await process_frame
	print("Orbital rescue ",count," checks ",failures," failures")
	quit(1 if failures else 0)
