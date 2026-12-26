extends RefCounted
## Northgate. A resident's inventory, orders and favours belong
## to the journey. Their route is reconstructed from the town clock.
const State=preload("res://core/state.gd")
const Lives=preload("res://community/daily_lives.gd")
const LEGACY_SITE:=Rect2i(-13,-21,26,13)
const SITE:=Rect2i(-13,-26,26,18)
const COUNTER:=Vector2i(-1,2)
# Each household takes a different cross street. Morning and afternoon
# destinations are opposite the two shops listed in its order book.
const NEIGHBORS:=[
	["Mina","worker1",-8,5,0,"Aven needs raw ore to mend our lamps. We can’t leave the steps dark.","I save the seeds from every harvest. My sister swaps them downriver."],
	["Seth","worker2",-3,6,1,"Sorrel showed me how to dry the leaves in the rafters.","Bram wants to try a new dye. I promised him a length of cloth."],
	["Ruth","worker3",3,8,3,"I promised the watch a hot breakfast.","My relief missed supper again. I’ll take a bowl up to the gate."],
	["Cal","worker0",8,9,4,"The step by my back door split in the frost.","There’s a whole table to feed at home tonight."]
]
const TRADERS:=[
	["Nelda","Seed exchange","seed",7,"berry",2,14,"I kept the seeds my mother brought through the flood. Now they feed the upper street.","flowers","flowers"],
	["Bram","Dyers’ yard","cloth",18,"herb",2,19,"Your grandmother called this shade rain at noon. Never could mix it twice.","inn","market"],
	["Ivo","Watch house","poultice",23,"wood",2,13,"First frost took the toll keeper. We still have to choose who pays for the watch.","guard","watch"],
	["Nessa","Mill kitchen","stew",32,"carrot",2,25,"My brother works the east lift. I keep a pot on until he gets home.","apron","polish"],
	["Dain","River fishery","fish",14,"wood",3,17,"A tree gone on the bank means warmer water. Trout head for deeper pools.","angler","mending"],
	["Aven","Lantern works","ore",10,"iron",1,28,"I mend the lamps after dark. That is when you can see which ones are broken.","smith","market"],
	["Sorrel","Apothecary","herb",10,"berry",3,20,"A little bruising is fine. Bring me fruit before it ferments.","doctor","medicine"],
	["Teo","Miners’ lodge","iron",27,"ore",3,30,"When the bell rang, we came up two short. I still set aside their pay.","hunter","watch"],
	["Ona","Rookery","egg",10,"seed",2,16,"The birds go quiet before a breach. They knew before we did.","glasses","ledger"],
	["Jori","Stonecutters’ hall","stone",6,"wood",3,18,"Every step here is cut from what the first shaft threw away.","chain","ledger"]
]
const PALETTES:=[
	["476846","e0b755","9c5130","ca936b"],["633869","f5936a","d3b487","925139"],
	["294668","eaba50","554137","9f6d4a"],["a74536","bb8263","492520","be7046"],
	["204f55","dd9859","674033","d7a571"],["873734","5fb0b8","3c2923","b16c4c"],
	["d7d4bd","4a817e","372b24","925339"],["574335","ae713d","c79d7a","df9966"],
	["36555b","de8a44","8c4927","885442"],["69557d","cc8b62","aa9a91","b4724c"]
]
const POLICY:=["No toll","Gate toll","Warm kitchens"]
const HOURS:="Open 06:00–20:00"
static func home(i:int) -> Vector2i:
	return Vector2i(-10+5*(i%5),-13 if i<5 else -19)

static func bounds(s:State)->Rect2i:
	return SITE if s.flags.get("northgate_life",false)==true else LEGACY_SITE

static func install(atlas:RefCounted)->void:
	# Market Street and Foundry Row are two cart-widths across. Four
	# straight alleys connect both to the cottages along Lantern Walk.
	atlas._clear(SITE)
	# Short gaps between existing protected paths on the walk to the forge.
	atlas._lane(Vector2i(-6,-3),Vector2i(-4,-3),false)
	atlas._lane(Vector2i(-2,0),Vector2i(4,0),false)
	# Thread the entrance between two orchard trees instead of paving over one.
	atlas._lane(Vector2i(-6,-3),Vector2i(-8,-3))
	atlas._lane(Vector2i(-8,-3),Vector2i(-8,-10))
	for y:int in [-9,-10,-15,-16,-21]:
		atlas._lane(Vector2i(-12,y),Vector2i(12,y))
	for x:int in [-12,-8,-3,3,8,12]:
		atlas._lane(Vector2i(x,-10),Vector2i(x,-21))
	for i in TRADERS.size():
		var door:=home(i)
		var shop:Array=TRADERS[i]
		atlas._poi("porch_"+str(i),"porch",door,0,shop[1],true)
		var house:Dictionary=atlas.anchors.back()
		house.art=["shop","home","town","tavern","shop","home","shop","tavern","home","town"][i]
		house.dye=0 if i==2 else posmod(atlas.seed_value+i*2,7)
		atlas._solids[door+COUNTER]=true
		atlas._lane(door+Vector2i.DOWN*2,door+Vector2i.DOWN*3)
		var id:="vendor_"+str(i)
		var vendor:={"id":id,"art":id,"kind":"npc","p":at_hour(i,480),"region":0,"name":shop[0]+" · "+shop[1]}
		atlas.vendors.append(vendor)
		atlas.anchors.append(vendor)
	for i in NEIGHBORS.size():
		var person:Array=NEIGHBORS[i]
		var door:=cottage(i)
		atlas._poi("cottage_"+str(i),"porch",door,0,person[0]+"’s cottage",true)
		var house:Dictionary=atlas.anchors.back()
		house.art="home"
		house.dye=posmod(atlas.seed_value+i*3,7)
		atlas._lane(door+Vector2i.DOWN*2,door+Vector2i.DOWN*3)
		var neighbor:={"id":"neighbor_"+str(i),"art":person[1],"kind":"npc","p":resident_at(i,480),"region":0,"name":person[0]}
		atlas.neighbors.append(neighbor)
		atlas.anchors.append(neighbor)
	for p:Vector2i in [Vector2i(-7,-6),Vector2i(-6,-8),Vector2i(-7,-12),Vector2i(2,-12),Vector2i(7,-12),
			Vector2i(-7,-18),Vector2i(-2,-18),Vector2i(7,-18),Vector2i(-11,-23),Vector2i(0,-23),Vector2i(11,-23)]:
		atlas._lamp(p)
	for x:int in [-12,0,12]:
		atlas._props[Vector2i(x,-25)]="tree"

static func cottage(i:int)->Vector2i:
	return Vector2i(NEIGHBORS[i][2],-24)

static func resident_at(i:int,minute:int,s:State=null)->Vector2i:
	var step:=cottage(i)+Vector2i.DOWN*2
	if Lives.wet(s):return step
	if s!=null:
		# A delivery frees this household to go home. Walk back from the
		# position at hand-off, including a mid-commute interception.
		var early:=1020 if i==0 and s.flags.get("lamp_fitted",0)==s.day else 1440
		if s.flags.get("errand_%d"%i,0)==s.day:
			early=mini(early,clampi(int(s.flags.get("return_%d"%i,1440)),0,1440))
		if minute>=early:
			var start:=resident_at(i,early)
			return Vector2i(start.x,maxi(step.y,start.y-(minute-early)))
	# Stagger departures, stop at the upper market, visit the kitchen
	# street at midday, and carry provisions home before closing.
	var t:=minute-i*13
	var distance:=clampi(t-390,0,6)+clampi(t-685,0,6)-clampi(t-1050,0,12)
	# Check the lane between visits, then come back to the same shop.
	if (t>=396 and t<685) or (t>=691 and t<1050):
		var phase:=posmod(t-(396 if t<685 else 691),45+i*2)
		var turn:=clampi(phase-12,0,2)-clampi(phase-23,0,2)
		distance-=mini(turn,(685 if t<685 else 1050)-t)
	return cottage(i)+Vector2i.DOWN*(2+distance)

static func at_hour(i:int,minute:int,life:=true,s:State=null)->Vector2i:
	var start:=home(i)+Vector2i(0,2)
	if life:
		if Lives.wet(s):return start
		if i==Lives.AVEN and minute>=Lives.OUT and minute<=Lives.BACK and Lives.forge_day(s):
			return Lives.forge_point(minute)
		# Walk between the till and the street, pausing on both sides.
		# Every leg stays one tile per minute, even at opening and closing.
		var t:=minute-360-i*2
		if t<=0 or minute>=1200:return start
		var cycle:=posmod(t,38+i)
		var outward:=clampi(cycle-7,0,3)-clampi(cycle-19,0,3)
		var pace:=mini(outward,1200-minute)
		return start+Vector2i((-1 if i%2 else 1) if pace>=2 else 0,mini(pace,1)+int(pace==3))
	if minute<360 or minute>=1200:return start
	var time:=posmod(minute+i*9,28)
	var step:=mini(mini(time,28-time),4)
	# A fixed strip per household keeps passing shoppers out of doors.
	return start+Vector2i((1 if i%2==0 else -1)*mini(step,2),maxi(step-2,0))

static func merchant(id:String)->int:
	if not (id.begins_with("vendor_") or id.begins_with("porch_")):return -1
	var suffix:=id.get_slice("_",1)
	var i:=int(suffix)
	return i if suffix==str(i) and i>=0 and i<TRADERS.size() and id.get_slice_count("_")==2 else -1

static func resident(id:String)->int:
	if not (id.begins_with("neighbor_") or id.begins_with("cottage_")):return -1
	var suffix:=id.get_slice("_",1)
	var i:=int(suffix)
	return i if suffix==str(i) and i>=0 and i<NEIGHBORS.size() and id.get_slice_count("_")==2 else -1

static func neighbor_role(i:int,minute:int,s:State=null)->String:
	if i==0 and s!=null and Lives.lamp_home(s) and resident_at(i,minute,s).y==-22:return "flowers" if minute<1080 and minute>=360 else "ledger"
	if minute<360 or minute>=1080:return "lamp"
	var row:=resident_at(i,minute,s).y
	if i==0 and s!=null and s.flags.get("lamp_fitted",0)==s.day and minute>=1020:return "lamp"
	if row==-22:return ["flowers","mending","polish","ledger"][i]
	if row in [-16,-17]:return ["ledger","flowers","watch","mending"][i]
	if row in [-10,-11]:return ["flowers","market","polish","mending"][i]
	return "market"

static func role(i:int,minute:int,s:State=null)->String:
	if i==Lives.AVEN and s!=null and Lives.walking(s):return "lamp"
	return TRADERS[i][9] if minute>=360 and minute<1200 else "lamp"

static func on_shift(s:State,stall:=-1)->bool:
	if stall==Lives.AVEN and Lives.walking(s):return false
	return s.minute>=360 and s.minute<1200

static func local(s:State,i:int)->bool:
	return i>=0 and i<TRADERS.size() and s.flags.get("northgate",false)==true and s.mode=="field" and s.region==0 and (s.near("vendor_"+str(i)) or s.near("porch_"+str(i)))

static func rule(s:State)->int:
	var v:Variant=s.flags.get("gate_rule",0)
	return v if v is int and v in [1,2] else 0

static func price(s:State,i:int)->int:
	var a:Array=TRADERS[i]
	var supplied:=int(s.flags.get("order_%d"%i,0)==s.day)
	var market:=posmod(s.seed_value+s.day+i,3)-1
	var change:=2 if rule(s)==1 else (-3 if rule(s)==2 and i in [0,3,4,6,8] else 0)
	var friend:=1 if int(s.social.get("bonds",{}).get("vendor_"+str(i),0))>=100 else 0
	return maxi(2,int(a[3])+market+change-supplied*2-friend)

static func receipt(s:State,i:int,action:String)->String:
	return "street:%d:%d:%s:%d"%[i,s.day,action,int(s.flags.get("shops_rev",0))]

static func stock(s:State,i:int)->int:
	return 3-clampi(int(s.flags.get("sales_%d"%i,0)),0,3) if s.flags.get("saleday_%d"%i,-1)==s.day else 3

static func _order(s:State,i:int)->Dictionary:
	var person:Array=NEIGHBORS[i]
	var choice:=posmod(s.day+i,2)
	var shop:int=person[3+choice]
	var item:String=TRADERS[shop][2]
	var pay:int=TRADERS[shop][3]+8
	return {"id":receipt(s,i,"deliver"),"item":item,"pay":pay,"source":TRADERS[shop][0],"story":person[5+choice]}

static func _near_neighbor(s:State,i:int)->bool:
	return i>=0 and i<NEIGHBORS.size() and s.mode=="field" and s.region==0 and s.flags.get("northgate_life",false)==true and s.near("neighbor_"+str(i))

static func _neighbor(s:State,i:int)->Dictionary:
	var person:Array=NEIGHBORS[i]
	var order:=_order(s,i)
	var rows:Array=[]
	var id:="neighbor_"+str(i)
	var t:String=order.story
	if not _near_neighbor(s,i):
		var y:=resident_at(i,s.minute,s).y
		t="Find %s on %s."%[person[0],"Market Street" if y>=-13 else "Foundry Row" if y>=-19 else "Lantern Walk"]
	else:
		var done:bool=s.flags.get("errand_%d"%i,0)==s.day
		if done:
			t=Lives.THANKS[i][posmod(s.day+i,2)]
		else:
			t+="\n%s sells %s. I’ll pay %dg for one."%[order.source,order.item,order.pay]
			rows.append(s.row(order.id,"Deliver "+order.item,"You carry %d   ·   Earn %dg"%[s.count(order.item),order.pay],order.item))
			if not Lives.greeted(s,id):
				rows.append(s.row(receipt(s,i,"visit"),"Greet "+person[0],Lives.STORIES[id][0]+"   ·   +20 friendship"))
		var memory:=Lives.mina_line(s) if i==0 else ""
		if memory!="":t=memory+"\n"+t
		elif Lives.greeted(s,id):t=Lives.story(s,id)+"\n"+t
		elif Lives.wet(s):t="I’m keeping dry here on the step.\n"+t
		elif rule(s)==1:t+="\nThat gate toll eats into a week’s wages."
		elif rule(s)==2:t+="\nThe kitchens are feeding twice as many of us now."
	rows.append(s.row("close","Leave"))
	return {"title":person[0]+"  ·  Lantern Walk","body":t,"rows":rows}

func panel(s:State,page:String)->Dictionary:
	var n:=resident(page)
	if n>=0 and s.flags.get("northgate_life",false)==true and (_near_neighbor(s,n) or s.near("cottage_"+str(n))):
		return _neighbor(s,n)
	var i:=merchant(page)
	if not local(s,i):
		var guide:="Follow the lane north between the farmhouse and the hall. Find Ivo at the blue watch house."
		if s.flags.get("northgate_life",false)==true:
			guide="Take the lane east of the hall. Ivo keeps watch on Market Street. Cross Foundry Row to find the cottages on Lantern Walk. Neighbors pay for deliveries.\n"+HOURS
		return {"title":"Northgate","body":guide,"rows":[s.row("close","Return")]}
	var a:Array=TRADERS[i]
	var t:String=a[7]
	var rows:Array=[]
	var id:="vendor_"+str(i)
	var nearby:=s.near(id)
	var life:bool=s.flags.get("northgate_life",false)==true
	if life and i==Lives.AVEN and Lives.walking(s):
		if not nearby:
			return {"title":"Lantern works","body":"Gone to Garrett’s forge. Back at 09:35.\nAven","rows":[s.row("close","Leave")]}
		t=Lives.lamp_visit(s)
		if Lives.at_forge(s) and not s.flags.has("lamp_fitted"):
			rows.append(s.row(receipt(s,i,"steady"),"Hold the lid for Aven","Help Garrett mend Mina’s lamp","ore"))
	elif life and Lives.wet(s):
		t="I’ve pulled everything under the eaves. Come in out of the rain."
	elif life and i==Lives.AVEN and Lives.forge_day(s) and s.minute<=Lives.OUT:
		t="I leave for Garrett’s forge at 08:05. Walk with me?"
	var done:bool=s.flags.get("order_%d"%i,0)==s.day
	if not done:
		if i==4 and s.flags.has("tankard_wood"):t="Word is you’ve helped keep Harold’s fire going. Save a little timber for my nets."
		elif i==0 and s.story.has("gate_memory"):t="Marcus told me how you led the little ones out. I owe you a harvest."
	if life and nearby:
		if Lives.greeted(s,id):
			t=Lives.story(s,id)+"\n"+t
		else:
			rows.append(s.row(receipt(s,i,"greet"),"Greet "+a[0],Lives.STORIES[id][0]+"   ·   +20 friendship"))
		if int(s.social.bonds.get(id,0))>=100:t+="\nFriends pay 1g less."
	if done:t+="\nYour delivery took two gold off the price."
	if i==2:
		t+="\n"+POLICY[rule(s)]+". "+("Vote again after a week." if rule(s)==0 else "The watch collects two gold per sale. Delivery pay rises by four." if rule(s)==1 else "Food and herbs cost three less. No toll.")
		if int(s.flags.get("gate_vote", -7))+7<=s.day:
			rows.append(s.row(receipt(s,i,"watch"),"Fund the watch","Sales +2g   ·   Work pays +4g","shield"))
			rows.append(s.row(receipt(s,i,"kitchen"),"Fund the kitchens","Food and herbs −3g   ·   No toll","stew"))
	if on_shift(s,i):
		var left:=stock(s,i)
		if left>0:
			rows.append(s.row(receipt(s,i,"buy"),"Buy "+str(a[2]).capitalize()," %dg   ·   %d left   ·   You have %dg"%[price(s,i),left,s.gold],a[2]))
		else:t+="\nSold out until tomorrow."
		if not done:
			rows.append(s.row(receipt(s,i,"work"),"Supply %d %s"%[a[5],a[4]],"Earn %dg   ·   You carry %d"%[a[6]+(4 if rule(s)==1 else 0),s.count(a[4])],a[4]))
	else:t+="\n"+HOURS
	rows.append(s.row("close","Leave"))
	return {"title":a[0]+"  ·  "+a[1],"body":t,"rows":rows}

func act(s:State,id:String)->String:
	if id.get_slice_count(":")!=5:return ""
	var i:=int(id.get_slice(":",1))
	if id.get_slice(":",3)=="visit":
		if not _near_neighbor(s,i):return ""
		var person:="neighbor_"+str(i)
		if not _neighbor(s,i).rows.any(func(r:Dictionary)->bool:return r.id==id):return ""
		Lives.greet(s,person)
		s.flags.shops_rev=int(s.flags.get("shops_rev",0))+1
		return "page:"+person
	if id.get_slice(":",3)=="deliver":
		if not _near_neighbor(s,i) or s.flags.get("errand_%d"%i,0)==s.day:return ""
		var order:=_order(s,i)
		if order.id!=id:return ""
		if not s.trade({order.item:1},{},order.pay):
			s.notify("Try %s for %s."%[order.source,order.item])
			return "close"
		s.flags["errand_%d"%i]=s.day
		s.flags["return_%d"%i]=s.minute
		# The handoff itself is an introduction. A successful delivery must
		# neither cost the greeting credit nor award it twice.
		var person:="neighbor_"+str(i)
		if not Lives.greeted(s,person):Lives.greet(s,person)
		Lives.bond(s,person,25)
		Lives.bond(s,"vendor_"+str(NEIGHBORS[i][3+posmod(s.day+i,2)]),10)
		s.flags.shops_rev=int(s.flags.get("shops_rev",0))+1
		s.sound("pick")
		s.notify("%s takes the %s. +%dg"%[NEIGHBORS[i][0],order.item,order.pay])
		return "close"
	if not local(s,i):return ""
	var current:=panel(s,"vendor_"+str(i))
	if not current.rows.any(func(r:Dictionary)->bool:return r.id==id):return ""
	var a:Array=TRADERS[i]
	var action:=id.get_slice(":",3)
	match action:
		"greet","steady":
			if action=="greet":
				Lives.greet(s,"vendor_"+str(i))
			else:
				s.flags.lamp_fitted=s.day
				Lives.bond(s,"vendor_5",30)
				Lives.bond(s,"neighbor_0",20)
				Lives.bond(s,"garrett",10)
				s.sound("quest")
				s.notify("The seam rings true. Mina takes the lamp home at 17:00.")
			s.flags.shops_rev=int(s.flags.get("shops_rev",0))+1
			return "page:vendor_"+str(i)
		"watch","kitchen":
			s.flags.gate_rule=1 if action=="watch" else 2
			s.flags.gate_vote=s.day
			s.notify("Ivo posts the new rule at every door. "+POLICY[rule(s)]+".")
		"buy":
			var cost:=price(s,i)
			if s.gold<cost or not s.trade({},{a[2]:1},-cost):
				s.notify("Check your gold and make room in the pack.")
				return "close"
			var today:="saleday_%d"%i
			var units:="sales_%d"%i
			s.flags[units]=int(s.flags.get(units,0))+1 if s.flags.get(today,-1)==s.day else 1
			s.flags[today]=s.day
			s.notify("+1 %s   ·   −%dg"%[a[2],cost])
		"work":
			var pay:int=a[6]+(4 if rule(s)==1 else 0)
			if not s.trade({a[4]:a[5]}, {},pay):
				s.notify("Bring %d %s to %s."%[a[5],a[4],a[0]])
				return "close"
			s.flags["order_%d"%i]=s.day
			if s.flags.get("northgate_life",false)==true:Lives.bond(s,"vendor_"+str(i),15)
			s.notify("%s pays %dg. Shop price −2g today."%[a[0],pay])
		_:return ""
	s.flags.shops_rev=int(s.flags.get("shops_rev",0))+1
	s.sound("pick")
	return "close"
