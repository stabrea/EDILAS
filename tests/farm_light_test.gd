extends SceneTree
## Compare the same sky at the front step and one frame past it.
## Values describe light inputs on the live 3D scene, not screen pixels.
const Game := preload("res://main.gd")
const Road := preload("res://world/southbank.gd")
const EPS := .02
var game := Game.new()
var checks := 0
var failures := 0
var peak := Vector4.ZERO
var peak_offset := 0.

func expect(ok:bool, label:String)->void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 12:printerr("FAIL farmhouse light ",label)

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func tick()->void:
	game.s.elapsed += 1./60.
	game._render(1./60.)

func exposure()->Vector3:
	var view := game.field._scene
	return Vector3(view._sun.light_energy,view._guide.light_energy,view._env.ambient_light_energy)

func cross(entering:bool, cue:String)->void:
	var view := game.field._scene
	var sun := view._sun
	var guide := view._guide
	var bearing := sun.global_basis.z
	var start := exposure()
	var relative: Vector3 = guide.global_position-view._cast.hero.global_position
	var lamps := view._lanterns.duplicate()
	var fixtures:={}
	var home_at:=Vector2(Road.PLOTS.home-Road.OFFSET)
	var origin:=Vector3(home_at.x,0,home_at.y)
	for l:OmniLight3D in lamps:
		if l.visible:fixtures[l.position-(origin if entering else Vector3.ZERO)]=l.light_energy
	for i in 13:game._threshold(.02, Vector2.UP if entering else Vector2.DOWN)
	tick()
	expect(game.s.mode==("room" if entering else "field"),cue+" actual door transition")
	expect(view._sun==sun and view._guide==guide and lamps==view._lanterns,cue+" light nodes retained")
	for l:OmniLight3D in lamps:
		if not l.visible:continue
		var local:=l.position-(Vector3.ZERO if entering else origin)
		expect(fixtures.has(local) and absf(l.light_energy-fixtures[local])<=EPS,cue+" steady doorstep lamp")
		fixtures.erase(local)
	expect(fixtures.is_empty(),cue+" no lost lights")
	var diff := (exposure()-start).abs()
	var rotation := bearing.angle_to(view._sun.global_basis.z)
	peak=peak.max(Vector4(diff.x,diff.y,diff.z,rotation))
	expect(diff.x<=EPS,cue+" sun jumps by "+str(diff.x))
	expect(diff.y<=EPS,cue+" guide jumps by "+str(diff.y))
	expect(diff.z<=EPS,cue+" ambient jumps by "+str(diff.z))
	expect(rotation<=EPS,cue+" sun turns by "+str(rad_to_deg(rotation))+" degrees")
	# Camera and character finish the visible step over several frames.
	# A light attached to the logical tile instead jumps ahead of the hand.
	var worst:=0.
	for i in 15:
		if i>0:tick()
		var offset:Vector3=guide.global_position-view._cast.hero.global_position
		worst=maxf(worst,offset.distance_to(relative))
	peak_offset=maxf(peak_offset,worst)
	expect(worst<.10,cue+" guide offset changed by "+str(worst)+" m")

func run()->void:
	root.size=Vector2i(1280,720)
	game.testing=true
	game.touch_platform=true
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.field.use_3d=true
	await process_frame
	game.session.begin(1,1927,1)
	game._activate()
	game._resume()
	var s:=game.s
	var origin:=Vector2(Road.PLOTS.home-Road.OFFSET)
	var samples:Array[Vector3]=[]
	for scenario in [[720,"clear"],[720,"rain"],[60,"clear"],[510,"clear"]]:
		s.minute=scenario[0]
		s.weather=scenario[1]
		s.pos=origin+Vector2(0,5.79)
		s.facing=Vector2.UP
		game.field.orbit.reset_view(true)
		for i in 12:tick()
		var outside:=exposure()
		var cue:="%s %d" % [s.weather,s.minute]
		cross(true,cue+" entering")
		if s.mode!="room":break
		for step in 84:
			s.pos.y=lerpf(5.1,0.,float(step+1)/84.)
			tick()
		var inside:=exposure()
		expect(inside.distance_to(outside)>EPS,cue+" interior light responds to shelter")
		expect(inside.x>=0. and inside.y>=0. and inside.is_finite() and inside.z>0.,cue+" interior stays lit")
		samples.append(inside)
		for step in 84:
			s.pos.y=lerpf(0.,5.1,float(step+1)/84.)
			tick()
		cross(false,cue+" leaving")
	if samples.size()==4:
		expect(samples[0].x>samples[1].x,"rain cuts direct noon sunlight indoors")
		expect(samples[0].x>samples[2].x,"midnight is darker than noon indoors")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Farmhouse light ",checks," checks, ",failures," failures. Peak solar, guide, ambient, angular jumps ",peak,". Relative lamp shift ",peak_offset," m")
	quit(1 if failures else 0)
