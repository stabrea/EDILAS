extends RefCounted

## Owners keep quantities in their normal inventory. This sparse ledger only
## describes the dated part of each stack, under the exact graded item ID.
## Opening provisions and old stock start their clock on the first transfer.
const State = preload("res://core/state.gd")
const Book = preload("res://craft/book.gd")
const PRODUCE := ["carrot","apple","berry","herb","fish","egg","meat"]
const SHELF := 3
const COLD := 5

# Herbs double as loom fibre and curing bundles. Keep a week's harvest
# through a gathering trip without extending the life of cooked dishes.
static func shelf_life(id: String) -> int:
	return 7 if id == "herb" else SHELF

static func edible(id: String) -> bool:
	if id in PRODUCE: return true
	var base := id.get_slice("@",0)
	if not Book.MEALS.has(base): return false
	return id==base or id in [base+"@1",base+"@2",base+"@3",base+"@4"]

static func portion(lot: Dictionary, n: int) -> Dictionary:
	return {"n":n,"until":lot.until,"cold":lot.until!=0 and lot.get("cold",lot.get("where")=="cold")}

# The next item to use is the first to spoil. Keep sealed items until last.
static func _sooner(a: Dictionary,b: Dictionary) -> bool:
	return b.until==0 and a.until!=0 or (a.until>0 and a.until<b.until)

static func _add(rows: Array, lot: Dictionary) -> void:
	for row: Dictionary in rows:
		if row.until==lot.until and row.cold==lot.cold:
			row.n+=lot.n
			return
	rows.append(lot)
	rows.sort_custom(_sooner)

# Preview a receipt, without mutating either owner. Anything without a date
# receives one only when the caller successfully moves it to a new container.
static func receipt(day: int, owner: Dictionary, bill: Dictionary) -> Dictionary:
	var result := {}
	var ledger: Dictionary = owner.get("food_lots",{})
	for id: String in bill:
		if not edible(id): continue
		var left: int = bill[id]
		var rows: Array = []
		for row: Dictionary in ledger.get(id,[]):
			var n := mini(left,row.n)
			_add(rows,portion(row,n))
			left-=n
			if left==0: break
		if left>0: _add(rows,{"n":left,"until":day+shelf_life(id),"cold":false})
		result[id]=rows
	return result

static func credit(owner: Dictionary, incoming: Dictionary) -> void:
	if incoming.is_empty(): return
	if not owner.has("food_lots"): owner.food_lots={}
	for id: String in incoming:
		var rows: Array = owner.food_lots.get(id,[])
		for lot: Dictionary in incoming[id]:
			_add(rows,portion(lot,lot.n))
		owner.food_lots[id]=rows

static func debit(owner: Dictionary, bill: Dictionary) -> void:
	if not owner.has("food_lots"): return
	var ledger: Dictionary = owner.food_lots
	for id: String in bill:
		if not ledger.has(id): continue
		var left: int = bill[id]
		var rows: Array = ledger[id]
		while left>0 and not rows.is_empty():
			var n := mini(rows[0].n,left)
			rows[0].n-=n
			left-=n
			if rows[0].n==0: rows.pop_front()
		if rows.is_empty(): ledger.erase(id)
	if ledger.is_empty(): owner.erase("food_lots")

static func chest_move(s: State, key: Variant, deposit: bool, id: String, n: int) -> void:
	if not edible(id): return
	var chests: Dictionary = s.flags.get("chest_food",{})
	var chest: Dictionary = chests.get(key,{})
	var src: Dictionary = s.flags if deposit else chest
	var dst: Dictionary = chest if deposit else s.flags
	credit(dst,receipt(s.day,src,{id:n}))
	debit(src,{id:n})
	if chest.is_empty(): chests.erase(key)
	else: chests[key]=chest
	if chests.is_empty(): s.flags.erase("chest_food")
	else: s.flags.chest_food=chests

static func hint(day: int, owner: Dictionary, id: String, count: int) -> String:
	if not edible(id): return ""
	var rows: Array = owner.get("food_lots",{}).get(id,[])
	if rows.is_empty(): return "Keeps until moved"
	var first: Dictionary=rows[0]
	var line := "%d sealed"%first.n if first.until==0 else "%d · Spoils day %d"%[first.n,first.until]
	if first.until==day+1: line="%d · Use tonight"%first.n
	for row: Dictionary in rows: count-=row.n
	if count>0: line+=" · %d keep"%count
	return line

# A midnight pass only visits outstanding batches. Remove their quantities
# from the owning stack and leave identically named younger portions alone.
static func expire(day: int, owner: Dictionary, stock: Dictionary, totals: Dictionary) -> void:
	if not owner.has("food_lots"): return
	var ledger: Dictionary=owner.food_lots
	for id: String in ledger.keys():
		var rows: Array=ledger[id]
		var lost:=0
		for i:int in range(rows.size()-1,-1,-1):
			var row: Dictionary=rows[i]
			if row.until==0: continue
			if row.until<=day:
				lost+=row.n
				rows.remove_at(i)
			elif row.until==day+1:
				totals.risk+=row.n
		if lost:
			totals.lost+=lost
			var left:=int(stock.get(id,0))-lost
			if left>0: stock[id]=left
			else: stock.erase(id)
		if rows.is_empty(): ledger.erase(id)
	if ledger.is_empty(): owner.erase("food_lots")

static func day(s: State) -> void:
	var totals := {"risk":0,"lost":0}
	expire(s.day,s.flags,s.bag,totals)
	var chests: Dictionary=s.flags.get("chest_food",{})
	for key: Variant in chests.keys():
		expire(s.day,chests[key],s.craft.chests[key],totals)
		if chests[key].is_empty(): chests.erase(key)
	if chests.is_empty(): s.flags.erase("chest_food")
	for key: Variant in s.craft.get("jobs",{}).keys():
		var job: Dictionary=s.craft.jobs[key]
		if job.done and job.has("food_lots"):
			expire(s.day,job,job.output,totals)
			if job.output.is_empty(): s.craft.jobs.erase(key)
	if s.social.has("market") and s.social.get("day",0)<s.day:
		s.social.market.erase("sale_food")
	var inn: Dictionary=s.social.get("inn",{})
	if inn.has("food_lots"):
		expire(s.day,inn,inn.stock,totals)
		if not inn.stock.has(inn.special): inn.special=""
	for site: Variant in s.social.get("sites",{}).values():
		if site is Dictionary and site.has("food_lots"): expire(s.day,site,site.goods,totals)
	if totals.risk and s.flags.get("food_warn_day",0)!=s.day:
		s.flags.food_warn_day=s.day
		s.notify("Food  ·  %d expire tonight. Use or seal them at home."%totals.risk)
	if totals.lost:
		s.notify("Food  ·  %d spoiled outside the larder and were discarded."%totals.lost)

static func _valid_lot(day_no: int,id: String,row: Variant,cooking: bool=false) -> bool:
	if row is not Dictionary or row.get("n") is not int or row.n<1 or row.n>999999: return false
	if row.get("until") is not int or row.until<0 or row.get("cold") is not bool: return false
	if row.until==0: return not row.cold
	return (cooking or row.until>day_no) and row.until<=day_no+shelf_life(id)+(COLD if row.cold else 0)

static func _valid_owner(day_no: int, owner: Dictionary, stock: Variant, cooking: bool=false) -> bool:
	if not owner.has("food_lots"): return true
	if stock is not Dictionary or owner.food_lots is not Dictionary: return false
	for id: Variant in owner.food_lots:
		if id is not String or not edible(id) or stock.get(id) is not int: return false
		var rows: Variant=owner.food_lots[id]
		if rows is not Array or rows.is_empty() or rows.size()>shelf_life(id)*2+COLD+1: return false
		var left: int=stock[id]
		var seen := {}
		var prev := {}
		for row: Variant in rows:
			if not _valid_lot(day_no,id,row,cooking) or row.n>left: return false
			var stamp: int = -row.until if row.cold else row.until
			if seen.has(stamp) or (not prev.is_empty() and _sooner(row,prev)): return false
			seen[stamp]=true
			prev=row
			left-=row.n
	return true

static func valid(data: Dictionary) -> bool:
	if not _valid_owner(data.day,data.flags,data.bag): return false
	var chests: Variant=data.flags.get("chest_food",{})
	if chests is not Dictionary or data.craft.get("chests",{}) is not Dictionary: return false
	for key: Variant in chests:
		if chests[key] is not Dictionary or not chests[key].has("food_lots"): return false
		if not _valid_owner(data.day,chests[key],data.craft.get("chests",{}).get(key)): return false
	if data.craft.get("jobs",{}) is not Dictionary: return false
	for job: Variant in data.craft.get("jobs",{}).values():
		if job is not Dictionary or not job.has("food_lots"): continue
		if job.get("done") is not bool: return false
		if not _valid_owner(data.day,job,job.get("output" if job.done else "inputs"),not job.done): return false
	var market: Variant=data.social.get("market",{})
	if market is Dictionary and market.has("sale_food"):
		if market.sale_food is not Dictionary: return false
		for region: Variant in market.sale_food:
			if region is not int or region<0 or market.sale_food[region] is not Dictionary: return false
			for id: Variant in market.sale_food[region]:
				if id is not String or not edible(id): return false
				var lots: Variant=market.sale_food[region][id]
				if lots is not Array or lots.is_empty(): return false
				for row: Variant in lots:
					if not _valid_lot(data.day,id,row): return false
	var inn: Variant=data.social.get("inn",{})
	if inn is Dictionary and not _valid_owner(data.day,inn,inn.get("stock")): return false
	if data.social.get("sites",{}) is not Dictionary: return false
	for site: Variant in data.social.get("sites",{}).values():
		if site is Dictionary and not _valid_owner(data.day,site,site.get("goods")): return false
	return true
