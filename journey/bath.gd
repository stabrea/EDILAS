extends RefCounted
## A bucket, a rain gutter and two measures of storage. Rewards share the
## blue bowl's daily limit. Animation never controls inventory or recovery.
const State = preload("res://core/state.gd")
const Water = preload("res://journey/waterworks.gd")
const STORE := "cedar_bath_v1"
const ACTION := &"cedar_bath_animation"
const CAPACITY := 2
const MAX_LADLES := CAPACITY * Water.CAPACITY
const BIN := 6
const SECONDS := 2.4
const TEXTILES := ["Lake blue","Pomegranate","Golden reed"]
const WET := ["drizzle","storm","rain"]

static func read(s: State) -> Dictionary:
	var x: Variant = s.flags.get(STORE,null)
	if x is Dictionary:
		var ok := true
		for key: String in ["rev","tank","rain","linen","herbs"]:
			if typeof(x.get(key))!=TYPE_INT or x[key]<0: ok = false
		if ok and x.rev<2147483647 and x.tank<=CAPACITY and x.rain<=s.day and x.linen<TEXTILES.size() and x.herbs<=BIN:
			# Old tanks contain whole pails. A partial fill is extra, never a
			# replacement for the valid whole measures or stored linen and herbs.
			var remainder:Variant=x.get("remainder",0)
			if remainder is not int or remainder<0 or remainder>=Water.CAPACITY or (x.tank==CAPACITY and remainder>0):
				var whole:Dictionary=x.duplicate()
				whole.erase("remainder")
				return whole
			return x
	return {"rev":0,"tank":0,"rain":0,"linen":0,"herbs":0}

static func volume(d:Dictionary)->int:
	return int(d.tank)*Water.CAPACITY + int(d.get("remainder",0))

static func _here(s: State) -> bool:
	return s!=null and s.mode=="room" and s.place=="bathhouse" and s.hp>0.0

static func effect(s: State) -> Dictionary:
	if not _here(s) or not s.has_meta(ACTION): return {}
	var event: Dictionary = s.get_meta(ACTION)
	var age: float = s.elapsed-event.at
	if age<0.0 or age>=SECONDS or s.pos.distance_squared_to(event.p)>.015:
		s.remove_meta(ACTION)
		return {}
	return {"name":event.name,"phase":age/SECONDS,"transfer":event.get("transfer",Water.CAPACITY)}

static func bathing(s: State) -> bool:
	return effect(s).get("name","")=="shower"

func panel(s: State,page: String) -> Dictionary:
	var rows: Array[Dictionary] = []
	if not _here(s) or page not in ["cold_cistern","shower","linen_cupboard"] or not s.near(page):
		return {"title":"The washroom","body":"Move closer.","rows":[s.row("close","Return")]}
	var d := read(s)
	var title := "Cold cistern"
	var free:=MAX_LADLES-volume(d)
	var body := "Water   %d / %d ladlefuls"%[volume(d),MAX_LADLES]
	var rev := ":%d"%d.rev
	match page:
		"cold_cistern":
			if d.tank==CAPACITY:
				body += "   ·   Full"
			else:
				if Water.stage(s)==Water.CARRY:
					if Water.amount(s)<=free:
						rows.append(s.row("bath:bucket"+rev,"Pour in the bucket","%d ladlefuls from Haven’s well"%Water.amount(s),"waystone"))
					else:
						body += "\nUse the shower to make room for your pail."
				if s.weather in WET and d.rain!=s.day:
					rows.append(s.row("bath:rain"+rev,"Open the rain gutter","Once today   ·   +%d ladlefuls"%mini(free,Water.CAPACITY),"day"))
				if rows.is_empty() and Water.stage(s)!=Water.CARRY:
					body += "\nDraw a bucket at Haven’s well or collect rain on a wet day."
					if Water.stage(s)==Water.BASIN: body += " The last bucket is in the blue bowl."
		"shower":
			title = "Cedar shower"
			if d.tank>0:
				var bonus := "+8 health and +16 stamina" if Water._record(s).day<s.day else "Already refreshed today"
				rows.append(s.row("bath:shower"+rev,"Draw the curtain","8 ladlefuls   ·   "+bonus,"heart"))
			else:
				var needed:=Water.CAPACITY-volume(d)
				body += "\nAdd %d %s at the blue pipe."%[needed,"ladleful" if needed==1 else "ladlefuls"]
		"linen_cupboard":
			title="Linen cupboard"
			body="Towels   ·   %s     Herbs   %d / %d"%[TEXTILES[d.linen],d.herbs,BIN]
			rows.append(s.row("bath:linen"+rev,"Change the towels",TEXTILES[(d.linen+1)%TEXTILES.size()],"bed"))
			if s.count("herb")>0 and d.herbs<BIN:
				rows.append(s.row("bath:store"+rev,"Store one herb","From your pack","herb"))
			if d.herbs>0:
				rows.append(s.row("bath:take"+rev,"Take one herb","From the linen bin","herb"))
	rows.append(s.row("close","Return"))
	return {"title":title,"body":body,"rows":rows}

func act(s: State,id: String) -> String:
	if not _here(s) or bathing(s): return ""
	var d := read(s).duplicate()
	var op := id.get_slice(":",1)
	if id!="bath:%s:%d"%[op,d.rev]: return ""
	var pail := Water._record(s)
	var transfer:=0
	match op:
		"bucket","rain":
			if not s.near("cold_cistern") or d.tank>=CAPACITY: return ""
			if op=="rain":
				if s.weather not in WET or d.rain==s.day: return ""
				transfer=mini(Water.CAPACITY,MAX_LADLES-volume(d))
				d.rain=s.day
			else:
				if pail.step!=Water.CARRY: return ""
				transfer=Water.amount(s)
				if transfer>MAX_LADLES-volume(d):return ""
				s.flags[Water.LEDGER]={"step":Water.EMPTY,"day":pail.day,"rev":pail.rev+1,"ladles":0}
			var total:=volume(d)+transfer
			d.tank=floori(float(total)/Water.CAPACITY)
			d.remainder=total%Water.CAPACITY
			s.notify("Cistern   ·   %d / %d ladlefuls"%[total,MAX_LADLES])
		"shower":
			if not s.near("shower") or d.tank<=0: return ""
			transfer=Water.CAPACITY
			d.tank-=1
			if pail.day<s.day:
				s.hp = minf(s.max_hp,s.hp+Water.HEALTH)
				s.stamina = minf(s.max_stamina,s.stamina+Water.ENERGY)
				# Only the recovery stamp is shared. A shower cannot refill
				# the carried bucket, the blue bowl or grant another sip.
				var refreshed:=pail.duplicate()
				refreshed.day=s.day
				refreshed.rev+=1
				s.flags[Water.LEDGER]=refreshed
				s.notify("Refreshed for today.")
			else: s.notify("Warm water. Clean linen.")
		"linen","store","take":
			if not s.near("linen_cupboard"): return ""
			if op=="linen":
				d.linen=(d.linen+1)%TEXTILES.size()
				s.notify("Fresh towels   ·   "+TEXTILES[d.linen])
			elif op=="store":
				if d.herbs>=BIN or not s.trade({"herb":1},{}): return ""
				d.herbs+=1
			else:
				if d.herbs<1 or not s.trade({},{"herb":1}): return ""
				d.herbs-=1
		_: return ""
	d.rev+=1
	s.flags[STORE]=d
	s.set_meta(ACTION,{"name":op,"at":s.elapsed,"p":s.pos,"transfer":transfer})
	s.sound("loot" if op in ["linen","store","take"] else "pour")
	return "close"
