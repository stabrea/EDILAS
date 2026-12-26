extends SceneTree
## Belonging to the same household, street and expedition must mean the
## same thing at the counter, on a friend's card, at school and after rest.
const Session = preload("res://core/session.gd")
const Clinic = preload("res://community/clinic.gd")
const Forge = preload("res://community/forge_trade.gd")
const Party = preload("res://community/party.gd")
const Lane = preload("res://community/northgate.gd")
const Life = preload("res://community/daily_lives.gd")
const School = preload("res://community/school.gd")
const South = preload("res://world/southbank.gd")
const Archive = preload("res://core/archive.gd")
var game := Session.new()
var school := School.new()
var checks := 0
var failures := 0

func expect(ok:bool, label:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL social ",label)

func option(page:Dictionary, prefix:String) -> String:
	for row:Dictionary in page.rows:
		if str(row.id).begins_with(prefix):return row.id
	return ""

func recovery() -> void:
	for minute:int in [1,60,419,420,720,1439]:
		game.begin(1,1927,1)
		var s:=game.s
		game.advance(1440+minute-s.minute)
		game.fall()
		expect(Clinic.bonus(s,"stamina")==-2.0,"injury initially penalizes "+str(minute))
		var d:=Clinic._data(s)
		d.reed=s.day
		d.shift=s.day
		d.rounds=1
		s.set_meta(Clinic.CONTACT,2.0)
		var old_day:=s.day
		var quote:=option(Clinic.new().panel(s,"field"),"care:")
		game.rest()
		expect(s.day==old_day+int(minute>=420) and s.minute==420,"dawn clock")
		expect(Clinic.status(s)=="" and Clinic.bonus(s,"stamina")==0.0,"rest clears injury at "+str(minute))
		expect(not s.has_meta(Clinic.CONTACT),"rest clears contact")
		expect(Clinic._data(s).shift==old_day and Clinic._data(s).rounds==1,"rest preserves wages")
		if minute<420:
			Clinic.fallen(s)
			expect(quote!=option(Clinic.new().panel(s,"field"),"care:"),"new injury requires new quote")
	game.begin(1,1927,1)
	game.s.minute=120
	game.rest()
	expect(not game.s.flags.has(Clinic.KEY),"no empty ledger for a healthy sleeper")

func injured_workers() -> void:
	game.begin(1,1927,1)
	var s:=game.s
	s.minute=520
	game.world.schedule(s)
	s.pos=Vector2(game.world.lookup("marcus").p)
	school.act(s,option(school.panel(s,"campus"),"school:"))
	var spar:=option(school.panel(s,"lesson:marcus"),"school:")
	expect(spar.ends_with(":spar:marcus"),"healthy Marcus offers spar")
	s.social.bonds.marcus=1000
	s.social.bonds.garrett=1000
	game.social.act(s,"ally:marcus")
	game.party.act(s,option(game.party.panel(s,"friends"),"join:garrett"))
	expect(Party.second_id(s)=="garrett","normal support")
	game.fall()
	expect(s.social.injury.marcus==s.day+1 and s.social.injury.garrett==s.day+1,"two resting companions")
	s.pos=Vector2(game.world.lookup("marcus").p)
	expect(option(school.panel(s,"lesson:marcus"),"school:")=="","resting Marcus cannot coach a spar")
	expect(school.act(s,spar)=="","pre-defeat offer expired")
	game.fight("marcus",true)
	expect(s.mode=="field","resting Marcus cannot fight")
	if s.mode=="arena":game._resolve_match("lost")
	s.pos=Vector2(game.world.lookup("garrett").p)+Vector2.DOWN
	expect(not Forge.working(s) and not Forge.counter(s),"resting Garrett closes the counter")
	expect(not Life.at_forge(s),"injured smith cannot mend Mina’s lamp")
	expect(game.social.panel(s,"friend:garrett").body.contains("Resting"),"ledger shows injury")
	Forge.tick(s,0.1)
	expect(not s.flags.has(Forge.KEY),"no new production costs while injured")
	s.social.injury.erase("garrett")
	expect(Forge.working(s) and Forge.counter(s) and Life.at_forge(s),"treatment reopens work")
	s.pos=Vector2(game.world.lookup("marcus").p)
	game.advance(1440)
	expect(option(school.panel(s,"lesson:marcus"),"school:").ends_with(":spar:marcus"),"recovered Marcus can spar")

func companions() -> void:
	for p:Vector2 in [Vector2(-15,18),Vector2(19,14),Vector2(3,22),Vector2(-8,-16),Vector2.ZERO]:
		game.begin(1,1927,1)
		var s:=game.s
		s.social.bonds.marcus=1000
		s.social.bonds.garrett=1000
		s.pos=Vector2(game.world.lookup("marcus").p)
		game.social.act(s,"ally:marcus")
		s.pos=p
		var invite:=option(game.party.panel(s,"friends"),"join:garrett")
		expect(invite!="","second friend invitation in Haven "+str(p))
		expect(Session.Community.Memories._in_haven(s),"witness conversation in Haven "+str(p))
	game.begin(1,1927,1)
	var s:=game.s
	s.social.bonds.marcus=1000
	s.social.bonds.garrett=1000
	s.pos=Vector2(game.world.lookup("marcus").p)
	game.social.act(s,"ally:marcus")
	s.pos=Vector2.ZERO
	var invite:=option(game.party.panel(s,"friends"),"join:garrett")
	s.pos=Vector2(-21,-2)
	expect(game.party.act(s,invite)=="","outside invitation rejected")
	expect(not Session.Community.Memories._in_haven(s),"witness conversation stays in Haven")
	s.pos=Vector2.ZERO
	game.party.act(s,invite)
	var card:=game.social.panel(s,"friend:garrett")
	expect(card.body.contains("Traveling with you") and option(card,"speak:garrett")!="","support is present and can speak")
	var route:=game.social.act(s,"speak:garrett")
	expect(route=="go:social:companion:garrett","support uses real conversation")
	expect(option(game.social.panel(s,"companion:garrett"),"page:forge")=="","no portable shop")
	var ledger:=Archive.new("test_people_"+str(OS.get_process_id()),true)
	expect(ledger.write(s),"support save")
	var restored:=ledger.read_slot(1)
	expect(restored!=null,"restore")
	if restored==null:return
	game.restore(restored)
	s=game.s
	expect(Party.second_id(s)=="garrett" and game.social.panel(s,"friend:garrett").body.contains("Traveling"),"saved support")
	school.act(s,option(school.panel(s,"campus"),"school:"))
	s.craft.mastery.iron=1
	expect(option(school.panel(s,"lesson:garrett"),"school:").ends_with(":share:garrett"),"support can witness class")
	game.party.act(s,option(game.party.panel(s,"friends"),"send:garrett"))
	expect(option(game.social.panel(s,"friend:garrett"),"speak:")=="","departed friend no longer in the party")

func deliveries() -> void:
	var market:=Lane.new()
	for i in 4:
		game.begin(1,1927,1)
		var s:=game.s
		var key:="neighbor_"+str(i)
		s.pos=Vector2(game.world.lookup(key).p)
		var order:=Lane._order(s,i)
		expect(s.trade({}, {order.item:1}),"obtain requested item")
		expect(market.act(s,order.id)=="close","delivery occurs before greeting")
		var greet:=Lane.receipt(s,i,"visit")
		expect(Life.greeted(s,key),"hand-off counts as greeting")
		market.act(s,greet)
		market.act(s,greet)
		expect(s.social.bonds[key]==45 and Life.greeted(s,key),"same friendship in either order")
		expect(option(market.panel(s,key),greet)=="","no extra greeting")

func tavern() -> void:
	const Inn=preload("res://community/tavern.gd")
	for south:bool in [true,false]:
		game.begin(1,1927,1,null,south)
		var s:=game.s
		var actual:=Vector2i(game.world.lookup("tavern").p)
		var other:=Vector2i(-1,-5) if south else Vector2i(South.PLOTS.tavern)
		expect(actual!=other,"two distinct inn plots")
		var baseline:=Inn._ambience(s)
		s.blocks[other+Vector2i.DOWN*4]=["table"]
		expect(Inn._ambience(s)==baseline,"no ghost warmth at former plot")
		s.blocks[actual+Vector2i.DOWN*4]=["lantern"]
		expect(Inn._ambience(s)==baseline+3,"warmth at real plot")
		s.blocks[actual+Vector2i.DOWN*5]=["lantern"]
		expect(Inn._ambience(s)==baseline+3,"repeated lanterns remain one benefit")
		s.social.inn.table=1
		s.social.inn.seated=1438
		s.minute=1439
		game.advance(1)
		expect(s.social.inn.table==-1 and s.social.inn.last.missed>=1,"seated guest charged to prior night")

func _initialize() -> void:
	if not OS.get_user_data_dir().contains("EDILAS_QA_"):quit(2);return
	recovery()
	injured_workers()
	companions()
	deliveries()
	tavern()
	print("Social logic ",checks," checks, ",failures," failures")
	quit(int(failures>0))
