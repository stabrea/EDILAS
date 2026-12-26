extends SceneTree
## Movement on both sides is expressed in the street's metre frame, independent
## of scene bookkeeping. QA fixtures start on the road, then use movement only.
const Game=preload("res://main.gd")
const Walk=preload("res://world/mine_walk.gd")
const Profile=preload("res://ui/controls.gd")
var g:=Game.new()
var errors:=0
var checks:=0
var max_step:=0.
var max_eye:=0.

func check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		errors+=1
		if errors<9:printerr("FAIL gallery ",why)

func _initialize()->void:
	if not OS.get_user_data_dir().get_file().begins_with("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func step(axis:Vector2)->void:
	var scene:=g.field._scene
	var before:bool=Walk.first(g.s)
	var hero:Vector3=scene._cast.hero.position
	var eye:Vector3=scene.camera.position
	var facing:Vector2=scene._down
	var result:=g.session.step(1./30.,{"move":axis})
	check(result=="","no unexpected overlay "+result)
	g._threshold(1./30.,axis)
	g._render(1./30.)
	var now:bool=Walk.first(g.s)
	var correction:=Vector3.ZERO
	if now!=before:
		correction=scene.ROAD_FRAME*(1 if now else -1)
		var d:=scene.camera.position.distance_to(eye+correction)
		max_eye=maxf(max_eye,d)
		check(d<.34,"camera jumped across the door "+str(d))
		check(facing.dot(scene._down)>.998,"camera facing")
	var stride:float=scene._cast.hero.position.distance_to(hero+correction)
	max_step=maxf(max_step,stride)
	check(stride<.27,"stride "+str(stride))
	check(absf(scene._cast.hero.position.y-Walk.height(g.s))<.22,"boot above grade")

func run()->void:
	root.size=Vector2i(1280,720)
	g.testing=true
	g.touch_platform=true
	g.field.use_3d=true
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	await process_frame
	g.session.begin(1,1927,0)
	g._activate()
	var s:=g.s
	s.pos=Walk.SURFACE+Vector2.DOWN*1.55
	s.facing=Vector2.UP
	g.field.orbit.reset_view(true)
	g._render(.05)
	var scene:=g.field._scene
	var gate:Node3D=scene._objects.dungeon0.node
	var span:=scene._slope
	for i in 25:step(Vector2.UP*.55)
	check(s.mode=="field","locked gate")
	s.story.arrivals[0]=true
	g._render(.06)
	for i in 26:
		if Walk.first(s):break
		step(Vector2.UP*.55)
	check(Walk.first(s),"walk from road into mine")
	check(scene._above_items.get("dungeon0",{}).get("node")==gate,"same mine mouth")
	check(scene._slope==span,"same physical grade")
	var saved:=false
	for i in 240:
		if s.pos.y<9.:break
		step(Vector2.UP*.55)
		if not saved and s.pos.y<17.:
			check(g.save(false),"write halfway "+g.archive.error)
			var resumed:=g.archive.read_slot(1)
			check(resumed!=null and resumed.pos==s.pos and is_equal_approx(Walk.height(resumed),Walk.height(s)),"same height after readback")
			saved=true
	check(saved and s.pos.y<9.1 and is_zero_approx(Walk.height(s)),"reached first gallery")
	for i in 250:
		if s.mode=="field":break
		step(Vector2.DOWN*.55)
	check(s.mode=="field" and s.pos.distance_to(Walk.SURFACE)<1.5,"walk back into the street")
	check(scene._objects.get("dungeon0",{}).get("node")==gate,"same entrance after returning")
	g._action("pause")
	g._select("touch_layout")
	check(g.layout_editor.visible,"layout opens")
	for key in ["left","size_more","fade_less","apply"]:g.layout_editor._keys[key].pressed.emit()
	var on_disk:=Profile.new()
	on_disk.path=g.controls.path
	on_disk.load_config(true)
	check(on_disk.action_left and on_disk.action_size==105 and on_disk.action_opacity==95,"applied profile persists")
	g._select("touch_layout")
	for key in ["reset","close"]:g.layout_editor._keys[key].pressed.emit()
	check(g.controls.action_left and g.controls.action_size==105 and g.controls.action_opacity==95,"cancel preserved settings")
	await g.music.shutdown()
	g.queue_free()
	await process_frame
	print("Gallery stride ",checks," checks ",errors," failures. Longest step ",max_step," m, longest camera seam ",max_eye," m")
	quit(1 if errors else 0)
