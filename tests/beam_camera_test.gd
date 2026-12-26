extends SceneTree
## Trace the lens against the actual batched decoration. No physics bodies
## or collision shapes are added to the playable mine.
const Game = preload("res://main.gd")
var game := Game.new()
var rays := 0
var failures := 0

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func run() -> void:
	root.size=Vector2i(1280,720)
	game.testing=true
	game.touch_platform=true
	game.field.use_3d=true
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	await process_frame
	game.session.begin(1,1927,0)
	game._activate()
	var s:=game.s
	var orbit:=game.field.orbit
	var scene:=game.field._scene
	var camera:=scene.camera
	for floor_no in range(1,6):
		game.session.move_to("dungeon","dungeon0",0,floor_no)
		game._render(.033)
		var start:=s.pos
		var facing:=s.facing
		var mesh:=TriangleMesh.new()
		var faces:=PackedVector3Array()
		for part:MeshInstance3D in scene._dressing.get_children():
			faces.append_array(part.mesh.get_faces())
		if not mesh.create_from_faces(faces):
			failures+=1
			continue
		for tilt:float in [-.30,-.10,0.0]:
			for n in 72:
				orbit.target_yaw=n*TAU/72.
				orbit.target_tilt=tilt
				orbit.advance(.033,true)
				s.elapsed+=.033
				game._render(.033)
				if s.pos!=start or s.facing!=facing or absf(orbit.tilt-tilt)>.001:
					failures+=1
				var target:=Vector3(start.x,0.,start.y)
				for h:float in [.64,1.07,1.58]:
					rays+=1
					var hit:=mesh.intersect_segment(camera.position,target+Vector3.UP*h)
					if not hit.is_empty():
						if failures<6:printerr("FAIL floor ",floor_no," angle ",n*5," input ",tilt," height ",h," eye ",camera.position," hit ",hit)
						failures+=1
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Mine camera ",rays," sightlines, ",failures," failures")
	quit(int(failures>0))
