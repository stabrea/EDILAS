extends SceneTree
const Game=preload("res://core/session.gd")
const Grid=preload("res://world/crossings.gd")
const Skyline=preload("res://pilgrimage3d/skyline.gd")
const Archive=preload("res://core/archive.gd")
var g:=Game.new()
var city:=Skyline.new()
var n:=0
var failed:=0
func check(ok: bool,label: String)->void:
	n+=1
	if not ok:
		failed+=1
		printerr("FAIL ",label)
func use_cmd(cmd:String,station:="tram")->String:
	return g.modules.expedition.act(g.s,"site:%s:%d:%s"%[station,g.s.day,cmd])
func _initialize()->void:
	run.call_deferred()
func run()->void:
	quit(1)
	root.add_child(city)
	g.begin(1,1927,1)
	check(g.cross("skyline"),"district")
	city.sync(g.s,false)
	check(city._lamp==null and use_cmd("diner")=="","unchanged and out of reach")
	g.s.pos=Vector2(0,-2)
	var gold:=g.s.gold
	check(use_cmd("rail")=="close" and not Grid.surplus(g.s),"select before work")
	city.sync(g.s,false)
	var a:=city._pulse.position
	g.s.elapsed+=.5
	city.sync(g.s,false)
	check(city._lamp.visible and city._pulse.position!=a and city._lamp.light_color==Skyline.ICE,"blue power")
	city.sync(g.s,true)
	a=city._pulse.position
	g.s.elapsed+=.3
	city.sync(g.s,true)
	check(city._pulse.position==a,"quiet")
	check(use_cmd("shift")=="do:shift" and use_cmd("shift")=="" and g.s.gold==gold+18,"one shift")
	check(use_cmd("diner")=="close","switch")
	city.sync(g.s,true)
	check(city._lamp.visible and city._lamp.light_color!=Skyline.ICE and not city.get_node("RailPower").visible,"amber lights")
	g.s.pos=Vector2(4,-1)
	g.s.gold=0
	check(use_cmd("hot","diner")=="" and Grid.surplus(g.s),"failure")
	g.s.gold=100
	check(use_cmd("hot","diner")=="close" and g.s.gold==94 and use_cmd("hot","diner")=="","one lunch")
	var db:=Archive.new("power_fixture",true)
	var data:Dictionary={}
	for k: String in db._types:data[k]=g.s.get(k)
	var old:=db._hydrate(db._encode(1,1,var_to_bytes(data)),1)
	check(old!=null and not Grid.surplus(old) and Grid.circuit(old)=="diner","reload")
	g.s.pos=Vector2(0,-2)
	g.s.stamina=10
	use_cmd("rail")
	check(use_cmd("draw")=="" and g.s.stamina==10,"cannot double spend")
	g.advance(1440)
	check(not Grid.surplus(g.s) and use_cmd("shift")=="do:shift","another day")
	g.s.stamina=10
	check(use_cmd("draw")=="close" and g.s.stamina==40 and use_cmd("draw")=="","charge once")
	check(use_cmd("normal")=="close","reset")
	city.sync(g.s,false)
	check(not city._lamp.visible and not city._rail.visible and not city._pulse.visible,"no residue")
	city.free()
	print("Skyline power ",n," checks ",failed," failures")
	quit(1 if failed else 0)
