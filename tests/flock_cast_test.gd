extends SceneTree
## Scene-space measurements. Camera rotation may reorder surfaces, but
## cannot move the flock, the angler's hands, the line or its catch.
const Hero=preload("res://pilgrimage3d/hero.gd")
const Appearance=preload("res://actors/appearance.gd")
const State=preload("res://core/state.gd")
const Angling=preload("res://view/angling.gd")
const Fishing=preload("res://journey/fishing.gd")

class Measure extends "res://pilgrimage3d/atmosphere.gd":
	var points:=PackedVector3Array()
	var hand:=Vector3.INF
	var mouth:=Vector3.INF
	var bobber:=Vector3.INF
	var fish_size:=0.
	var body_axis:=Vector3.ZERO

	func _tri(a:Vector3,b:Vector3,c:Vector3,_tint:Color)->void:
		points.append(a)
		points.append(b)
		points.append(c)

	func _ribbon(a:Vector3,b:Vector3,_width:float,_ink:Color)->void:
		if hand==Vector3.INF:hand=a
		if is_equal_approx(_width,.016):bobber=b

	func _fish(p:Vector3,forward:Vector3,scale_:float,_wave:float,_species:String,landed:bool,_close:bool)->void:
		mouth=p if landed else p+forward*.31*scale_
		fish_size=scale_
		body_axis=forward

var failures:=0
var checks:=0
var worst:=0.
func expect(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=10:printerr("FAIL flock cast ",label)

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	call_deferred("run")

func tile(_at:Vector2i)->Dictionary:
	return {"ground":"grass","object":"","region":0}

func run()->void:
	var fx:=Measure.new()
	var hero:=Hero.new()
	var eye:=Camera3D.new()
	root.add_child(fx)
	root.add_child(hero)
	root.add_child(eye)
	var s:=State.new()
	s.tile_fn=tile
	s.pos=Vector2(2,2)
	for t:float in [0.,.8,3.,17.16,19.,22.]:
		fx._camera=Basis.IDENTITY
		fx.points.clear()
		fx._flock(s,t)
		var base:=fx.points.duplicate()
		expect(base.size()>=90,"live flock")
		for yaw:int in 12:
			fx._camera=Basis(Vector3.UP,yaw*TAU/12.)
			fx.points.clear()
			fx._flock(s,t)
			expect(base==fx.points,"orbit leaves birds in place")
	var rod:=Angling.new()
	rod.active=true
	rod.pool=Vector2i(2,3)
	rod.species="trout"
	hero.position=Vector3(2,0,2)
	for detailed:bool in [false,true]:
		for b:int in 3:
			var look:=Appearance.preset(0)
			look.body=b
			hero.configure(look,detailed)
			for i:int in 60:
				rod.age=i/30.
				s.elapsed=rod.age
				hero.pose(rod.age,0.,"fish",0.)
				fx.hand=Vector3.INF
				fx.sync(s,rod,false,eye,null,hero)
				var grip:Vector3=hero._hands[0].global_transform*Hero.Food.GRIP
				worst=maxf(worst,grip.distance_to(fx.hand))
				expect(grip.distance_to(fx.hand)<.0001,"rod follows palm")
	for species:String in Fishing.FISH:
		rod.species=species
		rod.landing=0.
		fx._cast(s,rod,false)
		var scale_at_bite:=fx.fish_size
		expect(scale_at_bite>0 and fx.mouth.distance_to(fx.bobber)<.0001,"fish at hook")
		var initial:=fx.mouth
		rod.landed(rod.pool,species)
		for step in 30:
			rod.landing=1.2-step/30.
			fx._camera=Basis.IDENTITY
			fx._cast(s,rod,false)
			var point:=fx.mouth
			var axis:=fx.body_axis
			if step==0:expect(point.distance_to(initial)<.0001,"continuous lift")
			expect(is_equal_approx(fx.fish_size,scale_at_bite),"fish size unchanged")
			expect(point.distance_to(fx.bobber)<.0001,"line holds fish")
			fx._camera=Basis(Vector3.UP,PI)
			fx._cast(s,rod,false)
			expect(point.is_equal_approx(fx.mouth) and axis.is_equal_approx(fx.body_axis),"camera leaves catch in place")
	for n in [hero,fx,eye]:n.free()
	print("Flock and fishing ",checks," checks, ",failures," failures. Peak grip-center distance ",worst," m")
	quit(int(failures!=0))
