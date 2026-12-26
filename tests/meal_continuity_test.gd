extends SceneTree
## Real interface commands, real 3D rig, isolated records.
const Game=preload("res://main.gd")
const Hero=preload("res://pilgrimage3d/hero.gd")
const Food=preload("res://pilgrimage3d/hero_food.gd")
const Meals=preload("res://journey/nutrition.gd")
var game:=Game.new()
var checks:=0
var failed:=0

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	run.call_deferred()

func expect(valid: bool, label: String) -> void:
	checks+=1
	if not valid:
		failed+=1
		if failed<12:printerr("FAIL eating ",label)

func render(delta: float=0.0) -> void:
	game.s.elapsed+=delta
	game._render(delta)

func quick_tap() -> void:
	var spot:=game.hud._meal.get_global_rect().get_center()
	for down: bool in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.pressed=down
		event.index=0
		event.position=spot
		root.push_input(event,true)
		Input.flush_buffered_events()
		await process_frame

func run() -> void:
	root.size=Vector2i(1280,720)
	game.testing=true
	game.touch_platform=true
	root.add_child(game)
	await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.field.use_3d=true
	game.session.begin(1,1927,1)
	game._activate()
	var s:=game.s
	var hero:Hero=game.field._scene._cast.hero
	var meal:=hero._meal
	await process_frame
	await quick_tap()
	expect(s.count("berry")==3 and Meals.eat_phase(s)<0,"full player keeps every berry")
	s.hp=51
	s.flags.fullness_v1=43.0
	render()
	await quick_tap()
	render()
	expect(s.count("berry")==2 and s.hp==55 and Meals.level(s)==53,"one berry debited")
	expect(meal.visible and meal.item=="berry" and meal._ripe.visible,"bunch and morsel")
	if not meal.visible or not meal._ripe:
		game.queue_free()
		await process_frame
		quit(1)
		return
	var cluster:=meal.dish.mesh
	expect(cluster.get_aabb().size.x>.135 and cluster.get_aabb().size.x<.21,"palm-sized fruit")
	expect(meal.dish.mesh.get_surface_count()==1 and meal._ripe.mesh.get_surface_count()==1,"two food surfaces")
	expect(hero._carried.visible and hero._carried.mesh==hero._weapon.mesh and not hero._weapon.visible,"weapon stowed")
	var snap:=game.archive.read_slot(1)
	expect(snap and snap.count("berry")==2 and not snap.has_meta(&"serving_id"),"no bite replay after load")
	await quick_tap()
	expect(s.count("berry")==2,"double tap safe")
	var max_gap:=0.0
	for frame in 37:
		render(1./30.)
		if frame<35:
			expect(meal.visible and meal.dish.visible and meal.dish.mesh==cluster and meal.dish.scale.is_equal_approx(Vector3.ONE),"bunch remains at full size")
			var grip:=hero._hands[1].global_transform*Food.GRIP
			var held:=meal.dish.global_position-hero._body.global_basis*Vector3(.006,.062,.009)
			max_gap=maxf(max_gap,held.distance_to(grip))
		if frame==16:
			var mouth:=hero._head.global_transform*Vector3(0,-.094,.124)
			var gap:=meal._ripe.global_position.distance_to(mouth)
			print("Berry center to lips ",gap)
			expect(gap<.034 and meal._ripe.visible,"single berry reaches mouth")
		if frame==24:expect(not meal._ripe.visible,"ripe berry leaves stem")
	expect(max_gap<.002,"hand stays under fruit")
	expect(not meal.visible and not hero._carried.visible and hero._weapon.visible,"weapon returns after bite")
	game._open("craft:bag")
	game._select("page:uses:berry")
	game._select("eat:berry")
	render()
	expect(not game.paused() and s.count("berry")==1 and meal.item=="berry" and meal._ripe.visible,"pack returns to gameplay")
	expect(meal.dish.mesh==cluster and game.archive.read_slot(1).count("berry")==1,"cached and checkpointed once")
	s.battle.hurt=.10
	render(.08)
	expect(not meal.visible and hero._weapon.visible,"reaction takes priority")
	s.battle.hurt=0.
	render(.2)
	expect(meal.visible and meal._ripe.visible,"resume unfinished bite")
	render(.79)
	s.battle.guard=true
	render(.01)
	s.battle.guard=false
	render(.02)
	expect(not meal.visible and hero._weapon.visible,"interrupted swallow never repeats")
	render(2.)
	game.controls.reduced=true
	game._action("eat_quick")
	render()
	var pose:=meal.dish.transform
	render(.62)
	expect(meal.visible and meal._ripe.visible and pose==meal.dish.transform,"reduced pose stays readable")
	render(.74)
	expect(not meal.visible and hero._weapon.visible,"reduced ends")
	game._open("craft:bag")
	game._select("page:uses:berry")
	game._select("eat:berry")
	expect(game.paused() and not meal.visible,"empty bag keeps menu")
	game._resume()
	game.controls.reduced=false
	for id:String in Meals.FILL:
		s.flags.fullness_v1=35.
		s.hp=40.
		expect(s.trade({},{id:1}),"supply "+id)
		game._open("craft:bag")
		game._select(("page:uses:" if id in ["apple","berry"] else "page:eat:")+id)
		game._select("eat:"+id)
		render()
		expect(not game.paused() and meal.visible and meal.item==id and not hero._weapon.visible,"pack animates "+id)
		render(.61)
		expect(meal.dish.is_visible_in_tree() and meal.dish.transform.is_finite(),"food at lips "+id)
		render(.72)
		expect(not meal.visible and hero._weapon.visible,"resume "+id)
	print("Eating ",checks," checks, ",failed," failures. Maximum palm displacement ",max_gap)
	await game.music.shutdown()
	game.queue_free()
	await process_frame
	quit(int(failed>0))
