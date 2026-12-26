extends SceneTree
## Isolated saves, normal harvest transaction and actual dawn collision rules.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Grove = preload("res://community/coppice.gd")
const Fruit = preload("res://journey/orchard.gd")
const View = preload("res://pilgrimage3d/orchard.gd")
const TIMBER := Vector2i(-9,4)
const APPLE := Vector2i(-10,6)
const POND := Vector2i(7,4)
const HERE := Vector2(-8,4)
const LILY := Vector2(-3,3)
var game:=Session.new()
var count:=0
var failures:=0

func check(ok: bool,label: String)->void:
	count+=1
	if not ok:
		failures+=1
		printerr("FAIL coppice ",label)

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	run.call_deferred()

func offer()->String:
	var page:=game.social.panel(game.s,"npc:lily")
	for row: Dictionary in page.rows:
		if row.id.begins_with("coppice:seed:"):return row.id
	return ""

func stump()->Dictionary:
	for entry: Dictionary in game.candidates():
		if entry.id=="coppice":return entry
	return {}

func cut(point: Vector2i)->void:
	game.s.pos=Vector2(point+Vector2i.RIGHT)
	game.eco.timber.use(game,{"id":"tree","kind":"resource","p":point})
	game.eco.timber.step(game,1.22)
	check(stump().is_empty(),"no premature stump during the fall")
	game.eco.timber.step(game,.86)
	check(game.eco.depleted(game.s,point),"received timber at "+str(point))

func run()->void:
	game.begin(1,1927,1)
	var s:=game.s
	var book:=Archive.new("test_coppice_"+str(OS.get_process_id()),true)
	s.pos=LILY
	check(offer()=="" and not s.flags.has(Grove.KEY),"old journey reads stay inert")
	var opening:String=game.social.panel(s,"npc:lily").body
	s.pos=HERE
	s.stamina=0
	game.eco.gather(s,TIMBER,"tree")
	check(not s.flags.has(Grove.KEY),"failed chopping has no witnesses")
	s.stamina=s.max_stamina
	s.bag.erase("seed")
	var timber:=s.count("wood")
	cut(TIMBER)
	check(s.count("wood")>=timber+3 and s.depleted[TIMBER]==4,"ordinary yield and wild growth")
	var target:=stump()
	if target.is_empty():printerr("FAIL missing stump");quit(1);return
	var link:=game.interact(target)
	check(link=="go:social:coppice:-9:4:1","Use at a stump")
	var menu:=link.trim_prefix("go:social:")
	check(game.social.panel(s,menu).body.contains("Lily"),"first seed route")
	s.pos=LILY
	check(game.social.panel(s,"npc:lily").body!=opening,"Lily responds to the cut")
	var seed:=offer()
	check(seed=="coppice:seed:1","one spare seed offered")
	s.pos=Vector2.ZERO
	check(game.social.act(s,seed)=="" and s.count("seed")==0,"walked away")
	s.pos=LILY
	var trade:=s.trade_fn
	s.trade_fn=func(_a:Variant,_b:Dictionary,_c:Dictionary,_d:int)->bool:return false
	game.social.act(s,seed)
	check(offer()==seed and s.count("seed")==0,"pack refusal preserves seed")
	s.trade_fn=trade
	check(game.social.act(s,seed)=="close" and s.count("seed")==1,"gift accepted")
	game.social.act(s,seed)
	check(offer()=="" and s.count("seed")==1,"spent gift cannot duplicate")
	s.pos=HERE
	var plant:String=game.social.panel(s,menu).rows[0].id
	check(plant=="coppice:plant:-9:4:1","explicit cost action")
	s.pos=Vector2(7,0)
	check(game.social.panel(s,"npc:garrett").body.contains("Rowan"),"smith suggests hearth")
	check(game.social.act(s,plant)=="" and s.count("seed")==1,"cannot plant remotely")
	s.pos=HERE
	s.blocks[TIMBER]=["floor"]
	check(game.social.act(s,plant)=="" and s.count("seed")==1,"no roots under a building")
	s.blocks.erase(TIMBER)
	check(game.social.act(s,plant)=="close" and s.count("seed")==0,"one seed planted")
	check(s.depleted[TIMBER]==2 and not s.blocked(TIMBER),"grows only at dawn")
	check(stump().is_empty() and game.social.act(s,plant)=="","no duplicate action")
	check(book.write(s),"save planted shoot")
	var restored:=book.read_slot(1)
	if restored==null:printerr("FAIL restoration ",book.error);quit(1);return
	game.restore(restored)
	s=game.s
	check(s.depleted[TIMBER]==2 and Grove.read(s).shoots[TIMBER]==1,"reload restores actual claim")
	var view:=View.new()
	var camera:=Camera3D.new()
	root.add_child(view)
	root.add_child(camera)
	var obj:={TIMBER:{"p":Vector2(TIMBER),"tree":false,"anchor":{"kind":"stump","region":0}}}
	var saved:=var_to_bytes(s.flags)
	view.sync(s,obj,false,camera)
	check(view._grove.planted.size()==1 and view._grove.planted[TIMBER].visible,"shoot above stump")
	var mesh:Mesh=view._grove.planted[TIMBER].mesh
	check(mesh.get_surface_count()==1 and mesh.surface_get_array_index_len(0)<2100,"one bounded mesh")
	for point:Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		check(point.is_finite(),"shoot geometry")
	view.sync(s,obj,true,camera)
	check(view._grove.planted[TIMBER].rotation.z==0 and saved==var_to_bytes(s.flags),"quiet mode and pure render")
	s.pos=Vector2(TIMBER)
	game.advance(1440)
	check(not s.blocked(TIMBER) and s.depleted[TIMBER]==3,"new roots never trap a pilgrim")
	s.pos=HERE
	game.advance(1440)
	view.sync(s,obj,true,camera)
	check(view._grove.planted.is_empty() and s.blocked(TIMBER),"tree replaces shoot when clear")
	s.pos=LILY
	check(game.social.panel(s,"npc:lily").body.contains("stake"),"Lily remembers the new tree")
	cut(TIMBER)
	s.pos=LILY
	check(offer()=="" and not Grove.read(s).shoots.has(TIMBER),"cutting revisits the same place without extra gifts")
	s.pos=Vector2(-4,3)
	check(game.craft.act(s,"kindling:3")=="close","send timber")
	game.advance(ceili(preload("res://community/firewood.gd").arrival(s))+1)
	s.pos=Vector2(7,0)
	check(game.social.panel(s,"npc:garrett").body.contains("promised Harold"),"smith remembers delivery")
	game.move_to("room","tavern",0,1,Vector2(0,-2))
	check(game.social.panel(s,"npc:harold").body.contains("Rowan"),"Harold remembers the same load")
	var claim:String=game.social.panel(s,"tavern").rows.front().id
	check(game.social.act(s,claim)=="close","collect Harold’s stew")
	game.move_to("field","",0)
	game.advance(1440)
	check(s.depleted[TIMBER]==6,"untended wood remains a stump on day two")
	s.pos=HERE
	check(game.social.act(s,plant)=="" and s.depleted[TIMBER]==6,"stale day rejected")
	game.advance(2880)
	check(not game.eco.depleted(s,TIMBER),"natural return without a seed")
	cut(POND)
	s.pos=Vector2(3,4)
	check(Grove.line(s,"silas").contains("shade"),"changed shade at the millpond")
	cut(APPLE)
	s.pos=Vector2(-9,6)
	check(s.trade({},{"seed":1}),"plant an orchard seed")
	check(game.social.act(s,"coppice:plant:-10:6:6")=="close","orchard tends real fruiting tree")
	game.advance(1440)
	check(Fruit.ripe(s,APPLE) and game.eco.depleted(s,POND),"one orchard returns early, pond unchanged")
	check(s.trade({},{"wood":2}),"spare timber")
	s.pos=Vector2(-4,3)
	check(game.craft.act(s,"kindling:7")=="close","new order predates another cut")
	game.advance(ceili(preload("res://community/firewood.gd").arrival(s))+1)
	cut(TIMBER)
	s.pos=Vector2(7,0)
	check(Grove.line(s,"garrett").contains("full load"),"logs felled later never credited to a prior delivery")
	var snapshot:=Grove.read(s).duplicate(true)
	Grove.cut(s,Vector2i(-90,10))
	check(Grove.read(s)==snapshot,"no rumours from remote wilderness")
	for day in 50:
		for p:Vector2i in Grove.GROVE:Grove.cut(s,p)
	check(Grove.read(s).cuts.size()==Grove.GROVE.size(),"bounded to Haven")
	s.flags[Grove.KEY]={"last":TIMBER,"given":true,"cuts":{TIMBER:"bad"},"shoots":{}}
	check(Grove.read(s).is_empty() and not Grove.can_tend(s,TIMBER),"malformed memory ignored")
	camera.queue_free()
	view.queue_free()
	await process_frame
	print("Coppice ",count," checks, ",failures," failures")
	quit(int(failures>0))
