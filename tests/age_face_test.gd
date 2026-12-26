extends SceneTree
## Actual head geometry and moment timing. All save paths are disposable.
const Game=preload("res://main.gd")
const Family=preload("res://community/household.gd")
const Body=preload("res://pilgrimage3d/hero.gd")
const State=preload("res://core/state.gd")
var checks:=0
var failures:=0

func _initialize() -> void:
	run.call_deferred()

func expect(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL expression ",why)

func age_and_poses(actor:Body)->void:
	for detail: bool in [false,true]:
		for index in 4:
			var look:=Body.Appearance.preset(index)
			var before:=look.duplicate()
			actor.set_years(23)
			actor.configure(look,detail)
			var head:=actor._head as MeshInstance3D
			var mesh:=head.mesh
			var colors:PackedColorArray=mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
			var coat:Mesh=actor._body.get_node("Tunic").mesh
			actor.set_years(56)
			var middle:=head.mesh
			actor.set_years(82)
			var old:=head.mesh
			var aged:PackedColorArray=old.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
			expect(mesh!=middle and middle!=old and colors!=aged,"birthday changes face shading")
			expect(look==before and actor._appearance==before,"saved color unchanged")
			expect(coat==actor._body.get_node("Tunic").mesh,"body retained")
			expect(head.get_blend_shape_count()==6,"blink, smile, gaze axes, jaw and brow on same head")
			actor.set_years(95)
			expect(head.mesh==old,"bounded age mesh")
			actor.pose(3.64,0,"idle",0)
			expect(head.get_blend_shape_value(0)>0.95 and head.get_blend_shape_value(1)==0.0,"blink")
			actor.pose(4.0,0,"idle",0)
			expect(head.get_blend_shape_value(0)==0 and head.mesh==old,"blink ends without rebuilding")
			actor.set_years(23)
			expect(head.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]==colors,"fresh record restores chosen colors")

func expression(actor:Body,s:State,reduced:=false)->void:
	var before:=var_to_bytes(s.flags)
	actor.expression.observe(s,reduced)
	actor.set_exertion(100,100,false,0.016,reduced,s.get_instance_id())
	actor.pose(s.elapsed,0,"idle",0)
	expect(var_to_bytes(s.flags)==before,"pose never mutates a save")

func moments(actor:Body)->void:
	var s:=State.new()
	var head:=actor._head as MeshInstance3D
	s.mode="room"
	s.place="home"
	s.day=4
	expression(actor,s)
	s.flags.household_v1={"joined":4}
	expression(actor,s)
	s.elapsed=0.64
	expression(actor,s)
	expect(head.get_blend_shape_value(0)>0.99,"eyes closed before tear")
	s.elapsed=1.72
	expression(actor,s)
	var tear:=actor.expression._tear
	expect(head.get_blend_shape_value(1)>0.90 and tear.visible,"real smile and droplet")
	var at:=tear.transform
	expression(actor,s)
	expect(tear.transform==at,"paused time freezes")
	s.elapsed=2.32
	expression(actor,s)
	expect(tear.position.y<at.origin.y,"tear travels down cheek")
	s.elapsed=4.0
	expression(actor,s)
	expect(not tear.visible and head.get_blend_shape_value(1)==0,"reaction ends")
	var restored:=State.new()
	restored.flags=s.flags.duplicate(true)
	restored.mode="room"
	restored.place="home"
	restored.day=4
	expression(actor,restored)
	restored.elapsed=1.48
	expression(actor,restored)
	expect(not tear.visible,"no replay on load")
	s.place="world_tree"
	s.flags.covenant={"branch":"bound"}
	expression(actor,s)
	s.flags.covenant.branch="freed"
	expression(actor,s)
	s.elapsed+=1.53
	expression(actor,s)
	expect(tear.visible and is_equal_approx(head.get_blend_shape_value(1),0.55),"release has a different reaction")
	expression(actor,s,true)
	expect(not tear.visible and head.get_blend_shape_value(0)==0 and head.get_blend_shape_value(1)==0,"reduced motion")
	expression(actor,s)
	expect(not tear.visible,"no replay after quiet")

func run()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	var hero:=Body.new()
	root.add_child(hero)
	age_and_poses(hero)
	moments(hero)
	hero.free()
	var game:=Game.new()
	game.testing=true
	root.add_child(game)
	await process_frame
	game.field.use_3d=true
	game.session.begin(1,1927,1)
	game._activate()
	game.s.day=1+Family.YEAR*40
	var original:=Body.Appearance.from_state(game.s)
	game._render(0.016)
	await process_frame
	expect(game.field._scene._cast.hero._years==63,"age in field")
	game._open("root:pause")
	game._select("page:settings")
	game._settings_tab("Play")
	game._select("tailor")
	await process_frame
	expect(game.creator.stage._model._years==63,"wardrobe shows age")
	game._resume()
	game.session.fight("marcus",true)
	game._render(0.016)
	await process_frame
	expect(game.session.arena._volume.hero._years==63,"duel shows age")
	expect(Body.Appearance.from_state(game.s)==original,"field, creator and duel leave appearance intact")
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	print("Age and expression ",checks," checks, ",failures," failures")
	quit(1 if failures else 0)
