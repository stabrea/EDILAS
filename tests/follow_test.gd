extends SceneTree
const Game=preload("res://main.gd")
var game:=Game.new()
var checks:=0
var failed:=0
func expect(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failed+=1
		if failed<8:printerr("FAIL follow ",what)
func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	run.call_deferred()
func run()->void:
	root.size=Vector2i(1280,720)
	game.testing=true
	game.touch_platform=true
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.field.use_3d=true
	await process_frame
	game.session.begin(1,1927,1,null,false) # Rehearse the original 1.2.2 preview street.
	game._activate()
	var s:=game.s
	var scene:=game.field._scene
	var lens:=scene.camera
	var orbit:=game.field.orbit
	var f:=game.field
	s.pos=Vector2(-5,2)
	s.facing=Vector2.UP
	orbit.reset_view(true)
	game._render(.016)
	expect(lens.projection==Camera3D.PROJECTION_PERSPECTIVE and scene.following,"perspective default")
	expect(absf(scene._down.dot(s.facing)+1)<.001,"behind the pilgrim")
	for i in 24:
		s.elapsed+=.02
		game._render(.02)
	expect(scene._objects.home.node.get_node("Farmhouse").visible,"room visible from outside")
	var prior:=s.pos
	var spirit := game.couch
	var radar := preload("res://multiplayer/link_radar.gd")
	var stick := Vector2(.32,-.7).normalized()
	for i in 24:
		orbit.drag(Vector2(1280./24.,0),Vector2(1280,720))
		orbit.advance(.02,true)
		s.elapsed+=.02
		game._render(.02)
		expect(s.pos==prior and scene.chase.arm>=.91,"no actor displacement")
		var p:=s.pos-scene._down*1.25
		expect(f.unproject(f.project(p)).distance_to(p)<.003,"floor ray")
		expect(lens.unproject_position(Vector3(p.x,.95,p.y)).distance_to(scene.project(p,.95))<.2,"same projection")
		expect(f.direction(Vector2.UP).dot(-scene._down)>.999,"forward heading")
		var target := p + scene._right * .83
		var click := lens.unproject_position(Vector3(target.x,0,target.y))
		expect(f.aim_at(prior,click).dot(prior.direction_to(target))>.9999,"diagonal cursor aim")
		expect(f.aim_at(prior,f.project(prior))==Vector2.ZERO,"no aim at feet")
		expect(f.aim_at(prior,Vector2(1000,-9000)).dot(scene._right)>0,"sky keeps bearing")
		spirit.remote_control=true
		var shown := radar._point(spirit.steer_direction(stick,f),Vector2.ZERO,1.0)
		expect(shown.normalized().dot(stick)>.9999,"guest stays aligned with survey")
		spirit.remote_control=false
		expect(spirit.steer_direction(stick,f).dot(f.direction(stick))>.9999,"local partner follows view")
	s.pos=Vector2(-4.13,1.86)
	for i in 21:game._threshold(.02,Vector2.UP)
	expect(s.place=="" and s.mode=="field","wall stays solid")
	s.pos=Vector2(-5,1.86)
	for i in 6:game._threshold(.02,Vector2.UP)
	game._threshold(.02,Vector2.ZERO)
	expect(s.mode=="field","short push cancels")
	for i in 15:game._threshold(.02,Vector2.UP)
	expect(s.place=="home" and s.mode=="room","entry")
	game._render(.02)
	expect(scene.following and lens.projection==Camera3D.PROJECTION_PERSPECTIVE,"indoor perspective")
	s.pos=Vector2(0,3.16)
	for i in 15:game._threshold(.02,Vector2.DOWN)
	expect(s.place=="" and s.mode=="field" and s.pos.distance_to(Vector2(-5,1.86))<.01,"return to same porch")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Follow ",checks," checks, ",failed," failures")
	quit(int(failed>0))
