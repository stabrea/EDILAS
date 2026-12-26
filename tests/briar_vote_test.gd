extends SceneTree
const Game=preload("res://core/session.gd")
const District=preload("res://pilgrimage3d/beast_market.gd")
const Council=preload("res://community/briar_council.gd")
const Archive=preload("res://core/archive.gd")
var game:=Game.new()
var n:=0
var errors:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,note:String)->void:
	n+=1
	if not ok:
		errors+=1
		printerr("FAIL Briar ",note)

func use_action(place:String,what:String)->String:
	return game.modules.expedition.act(game.s,"site:%s:%s:%s"%[place,game.s.day,what])

func run()->void:
	for choice:String in Council.VALID:
		game.begin(1,1927,1)
		check(game.cross("beast_market"),"visit")
		var s:=game.s
		var model:=District.new()
		root.add_child(model)
		model.sync(s,false)
		var start:=model._sun.global_position
		check(use_action("beast_healer","hear_jun")=="","no remote vote")
		s.pos=Vector2(0,-2)
		check(use_action("beast_queen",choice)=="","hear both first")
		s.pos=Vector2(-4,-1)
		check(use_action("beast_healer","hear_jun")=="close","healer")
		check(use_action("beast_healer","hear_jun")=="","no repeated petition")
		s.pos=Vector2(0,-2)
		check(use_action("beast_queen",choice)=="","missing petition")
		s.pos=Vector2(4,-1)
		check(use_action("orchard_stall","hear_fox")=="close","grower")
		s.pos=Vector2(0,-2)
		check(use_action("beast_queen",choice)=="close","cast vote")
		check(use_action("beast_queen",choice)=="","cannot switch")
		model.sync(s,false)
		check(model._sun.global_position.distance_to(start)<.1,"departure")
		s.elapsed+=1.15
		model.sync(s,false)
		check(model._sun.global_position.y>3,"rise")
		var db:=Archive.new("vote_fixture",true)
		var data:Dictionary={}
		for k:String in db._types:data[k]=s.get(k)
		var restored:=db._hydrate(db._encode(1,1,var_to_bytes(data)),1)
		check(restored!=null and Council.keeper(restored)==choice and not restored.has_meta(Council.MOMENT),"persistent result only")
		model.sync(s,true)
		var apples:=choice=="harvest"
		var side:=1 if apples else -1
		var station:="orchard_stall" if apples else "beast_healer"
		check(absf(model._sun.global_position.x-4*side)<0.05 and not s.has_meta(Council.MOMENT),"reduced motion arrives")
		s.pos=Vector2(4*side,-1)
		var id:="apple" if apples else "poultice"
		var prior:=s.count(id)
		var share:=2 if apples else 1
		for day in 7:
			check(Council.keeper(s)==choice,"term")
			var before:=s.count(id)
			check(use_action(station,"collect")=="close","daily claim")
			check(s.count(id)==before+share,"actual reward "+id+" day "+str(day+1))
			check(use_action(station,"collect")=="" and s.count(id)==before+share,"one share")
			game.advance(1440)
			# Each apple batch expires on its third dawn. Poultices keep.
			var kept:=mini(day+1,2) if apples else day+1
			check(s.count(id)==prior+kept*share,"retained "+id+" after dawn "+str(day+1))
		check(use_action(station,"collect")=="" and Council.keeper(s)=="","expiration")
		s.pos=Vector2(0,-2)
		check(use_action("beast_queen",choice)=="","new mandate required")
		s.flags[Council.KEY]={"day":s.day+10,"keeper":"harvest","heard":3,"last":0}
		check(Council.keeper(s)=="" and Council.record(s).heard==0,"ignore damaged record")
		model.free()
	print("Briar vote ",n," checks ",errors," failures")
	quit(1 if errors else 0)
