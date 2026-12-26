extends SceneTree
## Verify the rig and the live inventory -> field -> portrait path independently.
const Game=preload("res://main.gd")
const Stage=preload("res://pilgrimage3d/arena_view.gd")
const Hero=preload("res://pilgrimage3d/hero.gd")
const Look=preload("res://actors/appearance.gd")
const Gear=preload("res://craft/gear.gd")
const Day=preload("res://journey/haven_day.gd")
var checks:=0
var failures:=0
var g:=Game.new()

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func expect(ok:bool,why:String)->void:
	checks+=1
	if ok:return
	failures+=1
	if failures<=8:printerr("FAIL armor ",why)

func parts(actor:Hero)->Array[MeshInstance3D]:
	return [actor._body.get_node("Tunic"),actor._shoulders[0],actor._shoulders[1]]

func shape(actor:Hero)->Array[int]:
	var result:Array[int]=[]
	for part in parts(actor):
		var mesh:=part.mesh
		result.append(hash(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]) if part.layers else 0)
	var cape:=actor._cape as MeshInstance3D
	result.append(hash(cape.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]))
	return result

func exercise(actor:Hero,look:Dictionary,detail:bool)->void:
	actor.configure(look,detail)
	var bare:=shape(actor)
	var seen:=[bare]
	actor.equip("hammer")
	for kind:String in Gear.ARMOR:
		var tag:="%s %d/%d %s"%[kind,look.body,look.outfit,detail]
		actor.set_armor(kind+"@7")
		expect(actor._armor==kind and actor._appearance==look,tag+" preserves cosmetics")
		var fitted:=shape(actor)
		for previous:Array in seen:
			for i in 3:
				expect(fitted[i]!=previous[i],tag+" unique geometry on part "+str(i))
			expect(fitted[3]!=previous[3],tag+" distinct mantle")
		seen.append(fitted)
		var gear:=parts(actor)
		var torso:=gear[0]
		var skinned:=torso.mesh.surface_get_arrays(0)
		expect(skinned[Mesh.ARRAY_BONES]!=null and skinned[Mesh.ARRAY_WEIGHTS]!=null and torso.transform==Transform3D.IDENTITY,tag+" preserved binding")
		var mesh:=torso.mesh
		expect(torso.skin!=null and torso.get_node(torso.skeleton) is Skeleton3D,tag+" skinned torso")
		for part in gear:
			var box:=part.mesh.get_aabb()
			expect(box.is_finite() and box.has_volume() and part.layers!=0,tag+" visible finite mesh")
		actor.set_armor(kind)
		expect(parts(actor)==gear and torso.mesh==mesh,tag+" same gear preserves sockets and mesh")
		for action:String in ["idle","walk","attack","guard","eat","swim"]:
			actor.pose(.3,.65 if action=="walk" else 0.,action,.51)
			if action=="walk":actor.trail_pose(.3,.65,0.,0.,-1.,false)
			for part in gear:
				expect(part.global_transform.is_finite() and part.is_visible_in_tree(),tag+" "+action)
			expect(actor._weapon_name=="hammer" and actor._weapon.visible!=(action in ["eat","swim"]),tag+" independent weapon")
		expect(parts(actor)==gear and shape(actor)==fitted,tag+" stable across poses")
	actor.set_armor("hammer")
	expect(actor._armor=="" and shape(actor)==bare,"invalid armor restores outfit")

func rig()->void:
	var actor:=Hero.new()
	root.add_child(actor)
	for outfit in Look.OPTIONS.outfit.size():
		for body in Look.OPTIONS.body.size():
			var look:=Look.preset(outfit)
			look.body=body
			for detail in [false,true]:
				exercise(actor,look,detail)
	var alternate:=Look.preset(1)
	actor.set_armor("chain_mail")
	actor.configure(alternate,false)
	var clothed:=shape(actor)
	actor.set_armor("")
	actor.set_armor("chain_mail")
	expect(shape(actor)==clothed,"equipping in place matches rebuilding a dressed rig")
	expect(actor._armor=="chain_mail" and actor._appearance==alternate,"changed outfit and detail")
	actor.configure(alternate,false,true)
	var linen:=shape(actor)
	actor.configure(alternate,false)
	expect(shape(actor)==clothed and clothed!=linen,"dress restores armor")
	actor.set_armor("")
	expect(shape(actor)!=clothed,"preserved armor was visible")
	actor.configure(alternate,false,true)
	expect(shape(actor)==linen,"no armor on sleepwear")
	actor.free()

func check_views(kind:String)->Array:
	var hearth:=g.hud.hearth
	hearth._portrait.render_target_update_mode=SubViewport.UPDATE_DISABLED
	g._render(.02)
	var hero:Hero=g.field._scene._cast.hero
	var icon:Hero=hearth._model
	expect(hero._armor==kind and icon._armor==kind,"field and portrait agree on "+kind)
	expect(hearth._portrait.render_target_update_mode==SubViewport.UPDATE_ONCE,"refresh cached portrait "+kind)
	hearth._portrait.render_target_update_mode=SubViewport.UPDATE_DISABLED
	g._render(.02)
	expect(hearth._portrait.render_target_update_mode==SubViewport.UPDATE_DISABLED,"no redundant redraw "+kind)
	return [shape(hero),shape(icon)]

func pack_action(command:String)->void:
	for row:Dictionary in g.session.craft.panel(g.s,"bag").rows:
		if row.id==command:
			expect(row.category=="Gear" and row.equipped==command.begins_with("gear-unequip:"),"pack selection "+command)
			g.session.craft.act(g.s,row.id)
			return
	expect(false,"missing pack action "+command)

func inventory()->void:
	var s:=g.s
	var bare:=[shape(g.field._scene._cast.hero),shape(g.hud.hearth._model)]
	var previous:=bare
	var supply:={}
	for kind:String in Gear.ARMOR:supply[kind]=1
	expect(s.trade({},supply),"receive equipment")
	g._render(.02)
	expect(Hero.armor_for(s)=="" and shape(g.field._scene._cast.hero)==bare[0],"pack spares change nothing")
	var stock:Dictionary=s.craft.gear.instances.duplicate(true)
	var id:=""
	for kind:String in Gear.ARMOR:
		var copies:=Gear.items(s,"bag",kind)
		expect(not copies.is_empty(),"own "+kind)
		if copies.is_empty():return
		id=copies[0].id
		pack_action("gear-equip:"+id)
		expect(s.craft.gear.equipped_armor==id and s.craft.armor==kind,"equip "+kind)
		var fitted:=check_views(kind)
		expect(fitted[0]!=previous[0] and fitted[1]!=previous[1],"both meshes changed "+kind)
		previous=fitted
	expect(stock==s.craft.gear.instances,"rendering preserves copies and wear")
	expect(g.save(false),"save equipped")
	var restored:=g.archive.read_slot(1)
	expect(restored!=null,"read equipped")
	pack_action("gear-unequip:"+id)
	expect(check_views("")==bare and s.craft.gear.equipped_armor=="","remove restores exact outfit")
	if restored==null:return
	g.session.restore(restored)
	g._activate()
	s=g.s
	expect(s.craft.gear.equipped_armor==id and stock==s.craft.gear.instances,"preserve exact instance")
	expect([shape(g.field._scene._cast.hero),shape(g.hud.hearth._model)]==previous,"saved gear visible after load")
	Look.apply(s,Look.preset(2))
	g.session.move_to("room","home",0,1,Day.BED)
	Day.wake(s)
	g._render(.02)
	var linen:=[shape(g.field._scene._cast.hero),shape(g.hud.hearth._model)]
	expect(Day.linen(s) and g.hud.hearth._model._geo.sleepwear and g.field._scene._cast.hero._geo.sleepwear,"linen in both views")
	s.elapsed+=Day.RISE+.1
	expect(Day.use(s,Day.task(s)),"dress at wardrobe")
	s.elapsed+=Day.BUTTON+.1
	var dressed:=check_views(s.craft.armor)
	expect(dressed[0]!=linen[0] and dressed[1]!=linen[1] and s.craft.gear.equipped_armor==id,"sleep preserves gear")
	expect(g.hud.hearth._model._appearance==Look.preset(2) and g.field._scene._cast.hero._appearance==Look.preset(2),"new cosmetics in both views")

func duel()->void:
	var state:=Gear.State.new()
	state.place="marcus"
	state.bag={"chain_mail":1}
	state.craft={"armor":"chain_mail"}
	var arena:=preload("res://arena/arena.gd").new()
	var canvas:=Node2D.new()
	root.add_child(canvas)
	arena.enter(state,"marcus")
	arena.present_3d(canvas,state,Vector2(1280,720),false)
	var room:=arena._volume as Stage
	expect(room.hero._armor=="chain_mail" and room.foe._armor=="","duelist alone wears mail")
	var fitted:=shape(room.hero)
	state.craft.armor=""
	arena.present_3d(canvas,state,Vector2(1280,720),false)
	expect(room.hero._armor=="" and shape(room.hero)!=fitted,"paused duel drops mail")
	state.craft.armor="chain_mail"
	state.arena.time+=.1
	arena.present_3d(canvas,state,Vector2(1280,720),false)
	expect(shape(room.hero)==fitted,"moving duel restores same armor")
	state.bag.clear()
	arena.present_3d(canvas,state,Vector2(1280,720),false)
	expect(room.hero._armor=="","stale armor reference gives no armor")
	canvas.free()

func run()->void:
	rig()
	duel()
	root.size=Vector2i(1280,720)
	g.testing=true
	g.touch_platform=true
	g.field.use_3d=true
	root.add_child(g)
	g.set_process(false)
	g.set_physics_process(false)
	await process_frame
	if not g.archive._directory.begins_with("user://test_") or g.archive.occupied(1):
		quit(2)
		return
	g.session.begin(1,1927,0)
	g._activate()
	inventory()
	await g.music.shutdown()
	g.queue_free()
	await process_frame
	print("Armor visuals ",checks," checks, ",failures," failures")
	quit(int(failures>0))
