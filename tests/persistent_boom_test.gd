extends SceneTree
## Real threshold dispatch and field camera, with a disposable journey.
const Game=preload("res://main.gd")
const Road=preload("res://world/southbank.gd")
const Space=preload("res://combat/space.gd")
var g:=Game.new()
var failures:=0
var checks:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<12:printerr("FAIL persistent boom ",label)

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func tick()->void:
	g.s.elapsed+=1./60.
	g._render(1./60.)

func run()->void:
	root.size=Vector2i(1280,720)
	g.testing=true
	g.touch_platform=true
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	g.field.use_3d=true
	await process_frame
	g.session.begin(1,1927,1)
	g._activate()
	g._resume()
	g.controls.reduced=false
	var s:=g.s
	var orbit:=g.field.orbit
	var scene:=g.field._scene
	var boom:=scene.chase
	for id:String in Road.PLOTS:
		var origin:=Vector2(Road.PLOTS[id]-Road.OFFSET)
		var outside:=origin+Vector2(0,5.79)
		s.pos=outside
		s.facing=Vector2.UP
		orbit.reset_view(true)
		tick()
		orbit.drag(Vector2(41,35),Vector2(1280,720))
		orbit.magnify(1.26)
		orbit.advance(.02,true)
		for i in 12:tick()
		var revision:=orbit.center_revision
		for entering:bool in [true,false]:
			if not entering:
				orbit.drag(Vector2(640,0),Vector2(1280,720))
				orbit.advance(.02,true)
				for i in 15:tick()
				var street:=scene._dressing.get_node("StreetView")
				check(street.frame.visible and street.hinge.visible,"visible door from inside "+id)
			var eye:=scene.camera.position
			var heading:Vector2=scene._down
			var distance:=boom.arm
			var tilt:=boom.pitch
			var fov:=scene.camera.fov
			var zoom:=orbit.zoom
			var axis:=Vector2.UP if entering else Vector2.DOWN
			for i in 13:g._threshold(.02,axis)
			check(s.mode==("room" if entering else "field"),"crossing "+id)
			check(Space.fits(s,s.pos),"legal player position")
			check(s.pos.distance_to(Vector2(0,5.1) if entering else outside)<.01,"exact landing")
			var landed:=s.pos
			tick()
			var landscape_origin:=origin if entering else Vector2.ZERO
			check(boom._vista.visible and boom._vista.position==Vector3(-landscape_origin.x,0,-landscape_origin.y),"sky and terrain share parcel origin")
			var shift:=Vector3(origin.x,0,origin.y)*(-1 if entering else 1)
			check(scene.camera.position.distance_to(eye+shift)<.10,"lens takes a single step "+id)
			check(scene._down.distance_to(heading)<.0001,"heading preserved")
			check(is_equal_approx(boom.pitch,tilt) and is_equal_approx(boom.arm,distance),"constant pitch and reach")
			check(orbit.center_revision==revision and zoom==orbit.zoom and fov==scene.camera.fov,"orbit retained")
			check(scene._center.distance_to(boom.center)<.001,"projection follows lens")
			var feet:Vector3=scene._cast.hero.position
			check(Vector2(feet.x,feet.z).distance_to(boom.center)<.001,"feet follow visible step")
			if entering:
				check(not scene._dressing.get_node("StreetView").frame.visible,"lintel cut from street")
			for i in 14:tick()
			check(boom.center.is_equal_approx(landed) and s.pos==landed,"step settles without moving save position")
		var shell:Node3D=scene._objects[id].node
		check(not shell.get_node("Front").visible and not shell.get_node("Roof").visible,"clear sightline through shell")
		for i in 60:
			var old_arm:=boom.arm
			var old_pitch:=boom.pitch
			orbit.drag(Vector2(1280./120.,0),Vector2(1280,720))
			orbit.advance(.02,true)
			s.pos=Space.move_safe(s,s.pos,Vector2.DOWN*.04)
			tick()
			check(absf(boom.arm-old_arm)<.15 and absf(boom.pitch-old_pitch)<.03,"no pop when clearing door")
			check(g.field.direction(Vector2.UP).dot(-scene._down)>.9999,"controls follow turn")
		check(shell.get_node("Front").visible and shell.get_node("Roof").visible,"walls restore after turn")
		orbit.reset_view(true)
		tick()
		check(scene._down.dot(s.facing)<-.9999,"explicit reset")
	g.session.move_to("room","home",0,1,Vector2(1,1))
	orbit.target_zoom=2.3
	tick()
	check(orbit.zoom==1.0 and orbit.target_zoom==1.0,"unrelated arrival resets view")
	await g.music.shutdown()
	g.queue_free()
	await process_frame
	print("Persistent boom ",checks," checks ",failures," failures")
	quit(int(failures>0))
