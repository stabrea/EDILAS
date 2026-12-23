extends SceneTree
## Check the real combat effects batch, with one event on the attack clock.
const View = preload("res://pilgrimage3d/combat_effects.gd")
const FX = preload("res://combat/effects.gd")
const Catalog = preload("res://combat/catalog.gd")
const State = preload("res://core/state.gd")
const Combat = preload("res://combat/combat.gd")
const Foes = preload("res://combat/encounters.gd")
const Stock = preload("res://craft/stock.gd")
var s := State.new()
var fx := View.new()
var checks := 0
var failures := 0
var peak := 0

func check(ok: bool,msg: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL field stroke ",msg)

func _batch_valid() -> bool:
	var n := fx._points.size()
	if n==0 or n!=fx._tints.size() or fx._faces.size()%3!=0: return false
	for i: int in fx._faces:
		if i<0 or i>=n: return false
	for color: Color in fx._tints:
		if color.a<0 or color.a>1 or not is_finite(color.a): return false
	return fx._batch.get_surface_count()==1 and fx._batch.get_aabb().is_finite()

func _arc(id: String,heavy: bool,aim: Vector2) -> void:
	var spec: Dictionary = Catalog.WEAPONS.get(id,Catalog.WEAPONS.sword)
	var reach: float = spec.reach
	s.battle.fx.clear()
	s.battle.heavy = heavy
	FX.add(s,"arc",s.pos,s.pos+aim*reach,FX.SUN,0.17,id,reach)
	var still := 0
	var poses := {}
	for i in 12:
		s.battle.fx[0].time = 0.17*(1.0-i/12.0)
		var source := var_to_bytes(s.battle)
		fx.sync(s,false)
		var triangles := fx._faces.size()/3
		peak = maxi(peak,triangles)
		check(triangles<=396 and _batch_valid(),id+" one stable batch")
		var inside := true
		for p: Vector3 in fx._points:
			var offset:=Vector2(p.x,p.z)-s.pos
			if p.y<0.06 or offset.length()>reach+0.0001 or (id!="spin" and offset.normalized().dot(aim)<spec.arc-0.0001):
				inside=false
				break
		check(inside,id+" within hit sector and above ground")
		poses[hash(fx._points)] = true
		if id=="sword" and i==0:
			var edge := fx._batch.get_aabb()
			check(absf(edge.end.y-(2.48 if heavy else 1.56))<0.05,"loading height")
			var tip := Vector3(s.pos.x,1.17,s.pos.y)+Vector3(aim.x,0,aim.y)*reach*(1.0 if heavy else 0.95)
			var found := false
			for p: Vector3 in fx._points:
				if p.distance_to(tip)<0.01: found=true
			check(found,"contact tip")
		fx.sync(s,true)
		if i==0: still=hash(fx._points)
		check(hash(fx._points)==still and _batch_valid(),id+" reduced geometry")
		check(source==var_to_bytes(s.battle),id+" read-only")
	check(poses.size()==12,id+" live progression")

func _strike_timing(game: Combat,heavy: bool,hz: int) -> void:
	var pilgrim := State.new()
	pilgrim.mode = "dungeon"
	pilgrim.place = "dungeon0"
	pilgrim.trade_fn = Stock.trade
	game.start(pilgrim)
	var foe := Foes.create(pilgrim,"wolf",Vector2.RIGHT,0,"Wild Wolf")
	pilgrim.battle.mobs.append(foe)
	var points: Array[Vector2i] = []
	var contact := -1
	var blade := -1
	var spark := -1
	var original: float = foe.hp
	for tick: int in ceili(0.59*hz):
		var key := {"aim":Vector2.RIGHT}
		if tick==0:
			key["heavy" if heavy else "attack"]=true
		game.tick(pilgrim,1.0/hz,points,key)
		var before := var_to_bytes(pilgrim.battle)
		fx.sync(pilgrim,false)
		check(var_to_bytes(pilgrim.battle)==before,"render never alters hit timing")
		if contact==-1 and foe.hp<original: contact=tick
		for f: Dictionary in pilgrim.battle.fx:
			if blade==-1 and f.style=="arc": blade=tick
			if spark==-1 and f.style=="spark": spark=tick
	check(contact>0 and contact==blade and contact==spark,"effects match actual contact at %d Hz"%hz)


func _run() -> void:
	root.add_child(fx)
	var game:=Combat.new()
	s.mode="dungeon"
	s.place="dungeon0"
	s.trade_fn=Stock.trade
	game.start(s)
	s.pos=Vector2(-17,13)
	for id: String in ["sword","axe","hammer","dual","claws","spin","scythe","shield"]:
		for heavy: bool in [false,true]:
			_arc(id,heavy,Vector2(3,-4).normalized())
			_arc(id,heavy,Vector2.LEFT)
	s.battle.fx.clear()
	var m := Foes.create(s,"wolf",s.pos+Vector2.RIGHT,0,"Wild Wolf")
	s.battle.mobs.append(m)
	m.tell = 0.6
	m.tell_total = 0.75
	m.line = true
	m.target = s.pos
	m.radius = 0.48
	fx.sync(s,false)
	var warning := fx._points.duplicate()
	FX.add(s,"spark",m.p,m.p,FX.ICE,0.23)
	FX.add(s,"arc",s.pos,s.pos+Vector2.RIGHT*1.95,FX.SUN,0.17,"sword",1.95)
	fx.sync(s,false)
	check(fx._points.slice(-warning.size())==warning,"tells get final pass")
	s.battle.mobs.clear()
	s.battle.fx.remove_at(1)
	var quiet := 0
	for i in 12:
		s.battle.fx[0].time=0.23*(1-i/12.0)
		fx.sync(s,false)
		check(_batch_valid() and fx._faces.size()<=34*3,"bounded spark burst")
		fx.sync(s,true)
		if i==0: quiet=hash(fx._points)
		check(quiet==hash(fx._points),"no secondary motion")
	FX.tick(s,1)
	fx.sync(s,false)
	check(fx._batch.get_surface_count()==0,"all effects expire")
	for hz: int in [30,60,120]:
		for heavy: bool in [false,true]:
			_strike_timing(game,heavy,hz)
	fx.free()
	print("Field strokes ",checks," checks, ",failures," failures. Peak ",peak," triangles per stroke")
	quit(1 if failures else 0)

func _initialize() -> void:
	_run.call_deferred()

