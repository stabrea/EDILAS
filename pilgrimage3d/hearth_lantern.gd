extends Node3D
## Pivot at the handle. The glass follows the hand, with a delayed swing.
const Batch=preload("res://pilgrimage3d/prop_batch.gd")
const Figure=preload("res://pilgrimage3d/figures.gd")
const COLORS:={"marcus":"ca5736","lily":"79be56","elena":"289f9a","wanderer":"7855ae"}
const BRASS:=Color("f7b44d")
const IRON:=Color("38283e")
var wick:=OmniLight3D.new()
var glass:=MeshInstance3D.new()
var beat:=""
var time:=0.0

func _init(who:String)->void:
	name="HearthLantern"
	var m:=Batch.new()
	var enamel:=Color(COLORS[who])
	var hoop:Array=[]
	for i in 13:
		var a:=PI*i/12.0
		hoop.append(Vector3(.115*cos(a),-.147+.147*sin(a),0))
	m.timber.tube(hoop,[.012],BRASS,6)
	m.tube(Vector3(0,-.176,0),Vector3(0,-.10,0),.142,.043,enamel,8)
	m.tube(Vector3(0,-.188,0),Vector3(0,-.169,0),.139,.142,BRASS,8)
	m.tube(Vector3(0,-.396,0),Vector3(0,-.353,0),.093,.137,enamel,8)
	m.tube(Vector3(0,-.361,0),Vector3(0,-.348,0),.135,.135,BRASS,8)
	for i in 8:
		var a:=TAU*(i+.5)/8.0
		var p:=Vector3(.113*cos(a),0,.113*sin(a))
		m.tube(p+Vector3.DOWN*.185,p+Vector3.DOWN*.35,.009,.009,IRON,5)
	m.lit.tube([Vector3.DOWN*.186,Vector3.DOWN*.35],[.111],Color("ffe49b"),8)
	m.box(Vector3(0,-.266,.113),Vector3(.07,.07,.013),enamel,Vector3(0,0,PI/4))
	m.pot(Vector3(0,-.266,.122),Vector3.ONE*.019,BRASS,6)
	var meshes:=m.bake(true)
	var frame:=MeshInstance3D.new()
	frame.mesh=meshes[0]
	glass.mesh=meshes[1]
	add_child(frame)
	add_child(glass)
	wick.position=Vector3.DOWN*.27
	wick.light_color=Color("ffb365")
	wick.omni_range=1.28
	wick.shadow_enabled=false
	add_child(wick)

func play(actor:Figure,scene:String,still:bool,dt:float)->void:
	if beat!=scene or not visible:
		beat=scene
		time=0.0
	show()
	if not still:time=fposmod(time+clampf(dt,0,.1),6.0)
	var t:=2.3 if still else time
	var lit:=scene!="invite"
	var wave:=scene=="road"
	var lift:=(smoothstep(.1,1.55,t)-smoothstep(3.9,5.7,t)) if lit else .21+.09*sin(t*TAU/6)
	var look:=smoothstep(.72,1.8,t)-smoothstep(3.7,5.2,t) if lit else 0.0
	var sway:=0.0 if still else sin(t*TAU/3)
	var swing:=0.0 if still else sin(t*TAU/2)
	actor.occupation("",0,true)
	actor.rotation.y=.54+.16*look+.08*sway
	actor._head.rotation=Vector3(.39-.66*look+.07*swing,.44-.52*look,-.105*look)
	actor._body.rotation.z=-.055*lift
	var palm:=Vector3(.32+.14*lift,.35+.43*lift,.346+.041*sway)
	actor._reach(palm)
	var gesture:=Vector3(-.45+.10*sin(t*TAU),.69,.255) if wave else Vector3(-.085,.38,.23)
	actor._reach(Vector3(-.32,-.07,.20).lerp(gesture,look),-1)
	position=actor._body.transform*palm
	rotation=Vector3(.065*sway,.24*sway,.11*swing)
	glass.visible=lit
	wick.visible=lit
	wick.light_energy=.75+.15*lift+.04*swing
