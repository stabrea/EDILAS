extends RefCounted
## The named groves belong to Haven. The forest beyond the farms must never
## fill a record with coordinates or give villagers news from another realm.
const State = preload("res://core/state.gd")
const Orchard = preload("res://journey/orchard.gd")
const Space = preload("res://combat/space.gd")
const Witness = preload("res://community/grove_witness.gd")
const Firewood = preload("res://community/firewood.gd")
const KEY := "haven_roots_v1"
const GROVE := Orchard.FARM + Orchard.POND + [Vector2i(-9,4)]

static func read(s: State) -> Dictionary:
	var raw: Variant = s.flags.get(KEY)
	if raw is not Dictionary or raw.get("given") is not bool or raw.get("last") not in GROVE:
		return {}
	for name: String in ["cuts","shoots"]:
		var records: Variant = raw.get(name)
		if records is not Dictionary or records.size()>GROVE.size():return {}
		for p: Variant in records:
			if p is not Vector2i or p not in GROVE or records[p] is not int or records[p]<1 or records[p]>s.day:
				return {}
	if not raw.cuts.has(raw.last):return {}
	for p: Vector2i in raw.shoots:
		if not raw.cuts.has(p) or raw.shoots[p]<raw.cuts[p]:return {}
	return raw

static func cut(s: State, p: Vector2i) -> void:
	if s.mode!="field" or s.region!=0 or p not in GROVE:return
	var r:=read(s)
	if r.is_empty():
		r={"cuts":{},"shoots":{},"given":false}
		s.flags[KEY]=r
	r.last=p
	# An order placed earlier today cannot have used the wood just felled.
	r.earlier_load=Firewood.ticket(s).get("start",-1)
	r.cuts[p]=s.day
	r.shoots.erase(p)
	if r.get("eyes") is Dictionary:r.eyes.erase(p)
	Witness.contact(s,r,p)

static func _open(s: State,r: Dictionary,p: Vector2i) -> bool:
	# The last natural day needs no seed. A delayed dawn underneath the
	# pilgrim remains the responsibility of Nodes.dawn.
	return r.cuts.has(p) and not r.shoots.has(p) and int(s.depleted.get(p,0))>s.day+1

static func can_tend(s: State,p: Vector2i) -> bool:
	if s.mode!="field" or s.region!=0 or p not in GROVE or s.hp<=0 or s.has_meta(&"timber_action"):
		return false
	if s.pos.distance_squared_to(Vector2(p))>4.41 or s.blocks.has(p):return false
	var r:=read(s)
	return not r.is_empty() and _open(s,r,p) and s.tile(p).get("object","")=="tree" and Space.visible(s,s.pos,Vector2(p))

static func route(s: State,p: Vector2i) -> String:
	if not can_tend(s,p):return ""
	return "go:social:coppice:%d:%d:%d"%[p.x,p.y,s.day]

static func panel(s: State,parts: PackedStringArray) -> Dictionary:
	if parts.size()!=4 or not parts[1].is_valid_int() or not parts[2].is_valid_int():return {}
	var p:=Vector2i(int(parts[1]),int(parts[2]))
	if route(s,p)!="go:social:"+":".join(parts):return {}
	var rows: Array = []
	var body:="The roots are still green. Left alone, the tree returns on day %d." % s.depleted[p]
	if s.count("seed")>0:
		rows.append(s.row("coppice:plant:%d:%d:%d"%[p.x,p.y,s.day],"Tend the roots","1 seed   ·   New growth next dawn","seed"))
	elif not read(s).given:
		body+=" Lily keeps a spare seed near the joiner’s bench."
	else:
		body+=" Martha sells seeds at the shop."
	rows.append(s.row("close","Let it grow wild"))
	return {"title":"A living stump","body":body,"rows":rows}

static func _need(s: State,r: Dictionary) -> Vector2i:
	if r.given:return Vector2i.MAX
	if _open(s,r,r.last):return r.last
	var best:=Vector2i.MAX
	for p: Vector2i in r.cuts:
		if _open(s,r,p) and (best==Vector2i.MAX or r.cuts[p]>r.cuts[best]):best=p
	return best

static func _seed(s: State) -> String:
	if s.mode!="field" or s.region!=0 or s.hp<=0 or not s.near("lily"):return ""
	var r:=read(s)
	return "coppice:seed:%d"%s.day if r and _need(s,r)!=Vector2i.MAX else ""

static func _where(p: Vector2i) -> String:
	if p.y<0:return "north of the green"
	return "by the pond" if p.x>0 else "by the farm"

static func _news(s: State,r: Dictionary,id: String) -> Dictionary:
	if id not in ["silas","lily"] or s.hp<=0 or s.mode!="field" or s.region!=0 or not s.near(id):return {}
	# Offer a single concrete story. A stale choice must not describe a
	# different tree after planting, a night away or another cut.
	var best: Dictionary={}
	for p: Vector2i in r.cuts:
		if s.day>r.cuts[p]+3 or s.blocks.has(p):continue
		if id=="silas" and (p.x<=0 or p.y<=0):continue
		var note:=Witness.known(s,r,p,id)
		var what:=Witness.stage(s,r,p)
		if (what=="tree" and not note) or note.get("stage")==what:continue
		if best.is_empty() or p==r.last or r.cuts[p]>r.cuts[best.p]:
			best={"p":p,"stage":what,"action":"coppice:tell:%s:%d:%d:%d:%s:%d"%[id,p.x,p.y,r.cuts[p],what,s.day]}
	return best

static func add_topic(s: State,id: String,rows: Array) -> void:
	if id not in ["silas","lily"]:return
	var r:=read(s)
	if not r:return
	var offer:=_seed(s) if id=="lily" else ""
	if offer:
		var p:=_need(s,r)
		rows.push_front(s.row(offer,"Ask Lily for a seed","For the stump %s. New growth next dawn."%_where(p),"seed"))
		return
	var news:=_news(s,r,id)
	if news:
		var noun:String={"cut":"stump","shoot":"new shoot","tree":"returning tree"}[news.stage]
		rows.append(s.row(news.action,"Mention the "+noun,"The tree %s."%_where(news.p),"seed"))

static func act(s: State,action: String) -> String:
	var parts:=action.split(":")
	var r:=read(s)
	if r.is_empty():return ""
	if parts.size()==8 and parts[1]=="tell":
		var id:=parts[2]
		var news:=_news(s,r,id)
		if not news or news.action!=action or (id=="lily" and _seed(s)):return ""
		Witness.remember(s,r,news.p,id,"told")
		s.notify(_reply(s,id,news.p,Witness.known(s,r,news.p,id)))
		s.sound("talk")
		return "close"
	if parts.size()==3 and action==_seed(s):
		if s.trade({},{"seed":1}):
			Witness.remember(s,r,_need(s,r),"lily","told")
			r.given=true
			s.sound("pick")
			s.notify("Lily presses a seed into your palm. “Tuck it by the roots.”")
		else:
			s.notify("Your pack is full. Lily keeps the seed for you.")
		return "close"
	if parts.size()!=5 or parts[1]!="plant":return ""
	var p:=Vector2i(int(parts[2]),int(parts[3]))
	if action!="coppice:plant:%d:%d:%d"%[p.x,p.y,s.day] or not can_tend(s,p):return ""
	if not s.trade({"seed":1},{}):return ""
	s.depleted[p]=s.day+1
	r.shoots[p]=s.day
	Witness.contact(s,r,p)
	s.facing=s.pos.direction_to(Vector2(p)) if s.pos!=Vector2(p) else s.facing
	s.sound("pick")
	s.notify("A green shoot. Leave the roots room overnight.")
	return "close"

static func line(s: State,id: String) -> String:
	if id not in Witness.PEOPLE and id!="harold":return ""
	if not s.near(id) and not Witness.Party.travelling(s,id):return ""
	if id=="harold":
		if s.mode!="room" or s.place!="tavern":return ""
	elif s.mode!="field" or s.region!=0:return ""
	var r:=read(s)
	if r.is_empty():return ""
	var last: Vector2i=r.last
	var cut_day: int=r.cuts[last]
	var delivery:=Firewood.ticket(s)
	if delivery and delivery.day>=cut_day and delivery.start!=r.get("earlier_load",-1) and Firewood.warm(s):
		if id=="harold":
			return "See the steam on the windows? Rowan’s logs got us through the supper rush." if delivery.taken else "Rowan came in covered in bark. There’s a bowl by the slate with your name on it."
		if id=="garrett":
			return "Rowan turned down my offer for those logs. Said he’d promised Harold a hot kitchen."
	var story:=Witness.latest(s,r,id)
	if story:return _reply(s,id,story.p,story.note)
	# A player may ask for help without the recipient knowing what happened.
	if id=="lily" and _seed(s):
		return "Your gran kept a seed in her apron. Need one for the road?"
	if id=="garrett" and s.day==cut_day:
		if delivery and delivery.day==cut_day:
			return "Rowan’s got a full load. Keep the straight pieces for your own roof."
		return "Have wood to spare? Rowan needs two pieces for the Tankard."
	return ""

static func _reply(s: State,id: String,p: Vector2i,note: Dictionary) -> String:
	var place:=_where(p)
	var direct:bool=note.via=="seen"
	var heard:bool=note.via=="told"
	if note.stage=="tree":
		if id=="silas":return "Shade again, you say? I’ll try that bank at dawn." if heard else "I can see the shade on the water again."
		return "New branches, you say? Time to pull the stake." if heard else "Those branches can stand without a stake now."
	if note.stage=="shoot":
		var tie:="I saw you tend the roots %s."%place if direct else ("You planted a seed %s, you said?"%place if heard else "I spotted a shoot %s."%place)
		if id=="silas":return tie+" A little shade for the fry."
		if id=="lily":return tie+" A loose tie on the stake lets it bend."
		return tie+" Give it room to grow."
	var first:="I saw you cut down the tree %s."%place if direct else ("You told me about the stump %s."%place if heard else "I spotted a stump %s."%place)
	if id=="silas":return first+" The fry need that shade."
	if id=="lily":
		if s.day>note.date:return first+" Would a stake help?"
		if Orchard.bears(s.seed_value,p,0):return first+" I used to leave the lowest apple for the children."
		return first+" Tuck a seed beside the roots."
	if id=="garrett":return first+" Rowan takes firewood for the Tankard."
	if id=="thomas":return first+" Leave a clear path for the carts."
	if id=="rosalind":return first+" I’ll miss reading under those branches."
	if id=="eldric":return first+" The roots remember the shape of the tree."
	if id=="martha":return first+" I keep seeds behind the counter."
	if id=="marcus":return first+" Watch for splinters on the road."
	return first+" Pull any splinters out before you bandage a hand."
