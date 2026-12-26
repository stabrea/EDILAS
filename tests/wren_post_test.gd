extends SceneTree
## A real household, both recipients, both wing materials, both traditions.
## Advance through the household clock and reload each stage in an isolated slot.
const Session=preload("res://core/session.gd")
const Archive=preload("res://core/archive.gd")
const Family=preload("res://community/household.gd")
const Post=Family.Post
const Stage=preload("res://pilgrimage3d/household.gd")
const Ensemble=preload("res://pilgrimage3d/ensemble.gd")
var game:=Session.new()
var cast:=Ensemble.new()
var failed:=0
var count:=0
var db:Archive

func _initialize()->void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):
		quit(2)
		return
	run.call_deferred()

func check(ok:bool,why:String)->void:
	count+=1
	if not ok:
		failed+=1
		printerr("FAIL Wren ",why)

func page(id: String="bird")->Dictionary:
	return game.household.panel(game.s,id)

func row(prefix: String,id: String="bird")->String:
	for r: Dictionary in page(id).rows:
		if r.id.begins_with(prefix):return r.id
	return ""

func choice(cmd: String)->String:
	return row("wings:"+cmd+":")

func press(cmd: String)->void:
	var id:=choice(cmd)
	check(id!="" and game.household.act(game.s,id)=="page:bird","row "+cmd)
	check(game.household.act(game.s,id)=="","no replay "+cmd)

func restore()->void:
	var before:=game.s
	if not db.write(before):
		check(false,"save "+db.error)
		return
	var opened:=db.read_slot(1)
	if not opened:
		check(false,"load "+db.error)
		return
	game.restore(opened)
	check(game.s.flags[Post.KEY]==before.flags[Post.KEY] and game.s.flags[Family.KEY]==before.flags[Family.KEY],"both household records return")

func draw(still:=false,dt:=.05)->void:
	Stage.draw(game.s,game.s.elapsed,still,cast._person,cast._bodies,dt)

func bird_scene(wing:String,letter:bool)->void:
	var before:=var_to_bytes(game.s.flags)
	var time:=game.s.elapsed
	draw()
	var actor:Stage.Figure=cast._bodies.kin_wren.actor
	var bird:Stage.Clockbird=cast._bodies.kin_wren.get("bird")
	check(bird!=null,"bird built")
	if not bird:return
	var grip:=actor._body.transform*actor._joints.arm_r.transform*actor._joints.wrist_r.transform*Stage.Figure.GRIP
	check((grip+Vector3.UP*.179).distance_to(bird.position)<.003,"rests on the hand")
	check(bird.kind==wing and bird.parcel.visible==letter,"right wing material and envelope")
	var left:=bird.left.mesh
	var wing_low:=10.
	var wing_high:=-10.
	var max_height:=0.
	for tick in 127:
		draw()
		max_height=maxf(max_height,bird.position.y-bird.perch.y)
		wing_low=minf(wing_low,bird.left.rotation.z)
		wing_high=maxf(wing_high,bird.left.rotation.z)
		if absf(bird.left.rotation.z+bird.right.rotation.z)>.001:check(false,"paired wing phase")
	check(max_height>1.3 and wing_high-wing_low>1.0,"bird rises and flaps")
	check(bird.position.distance_to(bird.perch)<.001,"lands back on the hand")
	check(bird.left.mesh==left and cast._bodies.kin_wren.bird==bird,"same meshes throughout flight")
	draw(true)
	var perched:=bird.transform
	draw(true)
	check(bird.transform==perched and bird.position==bird.perch,"reduced motion")
	draw(false,0.0)
	check(not bird.visible and time==game.s.elapsed and var_to_bytes(game.s.flags)==before,"closed sheet and simulation isolated")

func route(seed: int,wing: String,tradition: String)->void:
	cast.reset()
	db=Archive.new("wren_"+str(Time.get_ticks_usec()),true)
	game.begin(1,seed,1)
	game.move_to("room","home",0,1,Vector2(0,2))
	var s:=game.s
	s.social.married=true
	s.social.partner="lily"
	s.social.bonds.lily=1200
	var initial:=var_to_bytes(s.flags)
	check(row("page:bird","home")=="" and choice(wing)=="" and var_to_bytes(s.flags)==initial,"no child, no changes")
	check(game.household.act(s,row("ask:","adopt"))=="page:home","offer")
	game.advance(1440)
	check(game.household.act(s,row("welcome:","adopt"))=="page:home","adopt")
	check(choice(wing)=="","move-in day belongs to Wren")
	game.advance(1440)
	check(s.messages.any(func(v:String)->bool:return v.contains("clockwork bird")),"first morning notice")
	check(row("page:bird","home")=="page:bird","entry on family page")
	s.bag.erase(wing)
	var stale:=choice(wing)
	check(stale!="" and game.household.act(s,stale)=="" and not s.flags.has(Post.KEY),"no cost or commitment without supplies")
	var who:="harold" if seed==1927 else "martha"
	var other:="martha" if who=="harold" else "harold"
	game.advance(1440)
	check(s.trade({},{wing:2}) and game.household.act(s,stale)=="","reject stale choice")
	var old:=s.count(wing)
	press(wing)
	check(choice("wood")=="" and choice("cloth")=="" and s.count(wing)==old-1,"only one material")
	check(page().body.contains(who.capitalize()),"Wren chose the neighbour")
	restore()
	s=game.s
	bird_scene(wing,true)
	check(choice("deliver")=="","no long-distance handoff")
	if who=="harold":game.move_to("room","tavern",0,1,Vector2(0,-2))
	else:
		game.move_to("field","",0)
		s.pos=Vector2(game.world.lookup(who).p)+Vector2.DOWN
	check(s.near(who),"near "+who)
	var lines: Array=[]
	Post.add_topic(s,other,lines)
	check(lines.is_empty(),"wrong recipient")
	var npc:=game.social.panel(s,"npc:"+who)
	check(npc.rows[0].id=="go:family:bird","conversation shortcut")
	var handoff:=choice("deliver")
	var at:=s.pos
	s.pos=Vector2(9,7)
	check(game.household.act(s,handoff)=="","no remote delivery")
	s.pos=at
	var trust:=int(s.social.bonds.get(who,0))
	press("deliver")
	check(s.social.bonds[who]==trust+10 and page().body.contains("tomorrow"),"letter delivered once")
	check(game.social.panel(s,"npc:"+who).rows[0].id!="go:family:bird","topic consumed")
	game.move_to("room","home",0,1,Vector2(0,2))
	restore()
	s=game.s
	check(choice("table")=="" and choice("parcel")=="","reply waits")
	bird_scene(wing,false)
	game.advance(1440)
	check(s.messages.any(func(v:String)->bool:return v.contains("letter to the hearth")),"return notice")
	var delayed:=choice(tradition)
	game.advance(1440*8)
	check(game.household.act(s,delayed)=="" and choice(tradition)!="","late answer, stale button rejected")
	var rep:=int(s.social.inn.rep)
	var xp:=int(s.mark.skills.get("exploration",0))
	press(tradition)
	check(s.social.inn.rep==rep+(3 if tradition=="table" else 0) and s.mark.skills.get("exploration",0)==xp+(15 if tradition=="parcel" else 0),"initial consequences")
	restore()
	s=game.s
	check(choice("table")=="" and choice("parcel")=="" and choice("share")=="","permanent tradition")
	game.advance(1440*7)
	var food:="carrot" if tradition=="table" else "berry"
	s.bag.erase(food)
	var step:=choice("share")
	check(step!="" and game.household.act(s,step)=="" and choice("share")==step,"can bring food later")
	check(s.trade({},{food:1}),"restock")
	press("share")
	check(s.count(food)==0 and s.social.inn.rep==rep+(4 if tradition=="table" else 0) and s.mark.skills.get("exploration",0)==xp+(25 if tradition=="parcel" else 0),"seasonal consequences")
	restore()
	s=game.s
	check(choice("share")=="","no repeated reward")
	s.day+=Family.YEAR*11
	check(game.household.act(s,row("cartographer:","home"))=="page:home","adult career remains available")
	check(s.trade({},{food:1}),"next harvest")
	press("share")
	check(page().body.contains("marks each open door"),"adult echo")
	s.flags[Post.KEY]={"wing":5}
	check(page().rows.size()==1 and choice("share")=="" and choice("wood")=="","invalid optional state fails closed")
	draw()
	check(not cast._bodies.kin_wren.bird.visible,"no leftover courier")

func run()->void:
	root.add_child(cast)
	for seed: int in [1927,1928]:
		for wing: String in ["cloth","wood"]:
			for tradition: String in ["table","parcel"]:
				route(seed,wing,tradition)
				await process_frame
	cast.free()
	print("Wren post ",count," checks, ",failed," failures")
	quit(int(failed>0))
