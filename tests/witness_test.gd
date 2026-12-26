extends SceneTree
## Evidence must follow the people present, never the most recent tree alone.
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Grove = preload("res://community/coppice.gd")
const POND := Vector2i(7,4)
const FARM := Vector2i(-9,4)
const SILAS := Vector2(3,5)
const LILY := Vector2(-3,4)
var game := Session.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	checks+=1
	if ok:return
	failures+=1
	printerr("FAIL witness ",label)

func cut(p: Vector2i) -> void:
	game.s.pos=Vector2(p+Vector2i.RIGHT)
	game.eco.timber.use(game,{"id":"tree","kind":"resource","p":p})
	game.eco.timber.step(game,1.22)
	game.eco.timber.step(game,.86)
	check(game.eco.depleted(game.s,p),"ordinary timber harvest "+str(p))

func option(id: String,prefix: String) -> String:
	for row: Dictionary in game.social.panel(game.s,"npc:"+id).rows:
		if row.id.begins_with(prefix):return row.id
	return ""

func weather(v: String) -> void:
	game.s.weather=v
	game.world.schedule(game.s)

func plant(p: Vector2i) -> void:
	var s:=game.s
	s.pos=Vector2(p+Vector2i.RIGHT)
	if not s.count("seed"):check(s.trade({},{"seed":1}),"seed available")
	check(game.social.act(s,"coppice:plant:%d:%d:%d"%[p.x,p.y,s.day])=="close","plant %s"%p)

func recovery() -> void:
	game.begin(1,1927,1)
	var s:=game.s
	var residents:=game.world.atlas.residents+game.world.atlas.vendors+game.world.atlas.neighbors
	for id:String in ["marcus","elena","lily","eldric","garrett"]:
		s.social.injury[id]=s.day+1
	for sky:String in ["clear","rain"]:
		weather(sky)
		var last: Dictionary={}
		for minute in 1440:
			s.minute=minute
			game.world.schedule(s)
			var cells: Dictionary={}
			for actor: Dictionary in residents:
				var p: Vector2i=actor.p
				if cells.has(p) or p.distance_squared_to(last.get(actor.id,p))>1:
					check(false,"%s %d %s conflict %s at %s"%[sky,minute,actor.id,cells.get(p,last.get(actor.id,p)),p])
					return
				cells[p]=actor.id
				if last.get(actor.id)!=p:
					var tile:=game.world.tile(p)
					check(tile.protected and not tile.solid,"protected route %s %s"%[actor.id,p])
				last[actor.id]=p
			if minute!=520:continue
			for id:String in s.social.injury:
				var person:=game.world.lookup(id)
				s.pos=Vector2(person.p)
				check(person.p!=game.world.atlas.ROUTINES[id][0],"away from work "+id)
				check(s.near(id) and game.social.talk(s,id)!="","can visit resting "+id)
	s.flags.injured=true
	s.chapter=3
	s.unlocked=2
	game.advance(481)
	weather("clear")
	var watch:=game.world.lookup("marcus")
	s.pos=Vector2(watch.p)
	check(game.world.lookup("garrett").p==Vector2i(7,0),"one-day injury ends")
	check(watch.p==Vector2i(-1,3) and game.interact(watch)=="go:story:marcus_watch","story injury keeps route and watch quest")
	check(game.story.act(s,"watch:people")=="page:marcus_watch","Marcus can still respond")

func report_and_inspect(tell: String) -> void:
	var s:=game.s
	var first:=var_to_bytes(s.flags)
	for i in 4:game.social.panel(s,"npc:silas")
	check(first==var_to_bytes(s.flags),"opening a menu never spreads news")
	s.pos=LILY
	check(game.social.act(s,tell)=="","report cannot be given remotely")
	s.pos=Vector2(game.world.lookup("silas").p)
	check(game.social.act(s,tell.replace(":7:4:",":9:8:"))=="","wrong tree refused")
	check(game.social.act(s,tell)=="close","player shares news")
	check(game.social.act(s,tell)=="" and option("silas","coppice:tell:")=="","no duplicate report")
	check(Grove.line(s,"silas").contains("told me"),"credit the teller")
	check(not Grove.read(s).eyes[POND].has("lily"),"telling Silas does not inform Lily")
	game.social.talk(s,"silas")
	check(Grove.line(s,"silas").contains("told me"),"storm still blocks inspection")
	weather("clear")
	s.pos=SILAS
	check(Grove.line(s,"silas").contains("told me"),"no inspection on passive reads")
	game.social.talk(s,"silas")
	check(Grove.line(s,"silas").contains("spotted a stump") and not Grove.line(s,"silas").contains("saw you"),"checking the stump never identifies the cutter")
	var inspected:Dictionary=Grove.read(s).eyes[POND].silas
	check(inspected.at==1440*s.day+s.minute and inspected.via=="found","inspection time")
	weather("storm")
	plant(POND)
	s.pos=Vector2(game.world.lookup("silas").p)
	check(not Grove.line(s,"silas").contains("shoot"),"restoration also needs evidence")
	var planted:=option("silas","coppice:tell:")
	check(planted.contains(":shoot:") and game.social.act(s,tell)=="","report matches current growth")
	var bond:int=s.social.bonds.silas
	check(game.social.act(s,planted)=="close" and s.social.bonds.silas==bond,"no reward for reporting own planting")
	game.advance(1440)
	s.pos=Vector2(game.world.lookup("silas").p)
	check(game.social.act(s,planted)=="","expired report refused")
	check(not Grove.line(s,"silas").contains("Shade again"),"dawn does not publish growth")

func obstruction() -> void:
	game.begin(1,1927,1)
	var s:=game.s
	s.blocks[Vector2i(5,5)]=["wall"]
	s.blocks[Vector2i(5,4)]=["wall"]
	cut(POND)
	s.pos=SILAS
	check(Grove.line(s,"silas")=="","opaque wall defeats distance")
	s.blocks.clear()
	check(game.social.talk(s,"silas")!="" and Grove.line(s,"silas").contains("spotted"),"successful visit after wall removed")
	var notes:=Grove.read(s)
	notes.erase("eyes")
	check(Grove.line(s,"silas")=="" and not notes.has("eyes"),"old ledgers don't invent a witness")
	notes.eyes={POND:{"silas":{"at":1440*s.day+s.minute+1,"date":s.day,"stage":"cut","via":"seen"}}}
	check(Grove.line(s,"silas")=="","future testimony ignored")
	notes.eyes[POND].silas="damaged"
	check(Grove.line(s,"silas")=="" and Grove.read(s).cuts.has(POND),"bad witness evidence leaves growth intact")
	game.social.talk(s,"silas")
	check(notes.eyes[POND].silas.via=="found","fresh inspection repairs the damaged note")
	game.advance(1440*4)
	s.pos=Vector2(game.world.lookup("silas").p)
	check(Grove.line(s,"silas")=="" and not option("silas","coppice:tell:"),"old news expires")

func timing() -> void:
	game.begin(1,1927,1)
	var s:=game.s
	s.pos=Vector2(7,2)
	s.blocks[Vector2i(5,3)]=["wall"]
	check(Grove.Witness.Space.visible(s,SILAS,Vector2(6.49,4.1275)) and not Grove.Witness.Space.visible(s,SILAS,s.pos),"only actor hidden")
	game.eco.gather(s,POND,"tree")
	check(s.depleted.has(POND) and Grove.Witness.known(s,Grove.read(s),POND,"silas").is_empty(),"seeing only the trunk does not establish who cut it")
	game.begin(1,1927,1)
	s=game.s
	s.pos=Vector2(8,4)
	game.eco.timber.use(game,{"id":"tree","kind":"resource","p":POND})
	game.eco.timber.step(game,.30)
	check(not s.flags.has(Grove.KEY),"partial swing has no consequences")
	weather("storm")
	game.eco.timber.step(game,1.7)
	s.pos=Vector2(game.world.lookup("silas").p)
	check(s.depleted.has(POND) and Grove.line(s,"silas")=="","visibility at actual contact wins")
	var pending:=option("silas","coppice:tell:")
	game.advance(1440)
	weather("storm")
	s.pos=Vector2(game.world.lookup("silas").p)
	check(not pending.is_empty() and game.social.act(s,pending)=="","same stump and next day's agenda reject a stale report")
	game.begin(1,1927,1)
	s=game.s
	cut(POND)
	s.pos=LILY
	var seed:=option("lily","coppice:seed:")
	check(seed!="" and game.social.act(s,seed)=="close","seed request introduces the subject")
	check(Grove.line(s,"lily").contains("told me") and Grove.line(s,"lily").contains("pond"),"seed request shares location only with Lily")
	check(not Grove.read(s).eyes[POND].has("thomas"),"story stays local")
	s.pos=SILAS
	s.region=1
	check(Grove.line(s,"silas")=="" and not option("silas","coppice:tell:"),"no dialogue outside Haven")

func recognition() -> void:
	game.begin(1,1927,1)
	var s:=game.s
	cut(POND)
	plant(POND)
	s.pos=SILAS
	check(Grove.line(s,"silas").contains("saw you tend"),"resident sees repair")
	var db:=Archive.new("witness_"+str(OS.get_process_id()),true)
	check(db.write(s),"save direct testimony")
	var restored:=db.read_slot(1)
	check(restored!=null,"load direct testimony")
	if restored==null:return
	game.restore(restored)
	s=game.s
	check(Grove.line(s,"silas").contains("saw you tend"),"restored witness and field binding")
	check(game.social.talk(s,"silas")!="" and s.social.bonds.silas==25,"normal greeting plus one gesture")
	check(game.social.talk(s,"silas")!="" and s.social.bonds.silas==25,"no duplicate recognition")
	game.advance(1440)
	weather("clear")
	cut(POND)
	check(Grove.read(s).eyes[POND].silas.date==s.day,"fresh cut replaces old testimony")
	plant(POND)
	s.pos=SILAS
	check(game.social.talk(s,"silas")!="" and s.social.bonds.silas==45,"repeating the cycle gives only a normal greeting")
	game.begin(1,1927,1)
	s=game.s
	s.companion="lily"
	s.battle.companion=Vector2(8,4)
	cut(POND)
	check(Grove.line(s,"lily").contains("saw you"),"companion sees from beside the player")
	s.battle.companion=LILY
	plant(POND)
	check(not Grove.line(s,"lily").contains("tend"),"distant companion did not see repair")
	game.begin(1,1927,1)
	s=game.s
	s.minute=1170
	game.world.schedule(s)
	cut(POND)
	s.pos=Vector2(game.world.lookup("silas").p)
	check(Grove.line(s,"silas")=="","no distant sight after dark")
	game.begin(1,1927,1)
	s=game.s
	s.social.injury.silas=s.day+1
	cut(POND)
	s.pos=SILAS
	check(Grove.line(s,"silas")=="","injury does not create off-duty eyewitnesses")

func run() -> void:
	game.begin(1,1927,1)
	var s:=game.s
	cut(POND)
	s.pos=SILAS
	var saw:=Grove.line(s,"silas")
	print("Silas at the pond: ",saw)
	check(saw.contains("saw you") and saw.contains("shade"),"near fisher remembers who swung the axe")
	s.pos=LILY
	var distant:=Grove.line(s,"lily")
	print("Lily across Haven: ",distant)
	check(not distant.contains("Silas") and not distant.contains("stump") and not distant.contains("children"),"no knowledge across town")
	cut(FARM)
	s.pos=SILAS
	check(Grove.line(s,"silas")==saw,"later unseen cut cannot replace a witness's memory")
	game.begin(1,1927,1)
	s=game.s
	s.weather="storm"
	game.world.schedule(s)
	cut(POND)
	s.pos=Vector2(game.world.lookup("silas").p)
	var blind:=Grove.line(s,"silas")
	print("Sheltered Silas: ",blind)
	check(blind.is_empty(),"storm prevents distant sight")
	var tell:=option("silas","coppice:tell:")
	check(not tell.is_empty(),"can tell the absent fisher")
	if tell:report_and_inspect(tell)
	obstruction()
	timing()
	recognition()
	recovery()
	game.begin(1,1927,1)
	game.advance(5*1440+27)
	s=game.s
	cut(POND)
	s.pos=Vector2(3,4)
	check(Grove.read(s).eyes[POND].silas.at==s.day*1440+s.minute,"day six eye record matches the clock")
	check(Grove.line(s,"silas").contains("shade"),"pond still gets attention on day six")
	print("Witness ",checks," checks, ",failures," failures")
	quit(int(failures>0))
