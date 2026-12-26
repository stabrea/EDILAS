extends SceneTree
## Exercise the same save, movement chart and atlas APIs as gameplay. No
## player data or generated terrain is modified by looking up a map pin.
const Session=preload("res://core/session.gd")
const Archive=preload("res://core/archive.gd")
const Frontier=preload("res://world/frontier.gd")
const Atlas=preload("res://cartography/map.gd")
const Guide=preload("res://ui/guidance.gd")
var checks:=0
var errors:=0

func expect(ok:bool,label:String)->void:
	checks+=1
	if ok:return
	errors+=1
	if errors<12:printerr("FAIL ",label)

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	var g:=Session.new()
	g.begin(1,1927,0)
	var s:=g.s
	var world:=g.world
	var db:=Archive.new("test_world_logic_%d"%OS.get_process_id(),true)
	s.unlocked=1
	s.elapsed=13.
	s.visited.town1=false
	expect(db.write(s),"archive accepts unknown town flag")
	var loaded:=db.read_slot(1)
	if not loaded:quit(1);return
	g.restore(loaded)
	s=g.s
	var panel:=Atlas.new()
	panel._state=s
	panel._selected=world.lookup("town1")
	expect(not panel._can_travel(),"atlas denies unknown destination")
	expect(Guide.cue(s,{},false).is_empty(),"no premature travel lesson")
	var pos:=s.pos
	var minute:=s.minute
	g.warp("town1")
	expect(pos==s.pos and minute==s.minute,"no warp to unvisited town")
	s.pos=Vector2(world.lookup("town1").p)+2.*Vector2.DOWN
	g._chart()
	expect(s.visited.town1 and panel._can_travel(),"arrival upgrades false survey stamp")
	s.pos=pos
	g.warp("town1")
	expect(s.near("town1") and s.minute==minute+30,"travel only after actual visit")
	var key:="wild:-1,0"
	s.visited[key]=false
	s.pos=Frontier.ENTRY
	g._chart()
	expect(s.visited[key],"entering frontier repairs unknown stamp")
	s.pos=Vector2.ZERO
	var before:=s.visited.duplicate()
	panel._chart.survey(s,world)
	panel._populate(world)
	var found:=world.lookup(key)
	expect(not found.is_empty() and found in panel._sites,"named site remains listed after walking home")
	if found:
		panel._selected=found
		expect(panel._status(found)=="Visited" and not panel._can_travel(),"landmark permits navigation only")
		expect(found.p==Frontier.ENTRY and found.name==world.tile(found.p).landmark,"same title and physical location")
	expect(s.visited==before,"no discoveries from opening map")
	panel.pinned.connect(func(id:String)->void:s.flags.pin=id)
	panel._request_pin()
	expect(s.flags.get("pin","")==key,"pin through the actual atlas signal")
	expect(db.write(s),"can store wilderness pin")
	g.restore(db.read_slot(1))
	s=g.s
	expect(world.lookup(s.flags.get("pin",""))==found and not found.is_empty(),"pinned location survives reload")
	g.move_to("room","home",0)
	expect(world.lookup(key).is_empty(),"outside pin never resolves in interior")
	panel.free()
	for seed_value in [0,1,-1,1927,2147483647]:
		g.begin(1,seed_value,0)
		s=g.s
		s.unlocked=6
		for address in [Vector2i(-1,0),Vector2i(-3,2),Vector2i(16,-18),Vector2i(-100,52)]:
			var original:=world.atlas.frontier._create(address)
			var p:Vector2i=Frontier.OFFSET+address*Frontier.SIDE+original.center
			var t:=world.tile(p)
			expect(t.landmark_id==original.id and t.landmark==original.title,"same generated map identity")
			expect(world.lookup(original.id).is_empty(),"no marker for undiscovered site")
			s.pos=p
			g._chart()
			var marker:=world.lookup(original.id)
			expect(marker.get("p")==p and marker.get("name")==t.landmark,"revisit "+original.id)
		s.pos=Frontier.crossing(seed_value)
		g._chart()
		expect(world.lookup("wild:moonwash").get("p")==Frontier.crossing(seed_value),"moonwash bridge")
		s.unlocked=0
		expect(world.lookup("wild:moonwash").is_empty(),"cannot see marker beyond chapter gate")
		for invalid in ["wild:0,0","wild:01,0","wild:1,1,1","wild:moon","wild:1.1,1","wild:","wild:99999999999999,0"]:
			s.visited[invalid]=true
			expect(world.lookup(invalid).is_empty(),"invalid landmark "+invalid)
	print("WORLD LOGIC ",checks," checks, ",errors," failures")
	quit(int(errors>0))
