extends SceneTree
## Exercise the stable, actual water menu and new weapon mode together.
const Game=preload("res://main.gd")
const Stable=preload("res://community/stable.gd")
const Water=preload("res://journey/waterworks.gd")
const Bail=preload("res://pilgrimage3d/waterworks.gd")
const DT:=1./30.
var g:=Game.new()
var checks:=0
var failures:=0

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	create_timer(20.).timeout.connect(func():quit(1))
	run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if ok:return
	if failures<8:printerr("FAIL pail mount ",label)
	failures+=1

func choose(verb:String)->void:
	var care:=g.session.stable
	for row:Dictionary in care.panel(g.s,"yard").rows:
		if row.id.ends_with(":"+verb):
			care.act(g.s,row.id)
			return
	check(false,"missing yard action "+verb)

func run()->void:
	root.size=Vector2i(1280,720)
	g.testing=true
	g.touch_platform=true
	g.field.use_3d=true
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	await process_frame
	if not g.archive._directory.begins_with("user://test_"):quit(2);return
	g.session.begin(1,1927,0)
	g._activate()
	g.controls.touch=true
	g.controls.gamepad=false
	var s:=g.s
	var cast:=g.field._scene._cast
	var stable:Node3D=cast._stable
	var hero:Node3D=cast.hero
	var art:=g.field._scene._waterworks
	s.pos=Vector2(0,4)
	for verb:String in ["adopt","feed","groom","ride"]:choose(verb)
	s.elapsed+=2.
	s.pos=Vector2(3,2)
	g._render(DT)
	check(stable._mounted and Stable.pace(s)>1.,"arrive mounted")
	g._dispatch(g.session.interact(g.session.world.lookup("well")))
	for i in 96:
		g._render(DT)
		check(art.at_well and not stable._mounted,"step down before hauling")
		check(not stable._reins[0].visible and not stable._reins[1].visible,"no reins at rope")
		check(not hero._weapon.visible,"weapon stowed at well")
	g._select("go:water:well")
	g._render(DT)
	g._select("pail:draw:0")
	for i in 65:
		g._render(DT)
		check(art.at_well and not stable._mounted,"draw from ground")
	check(Water.amount(s)==8,"one full pail")
	g._select("close")
	for i in 15:
		s.elapsed+=DT
		g._render(DT)
		var hart:Node3D=stable._herd[0]
		check(stable._mounted and hart._saddle.visible,"back on mount")
		check(art._stowed and art._cover.visible and not art._carry and not hero._weapon.visible,"sealed pail at saddle")
		check(hart.global_position.distance_to(hero.global_position)<.001,"no rider pulled to rope")
		check(absf(hero._root.position.y-hart.seat.y-.088)<.001,"seated")
		for j in 2:
			var palm:Vector3=hero._hands[j].global_transform*Bail.HANDLE
			check(stable._reins[j].visible and palm.distance_to(stable._reins[j].global_position)<.001,"both hands keep reins")
	s.pos=Vector2(0,4)
	choose("walk")
	check(Stable.pace(s)==1.,"dismount")
	for reduced in [false,true]:
		g.controls.reduced=reduced
		for draw in [false,true,false]:
			g.touch.set_combat(draw)
			for i in 12:
				s.elapsed+=DT
				g._render(DT)
				check(hero._weapon.visible==draw,"respect draw and sheathe")
				check(art._stowed==draw and art._carry!=draw,"one visible pail")
				check(Water.amount(s)==8,"no water side effects")
			if draw:
				check(hero._weapon.global_position.distance_to(hero._hands[0].global_position)<.001,"weapon in right hand")
				check(art._cover.visible and art._strap==1.,"pail on belt")
			else:
				var palm:Vector3=hero._hands[1].global_transform*Bail.HANDLE
				check(palm.distance_to(art._bucket.global_transform*(Vector3.UP*.357))<.001,"bail back in hand")
	await g.music.shutdown()
	g.queue_free()
	await process_frame
	print("Saddle and sword ",checks," checks, ",failures," failures")
	quit(int(failures>0))
