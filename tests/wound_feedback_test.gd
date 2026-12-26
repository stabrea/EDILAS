extends SceneTree
## Clinic effects are read-only visuals on the field pilgrim.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const State = preload("res://core/state.gd")
const Clinic = preload("res://community/clinic.gd")
const Water = preload("res://journey/waterworks.gd")
const Frontier = preload("res://world/frontier.gd")
const Ensemble = preload("res://pilgrimage3d/ensemble.gd")
const Wounds = preload("res://pilgrimage3d/wound_feedback.gd")
var game:=Session.new()
var cast:=Ensemble.new()
var rod:=preload("res://view/angling.gd").new()
var s:State
var failed:=0
var checks:=0

func _initialize()->void:
	# A failed assertion inside the deferred pose pass must not strand QA.
	create_timer(6.).timeout.connect(func(): quit(1))
	run.call_deferred()

func expect(ok:bool,msg:String)->void:
	checks+=1
	if not ok:
		failed+=1
		if failed<=10:printerr("FAIL wound feedback ",msg)

func draw(quiet:=false,close:=false)->void:
	cast._dt=1./30.
	cast._pilgrim(s,{},quiet,rod,close)

func reload_record()->void:
	var db:=Archive.new("test_wrap",true)
	var fields:={}
	for k:String in db._types:fields[k]=s.get(k)
	var reopened:=db._hydrate(db._encode(s.slot,1,var_to_bytes(fields)),s.slot)
	expect(reopened!=null,"clinic record restored")
	if reopened:
		game.restore(reopened)
		s=game.s

func run()->void:
	root.add_child(cast)
	game.begin(1,1927,1)
	s=game.s
	var cue:=cast._wounds
	var hero:=cast.hero
	draw()
	expect(not is_instance_valid(cue._wrap) and not is_instance_valid(cue._star),"no extra meshes while healthy")
	s.unlocked=1
	s.region=1
	s.pos=Vector2(Frontier.reef(s.seed_value))
	for tick in 85:Clinic.tick(s,.1)
	expect(Clinic.status(s).contains("Reedlight"),"actual contact in deep channel")
	game.fall()
	expect(Clinic.status(s).contains("sprain"),"actual injury")
	var flags:=var_to_bytes(s.flags)
	var before:=var_to_bytes(s.battle)
	for i in 18:draw()
	expect(cue._support==1.0,"injured arm eased in")
	var wrist:Vector3=hero._body.global_transform.affine_inverse()*hero._hands[1].global_position
	print("Resting wrist ",wrist)
	expect(wrist.z>.16 and wrist.y>.065 and absf(wrist.x)<.22,"held clear of tunic")
	expect(cue._star.is_visible_in_tree() and cue._star.get_parent()==hero._elbows[1],"reed under sleeve")
	expect(var_to_bytes(s.flags)==flags and var_to_bytes(s.battle)==before,"render changes no mechanics")
	draw(true)
	expect(cue._star.scale==Vector3.ONE,"no parasite motion in reduced mode")
	reload_record()
	draw(true)
	expect(cue._star.visible and cue._support==1.0,"both conditions retained on load")
	for action in ["attack","hit","eat","guard","dodge","chop","fish","swim","jump"]:
		hero.pose(.2,.55,action,.42)
		var grip:=hero._hands[1].global_transform
		cue.sync(hero,s,.12,false,true)
		expect(grip.is_equal_approx(hero._hands[1].global_transform),"two hands free for "+action)
	s.flags[Water.LEDGER]={"day":s.day,"rev":1,"step":Water.CARRY}
	draw(true)
	expect(cue._support==0.,"hands released for pail")
	s.flags.erase(Water.LEDGER)
	s.battle.aggro=true
	draw(true)
	expect(cue._support==0.,"free hands for fight")
	s.battle.aggro=false
	var clinic:=Clinic.new()
	var action:String=clinic.panel(s,"field").rows[0].id
	var herbs:=s.count("herb")
	clinic.act(s,action)
	clinic.act(s,action)
	expect(s.count("herb")==herbs-1 and Clinic.status(s)=="","one successful field dressing")
	draw(true)
	expect(not cue._star.visible and cue._support==0. and cue._wrap.visible,"treatment releases arm and binds wrist")
	reload_record()
	for detail:bool in [true,false]:
		draw(false,detail)
		var wrap:=cue._wrap
		expect(wrap.visible and wrap.get_parent()==hero._elbows[1],"dressing survives load and detail changes")
		var mesh:=wrap.mesh
		for i in 10:
			draw(false,detail)
			expect(cue._wrap==wrap and cue._wrap.mesh==mesh,"no per-frame allocation")
		for bare:bool in [true,false]:
			var total:=0
			for art:ArrayMesh in [Wounds._dressing(bare,detail),Wounds._reedlight(detail)]:
				var arrays:=art.surface_get_arrays(0)
				total+=arrays[Mesh.ARRAY_INDEX].size()/3
				for v:Vector3 in arrays[Mesh.ARRAY_VERTEX]:expect(v.is_finite(),"finite wrist geometry")
			expect(total<=(1033 if detail else 178),"combined dressing and star within remaining budget")
			print("Additional triangles ",total," close=",detail," linen=",bare)
	game.rest()
	draw(true)
	expect(not cue._wrap.visible and cue._support==0.,"overnight recovery clears the cloth")
	Clinic.fallen(s)
	draw(true)
	expect(cue._support==1. and not cue._wrap.visible,"new sprain")
	game.begin(2,1927,0)
	s=game.s
	Clinic.fallen(s)
	draw()
	expect(cue._support==0. and (not is_instance_valid(cue._wrap) or not cue._wrap.visible) and (not is_instance_valid(cue._star) or not cue._star.visible),"fresh Story slot unaffected")
	s.difficulty=1
	for bad:Variant in [1,null,{"rev":false},{}]:
		s.flags[Clinic.KEY]=bad
		draw()
		expect(cue._support==0. and (not is_instance_valid(cue._wrap) or not cue._wrap.visible) and (not is_instance_valid(cue._star) or not cue._star.visible),"defensive optional data")
	cast.free()
	print("Wound feedback ",checks," checks, ",failed," failures")
	quit(1 if failed else 0)
