extends SceneTree
## Compare the trail with the actual rendered boots, including a change of
## direction. Use an in-memory patch to isolate mud, wet stone and bridges.
const Air = preload("res://pilgrimage3d/atmosphere.gd")
const Hero = preload("res://pilgrimage3d/hero.gd")
const State = preload("res://core/state.gd")
const Wet = preload("res://pilgrimage3d/wet_path.gd")
class Patch extends RefCounted:
	var anchors := []
	var land := {"ground":"grass","solid":false,"region":0}
	func tile(_p: Vector2i) -> Dictionary:
		return land

class Sample extends Node3D:
	var triangles := 0
	var rings := 0
	var drops := 0
	func _tri(_a: Vector3,_b: Vector3,_c: Vector3,_ink: Color) -> void:
		triangles+=1
	func _arc(_p: Vector3,_radius: float,_start: float,_angle: float,_tint: Color,_n: int) -> void:
		rings+=1
	func _glint(_p: Vector3,_w: float,_h: float,_ink: Color) -> void:
		drops+=1

var checks := 0
var failures := 0
var s := State.new()
var air := Air.new()
var hero := Hero.new()
var world := Patch.new()
var camera := Camera3D.new()
var track := air.wet_path

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=8: printerr("FAIL wet path ",label)

func frame(speed: float,dt: float,still: bool=false) -> void:
	s.elapsed+=dt
	s.pos+=Vector2(hero.basis.z.x,hero.basis.z.z)*speed*dt
	hero.position=Vector3(s.pos.x,0,s.pos.y)
	hero.pose(s.elapsed,1.0 if speed else 0.0,"walk" if speed else "idle",0.0)
	hero.trail_pose(s.elapsed,1.0 if speed else 0.0,0.0,0.0,-1.0,still)
	air.sync(s,null,still,camera,world,hero)

func walk(hz: int,speed: float) -> void:
	var hits: Array[int]=[0,0]
	for tick in 4*hz:
		var before:=track.revision
		frame(speed,1.0/hz)
		check(track.prints.size()<=Wet.LIMIT,"bounded marks")
		if track.revision==before or track.prints.is_empty(): continue
		var mark: Dictionary=track.prints.back()
		if mark.time!=s.elapsed: continue
		var i: int=mark.foot
		hits[i]+=1
		var boot := hero._feet[i].global_transform
		var heel := boot*Wet.HEEL
		var toe := boot*Wet.TOE
		var planted := heel if heel.y<toe.y else toe
		check(hero._gait._planted[i] and absf(planted.y)<0.008,"planted foot")
		check(boot.basis.z.dot(mark.forward)>0.80,"follows boot direction")
		check(absf(planted.distance_to(mark.center)-0.151)<0.003,"heel to center")
		check(air._batch.get_surface_count()==1,"single batch with rain and tracks")
	print("Wet contacts ",hz," Hz at ",speed," m/s ",hits)
	check(mini(hits[0],hits[1])>=3 and absi(hits[0]-hits[1])<=1,"alternating contacts")

func splash() -> void:
	var sample := Sample.new()
	var pond := Wet.basin(Vector2i.ZERO)
	var boot := Transform3D(Basis.IDENTITY,Vector3(pond.x,0.111,pond.z-0.063))
	track._clear()
	world.land.ground="road"
	track._plant(s,boot,1,world,0.5)
	track.draw(sample,s.elapsed+0.06)
	check(sample.rings==1 and sample.drops==5 and sample.triangles==12,"pool ring, spray, sole")
	track._clear()
	world.land.ground="stone"
	track._plant(s,boot,1,world,0.5)
	track.draw(sample,s.elapsed+0.06)
	check(sample.rings==1 and sample.drops==5 and sample.triangles==24,"stone only takes a damp print")
	track._clear()
	for kind: String in ["water","hazard","wall"]:
		world.land.ground=kind
		track._plant(s,boot,1,world,0.5)
	world.land.ground="road"
	world.land.bridge=true
	track._plant(s,boot,1,world,0.5)
	world.land.erase("bridge")
	s.blocks[Vector2i.ZERO]=["floor"]
	track._plant(s,boot,1,world,0.5)
	s.blocks.clear()
	boot.origin.y+=0.10
	track._plant(s,boot,1,world,0.5)
	check(track.prints.is_empty(),"no water, bridge, blocked or airborne marks")
	sample.free()

func run() -> void:
	root.add_child(air)
	root.add_child(hero)
	root.add_child(camera)
	s.tile_fn=world.tile
	s.weather="storm"
	s.pos=Vector2(-1.7,-4.5)
	hero.configure(Hero.Appearance.preset(0),false)
	frame(0.0,0.0)
	check(track.prints.is_empty(),"no false stamp on spawn")
	walk(60,1.32)
	hero.rotation.y=PI*0.5
	walk(30,4.10)
	var boot := hero._feet[0] as MeshInstance3D
	var shared := boot.mesh.surface_get_material(0) as ShaderMaterial
	var local := boot.material_override as ShaderMaterial
	check(local!=shared and local.get_shader_parameter("weave")==shared.get_shader_parameter("weave"),"shared grain only")
	check(local.get_shader_parameter("wetness")==1.0 and local.get_shader_parameter("mud")>0.0,"wet and muddy boot")
	check(shared.get_shader_parameter("wetness")!=1.0,"other sessions dry")
	var revision := track.revision
	for i in 5: air.sync(s,null,false,camera,world,hero)
	check(revision==track.revision,"no replant during pause")
	hero.configure(Hero.Appearance.preset(2),true)
	frame(0.0,0.016)
	check(hero._cape.material_override.get_shader_parameter("wetness")==1.0,"new outfit remains wet")
	check(hero._scarf.material_override.get_shader_parameter("wetness")==1.0,"scarf shares exposure")
	for i in 160: frame(0.0,1.0/30.0)
	check(track.prints.is_empty(),"marks fade at rest")
	splash()
	for i in 32: frame(1.32,1.0/30.0,true)
	check(track.prints.is_empty() and track.wetness==1.0,"still keeps wet finish without tracks")
	for i in 32: frame(1.32,1.0/30.0)
	check(not track.prints.is_empty(),"trail returns after reduced effects")
	s.pos+=Vector2(19,0)
	frame(0.0,0.02)
	check(track.prints.is_empty(),"teleport resets track")
	s.mode="room"
	s.place="home"
	frame(0.0,1.0)
	check(track.wetness>0.8 and track.wetness<1.0 and track.prints.is_empty(),"damp indoors")
	frame(0.0,20.0)
	check(track.wetness==0.0,"dry under cover")
	s.weather="clear"
	s.mode="field"
	for i in 60: frame(1.32,1.0/30.0)
	check(track.prints.is_empty(),"dry road")
	world.land={"ground":"water","swimmable":true,"region":0}
	frame(0.0,0.03)
	check(track.wetness==1.0 and track._mud[0]==0.0,"swim rinses boots")
	check(track.exposure(State.new())==0.0,"switch record clears moisture")
	hero.free()
	air.free()
	camera.free()
	print("Wet path ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
