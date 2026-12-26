extends RefCounted
## Deposits keep their original deadlines, even if the same grade arrived
## in several batches. Older cold lots predate the explicit cold-credit flag.
const State = preload("res://core/state.gd")
const Stock = preload("res://craft/stock.gd")
const Food = preload("res://craft/perishables.gd")
const PRODUCE := Food.PRODUCE
const PLACES := {"shelf":"Open shelf","cold":"Icebox"}
const SLOTS := 3
const LIMIT := 12

static func available(s: State) -> bool:
	return s!=null and s.hp>0 and s.mode=="room" and s.place=="home" and s.near("chest")

static func edible(id: String) -> bool:
	return Food.edible(id)

static func data(s: State) -> Dictionary:
	var raw: Variant = s.flags.get("pantry",{"serial":1,"lots":[]})
	if raw is not Dictionary or raw.get("serial") is not int or raw.serial<1 or raw.serial>2147483646:
		return {}
	if raw.get("lots") is not Array or raw.lots.size()>SLOTS*2: return {}
	var counts := {"shelf":0,"cold":0}
	for item: Variant in raw.lots:
		if item is not Dictionary or item.get("id") is not String or not edible(item.id): return {}
		if item.get("where") is not String or not PLACES.has(item.where): return {}
		counts[item.where]+=1
		if counts[item.where]>SLOTS: return {}
		if item.get("n") is not int or item.n<1 or item.n>LIMIT: return {}
		if item.get("cold",false) is not bool: return {}
		var life := Food.shelf_life(item.id) + (Food.COLD if item.get("cold",false) or item.where=="cold" else 0)
		if item.get("until") is not int or item.until<0 or item.until>s.day+life: return {}
		if item.get("warned") is not bool or item.get("spoiled") is not bool: return {}
	return raw

static func serial(s: State) -> int:
	return int(data(s).get("serial",0))

static func spoiled(s: State,lot: Dictionary) -> bool:
	return lot.spoiled or (lot.until>0 and s.day>=lot.until)

static func _count(store: Dictionary, area: String) -> int:
	var n := 0
	for lot: Dictionary in store.lots:
		if lot.where==area: n+=1
	return n

static func _freshness(s: State,lot: Dictionary) -> String:
	if spoiled(s,lot): return "Spoiled"
	if lot.until==0: return "Sealed"
	var nights: int = lot.until-s.day
	return "Last day" if nights==1 else "%d nights left"%nights

static func _bill(s: State,store: Dictionary) -> Dictionary:
	var bill := {}
	for lot: Dictionary in store.lots:
		if not spoiled(s,lot):
			bill[lot.id] = int(bill.get(lot.id,0))+int(lot.n)
	return bill

static func _deposit(s: State, area: String, id: String, n: int) -> Array:
	var portions: Array=Food.receipt(s.day,s.flags,{id:n})[id]
	for part: Dictionary in portions:
		if area=="cold" and not part.cold and part.until>0:
			part.cold=true
			part.until+=Food.COLD
		part.where=area
		part.id=id
		part.spoiled=false
		part.warned=false
	return portions

func day(s: State) -> void:
	if s.craft.get("last_day",-1)!=s.day: Food.day(s)
	if not s.flags.has("pantry"): return
	var store := data(s)
	if store.is_empty(): return
	var expiring := 0
	var lost := 0
	for lot: Dictionary in store.lots:
		if lot.spoiled or lot.until==0: continue
		if s.day>=lot.until:
			lot.spoiled = true
			lost+=lot.n
		elif s.day+1==lot.until and not lot.warned:
			lot.warned = true
			expiring+=lot.n
	if expiring:
		s.notify("Larder  ·  %d at risk tonight. Eat or seal with herbs."%expiring)
	if lost:
		s.notify("Larder  ·  %d spoiled. Compost each batch for a seed."%lost)
	if expiring or lost: store.serial+=1

func panel(s: State,page: String) -> Dictionary:
	if not available(s):
		return {"title":"Kitchen larder","body":"Stand by the cedar chest at home.","rows":[s.row("back","Return")]}
	var store := data(s)
	if store.is_empty():
		return {"title":"Kitchen larder","body":"The larder record is damaged. No changes made.","rows":[s.row("back","Return")]}
	var parts := page.split(":")
	var rows: Array[Dictionary] = []
	var title := "Kitchen larder"
	var body := "Food ages in your pack too. Use the icebox once for five extra nights."
	var stamp := "%d:%d"%[store.serial,s.day]
	if parts.size()==2 and parts[0]=="put" and PLACES.has(parts[1]):
		var area := parts[1]
		title = PLACES[area]
		body = "Stored food keeps its date. Undated food starts today. Seal a batch with one herb."
		for id: String in s.bag:
			if not edible(id): continue
			var count := mini(LIMIT,s.count(id))
			if count<=0: continue
			for quantity: int in ([1,count] if count>1 else [1]):
				var portions := _deposit(s,area,id,quantity)
				if _count(store,area)+portions.size()>SLOTS: continue
				var detail := _freshness(s,portions[0]) if portions.size()==1 else "%d separate batches"%portions.size()
				rows.append(s.row("put:%s:%s:%d:%s"%[area,id,quantity,stamp],"Store %d %s"%[quantity,Stock.title(id)],detail,Stock.base(id)))
		if rows.is_empty(): body = "Bring a harvest, a dish or a drink."
	elif parts.size()==4 and parts[0]=="lot" and parts[1].is_valid_int() and parts[2]+":"+parts[3]==stamp and int(parts[1])>=0 and int(parts[1])<store.lots.size():
		var index := int(parts[1])
		var lot: Dictionary = store.lots[index]
		var token := ":%d:%s"%[index,stamp]
		title = "%d %s"%[lot.n,Stock.title(lot.id)]
		body = "%s  ·  %s"%[PLACES[lot.where],_freshness(s,lot)]
		if spoiled(s,lot):
			rows.append(s.row("compost"+token,"Compost batch","Recover one seed.","seed"))
		else:
			rows.append(s.row("take"+token,"Take one","Keep its storage date.",Stock.base(lot.id)))
			if lot.n>1: rows.append(s.row("all"+token,"Take all %d"%lot.n,"Keep the original grade.","bag"))
			if lot.until>0:
				rows.append(s.row("seal"+token,"Seal this batch","One herb  ·  Keeps indefinitely.","herb"))
				if lot.where=="shelf" and not lot.get("cold",false) and _count(store,"cold")<SLOTS:
					rows.append(s.row("chill"+token,"Move to icebox","Adds five nights.","crystal"))
	else:
		for area: String in PLACES:
			var count := _count(store,area)
			if count<SLOTS:
				rows.append(s.row("page:put:"+area,PLACES[area]+"  ·  %d/%d"%[count,SLOTS],("Adds five nights once." if area=="cold" else "Herbs keep seven nights. Other food keeps three."),"crystal" if area=="cold" else "carrot"))
		if store.lots.size()>1 and not _bill(s,store).is_empty():
			rows.append(s.row("restock:all:"+stamp,"Pack all fresh food","Includes sealed batches. Leaves compost.","bag"))
		for i: int in store.lots.size():
			var lot: Dictionary = store.lots[i]
			rows.append(s.row("page:lot:%d:%s"%[i,stamp],"%d %s"%[lot.n,Stock.title(lot.id)],"%s  ·  %s"%[PLACES[lot.where],_freshness(s,lot)],Stock.base(lot.id)))
	rows.append(s.row("back","Return"))
	return {"title":title,"body":body,"rows":rows,"beside_world":true}

func act(s: State,id: String) -> String:
	if not available(s): return "back"
	# Only accept commands offered by the current panel, including its date.
	var parts := id.split(":")
	if parts.size() not in [4,6]: return ""
	var cmd := parts[0]
	if (cmd=="put")!=(parts.size()==6): return ""
	var store := data(s)
	if store.is_empty() or str(store.serial)!=parts[-2] or str(s.day)!=parts[-1]: return ""
	if cmd=="restock":
		if parts[1]!="all" or store.lots.size()<2: return ""
		var bill := _bill(s,store)
		if bill.is_empty(): return ""
		var packed := {}
		for lot: Dictionary in store.lots:
			if not spoiled(s,lot): Food.credit(packed,{lot.id:[lot]})
		if not Stock.trade(s,{},bill,0,packed.food_lots):
			s.notify("Not enough pack space. Try one batch.")
			return ""
		for i: int in range(store.lots.size()-1,-1,-1):
			if not spoiled(s,store.lots[i]): store.lots.remove_at(i)
		s.notify("Fresh food packed.")
	elif cmd=="put":
		var area := parts[1]
		var name := parts[2]
		if not PLACES.has(area) or not edible(name) or _count(store,area)>=SLOTS: return ""
		var n := int(parts[3])
		if n<1 or str(n)!=parts[3] or n not in [1,mini(s.count(name),LIMIT)]: return ""
		if n>s.count(name): return ""
		var portions := _deposit(s,area,name,n)
		if _count(store,area)+portions.size()>SLOTS:
			s.notify("These portions need separate slots. Store one or make space.")
			return ""
		if not s.trade({name:n},{}): return ""
		store.lots.append_array(portions)
		s.notify("Stored %d %s  ·  %s"%[n,Stock.title(name),_freshness(s,portions[0])])
	else:
		var i := int(parts[1])
		if str(i)!=parts[1] or i<0 or i>=store.lots.size(): return ""
		var lot: Dictionary = store.lots[i]
		if spoiled(s,lot)!=(cmd=="compost"): return ""
		match cmd:
			"seal":
				if lot.until==0: return ""
				if not s.trade({"herb":1},{}):
					s.notify("Bring one herb to seal the batch.")
					return ""
				lot.until=0
				s.notify("Sealed. This batch will keep.")
			"chill":
				if lot.where!="shelf" or lot.until==0 or lot.get("cold",false) or _count(store,"cold")>=SLOTS: return ""
				lot.where="cold"
				lot.cold=true
				lot.until+=Food.COLD
				lot.warned=false
				s.notify("Chilled. Five more nights.")
			"take","all","compost":
				var n: int = lot.n if cmd=="all" else 1
				var item: String = "seed" if cmd=="compost" else lot.id
				var receipt := {} if cmd=="compost" else {item:[Food.portion(lot,n)]}
				if not Stock.trade(s,{},{item:n},0,receipt):
					s.notify("Make space in your pack first.")
					return ""
				lot.n-=n
				if lot.n==0 or cmd=="compost": store.lots.remove_at(i)
				s.notify("In your pack  ·  %d %s"%[n,Stock.title(item)])
			_: return ""
	store.serial+=1
	s.flags.pantry = store
	s.sound("loot")
	return "page:store"
