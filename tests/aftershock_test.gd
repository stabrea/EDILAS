extends SceneTree
## Smoke and stone must follow the simulation without feeding back into it.
const Effects = preload("res://pilgrimage3d/arena_aftershock.gd")
const Arena = preload("res://arena/arena.gd")
const State = preload("res://core/state.gd")
const Patterns = preload("res://arena/patterns.gd")
const STEP := 1.0/60.0
var arena := Arena.new()
var fx := Effects.new()
var s := State.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, msg: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL debris ",msg)

func paint(quiet:=false) -> void:
	var a := s.arena
	var before := a.duplicate(true)
	fx.update_impact(a,Vector3(a.x/22.0,(Patterns.GROUND-a.y)/22.0,0.25),Vector3(a.bx/22.0,a.lift/22.0,-0.25),quiet)
	check(before==a,"read only")
	check(fx._events.size()<=Effects.LIMIT,"batch bound")
	check(fx._surface.visible==not fx._events.is_empty(),"invisible when empty")

func fresh(id: String) -> void:
	s.mode="arena"
	s.place=id
	s.hp=100
	s.stamina=100
	s.difficulty=1
	s.bag={"sword":1}
	s.weapon="sword"
	s.flags.appearance={"hood":0,"cloak":0}
	s.mark={"mastery":{"sword":1}}
	s.battle={"imprint_cd":0.0}
	arena.enter(s,id)
	paint()
	check(fx._events.is_empty(),"new encounter without false impact")

func heavy(in_reach: bool) -> void:
	fresh("marcus")
	if in_reach:s.arena.x=s.arena.bx-38.0
	for i in 29:
		arena.tick(s,STEP,{"heavy":i==0})
		paint()
		check(fx._events.size()==s.arena.attack_count,"one impact per committed strike")
	check(s.arena.attack_count==(1 if in_reach else 0),"weapon range")

func advance(time: float) -> void:
	s.arena.time+=time
	paint()

func run() -> void:
	root.add_child(fx)
	heavy(false)
	heavy(true)
	if fx._events.is_empty():
		fx.free()
		quit(1)
		return
	var mark := fx._events[0]
	check(mark.paths.size()==11 and mark.scatter.size()==10,"fracture and gravel")
	check(fx._mesh.get_surface_count()==1,"one surface")
	var impact := fx._mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = impact[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = impact[Mesh.ARRAY_COLOR]
	check(verts.size()==colors.size() and verts.size()>0,"full color geometry")
	var highest := 0.0
	for point: Vector3 in verts:
		highest=maxf(highest,point.y)
	check(highest>0.16 and highest<1.3,"gravel leaves the floor")
	paint()
	check(fx._events.size()==1 and fx._mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==verts,"pause")
	s.arena.bx+=48
	advance(0.08)
	check(mark.origin.x!=s.arena.bx/22.0,"floor marks stay put")
	for i in 10:advance(0.1)
	var cooled: PackedVector3Array = fx._mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(cooled.size()<verts.size(),"airborne debris disappears first")
	for point: Vector3 in cooled:
		check(is_equal_approx(point.y,Effects.BASE),"fracture lies flat on the floor")
	for i in 10:advance(0.1)
	check(fx._events.is_empty() and fx._mesh.get_surface_count()==0,"fades out")
	heavy(true)
	check(fx._events[0].paths==mark.paths,"deterministic replay")
	paint(true)
	check(fx._events.is_empty() and not fx._surface.visible,"quiet mode clears immediately")
	advance(0.016)
	check(fx._events.is_empty(),"reenable never replays prior hit")
	fresh("marcus")
	s.arena.action="heavy"
	s.arena.attack_count=1
	advance(STEP)
	check(fx._events.is_empty(),"ward absorbed")
	s.arena.life-=1
	advance(STEP)
	check(fx._events.is_empty(),"indirect damage")
	s.arena.attack_count=2
	s.arena.life-=1
	s.arena.lift=26.0
	advance(STEP)
	check(fx._events.is_empty(),"airborne target")
	fresh("slime")
	for i in 220:
		arena.tick(s,STEP,{})
		paint()
		if s.arena.state=="strike":
			break
		check(fx._events.is_empty(),"never on tell")
	check(s.arena.move=="bounce" and fx._events.size()==1,"real royal bounce")
	check(is_equal_approx(fx._events[0].origin.x,s.arena.target/22.0),"boss lands at committed target")
	fresh("stone")
	s.arena.move="split"
	Patterns.aim(s.arena)
	s.arena.state="tell"
	advance(STEP)
	s.arena.state="strike"
	advance(STEP)
	check(fx._events.size()==3,"three hammers")
	for i in 3:
		check(is_equal_approx(fx._events[i].origin.x,s.arena.zones[i].get_center().x/22.0),"from attack shape")
	advance(STEP)
	check(fx._events.size()==3,"no strike spam")
	for i in 3:
		s.arena.action="heavy"
		s.arena.attack_count+=1
		s.arena.life-=1.0
		advance(STEP)
	check(fx._events.size()==Effects.LIMIT and fx._mesh.get_surface_count()==1,"recycle oldest at capacity")
	check(fx._mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size()<=Effects.LIMIT*450*3,"bounded geometry")
	fresh("sovereign")
	s.arena.grounded=false
	s.arena.dash=0.235
	s.arena.y=174.0
	advance(STEP)
	check(fx._events.is_empty(),"air dash")
	var shelf:=Patterns.ledges(s.arena)[0]
	s.arena.x=shelf.get_center().x
	s.arena.y=shelf.position.y
	s.arena.grounded=true
	s.arena.dash=0.0
	advance(STEP)
	check(fx._events.size()==1 and fx._events[0].paths.is_empty(),"light landing")
	check(is_equal_approx(fx._events[0].origin.y,(Patterns.GROUND-shelf.position.y)/22.0+Effects.BASE),"pad height")
	s.arena.erased=1
	advance(STEP)
	check(fx._events.is_empty(),"removed support")
	fresh("marcus")
	arena.tick(s,STEP,{"dodge":true})
	paint()
	check(fx._events.size()==1 and fx._events[0].paths.is_empty(),"ground dodge")
	for i in 9:
		arena.tick(s,STEP,{})
		paint()
		check(fx._events.size()==1,"no dash spam")
	s.arena.time=0.0
	paint()
	check(fx._events.is_empty(),"rewind")
	fx.free()
	print("Arena debris ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)

