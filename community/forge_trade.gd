extends RefCounted
## Garrett keeps one blade for the public. Further work is for the watch.
## Production advances in the simulation, independent of the camera or menu.
const State = preload("res://core/state.gd")
const Gear = preload("res://craft/gear.gd")
const Market = preload("res://community/market.gd")
const Party = preload("res://community/party.gd")
const Shelter = preload("res://community/rain_shelter.gd")
const KEY := "garrett_forge"
const PRICE := 42
const PERIOD := 30.0
const FINISH := 24.0
const MATERIALS: int = Market.BASE["iron"] + Market.BASE["wood"]

static func clock(s: State) -> float:
	return s.elapsed

static func on_tray(s: State) -> bool:
	return s.flags.get(KEY,{}).get("stock",0)==1

static func working(s: State) -> bool:
	# One minute to walk from the night post to the anvil.
	return s.minute >= 361 and s.minute < 1080 and not Shelter.active(s) \
		and not Party.travelling(s,"garrett") and not Party.Voices.resting(s,"garrett")

static func counter(s: State) -> bool:
	return s.mode=="field" and s.region==0 and s.near("garrett") and working(s)

static func tick(s: State, delta: float) -> void:
	if delta<=0. or not is_finite(delta):return
	var order: Dictionary = s.flags.get(KEY,{})
	if not order.is_empty() and (order.stock==1 or order.sold>=s.day):return
	if not working(s):
		# When the furnace goes cold the same metal must be reheated.
		if not order.is_empty():order.due=-1.
		return
	if order.is_empty():
		# Opening float covers exactly one iron billet and a wooden grip.
		order={"till":MATERIALS,"sold":0,"stock":0,"batch":0,"due":-1.}
		s.flags[KEY]=order
	var now:=clock(s)
	var start:=maxf(0.,now-delta)
	if order.due<0. or order.batch<s.day:
		if order.batch==0 or order.sold==order.batch:
			if order.till<MATERIALS:return
			order.till-=MATERIALS
		order.batch=s.day
		# Work starts with a hot billet. Match the physical handoff at
		# second 24 and never skip an unfinished cycle on a late arrival.
		order.due=ceilf(start/PERIOD)*PERIOD+FINISH
	if now+.00001>=order.due:
		order.stock=1
		order.due=-1.

static func valid(flags: Dictionary) -> bool:
	if not flags.has(KEY):return true
	var a: Variant=flags[KEY]
	if not a is Dictionary or a.size()!=5:return false
	for key in ["till","sold","stock","batch"]:
		if a.get(key) is not int or a[key]<0 or a[key]>2147483647:return false
	if a.get("due") is not float or not is_finite(a.due):return false
	if a.stock>1 or a.batch<1 or a.batch<a.sold:return false
	if a.stock==1:return a.due==-1. and a.batch>a.sold
	if a.batch==a.sold:return a.due==-1. and a.till>=MATERIALS
	return a.due==-1. or a.due>=FINISH

static func add_topic(s: State, rows: Array) -> void:
	if not counter(s):return
	var order: Dictionary=s.flags.get(KEY,{})
	var detail:="A blade in the fire"
	if on_tray(s):detail="Keen sword   ·   %dg" % PRICE
	elif order.get("sold",0)==s.day:detail="Sold today"
	rows.append(s.row("page:forge","Garrett’s forge",detail,"sword"))

static func panel(s: State) -> Dictionary:
	var body:="Find me here on dry days, from sunrise until six in the evening."
	var rows: Array=[]
	if counter(s):
		var order: Dictionary=s.flags.get(KEY,{})
		if on_tray(s):
			body="Balance it on your finger. Just there, above the guard."
			rows.append(s.row("blade:buy:%d" % order.batch,"Buy keen sword   ·   %dg" % PRICE,
				"+12%% damage when equipped   ·   You have %dg" % s.gold,"sword"))
		elif order.get("sold",0)==s.day:
			body="Mind the edge. That one paid for tomorrow’s iron and grip."
		else:
			body="One bar of iron. One wooden grip. Watch the edge turn pale."
			if order.get("due",-1.)>0.:
				body+="\nReady in %d seconds of play." % maxi(1,ceili(order.due-clock(s)))
		rows.append(s.row("close","Return to the street"))
	else:
		rows.append(s.row("back","Return"))
	return {"title":"Garrett’s forge","body":body,"rows":rows,"portrait":"garrett"}

static func act(s: State, action: String) -> String:
	if not counter(s) or not on_tray(s):return ""
	var order: Dictionary=s.flags[KEY]
	if action!="blade:buy:%d" % order.batch or order.sold>=s.day:return ""
	if s.gold<PRICE:
		s.notify("You need %dg more." % (PRICE-s.gold))
		return ""
	if order.till>2147483647-PRICE:return ""
	Gear.migrate(s)
	var id:="g%d" % s.craft.gear.next
	if not s.trade({},{"sword":1},-PRICE):
		s.notify("Leave one free slot for the sword.")
		return ""
	s.craft.gear.instances[id].affix="keen"
	order.sold=s.day
	order.batch=s.day
	order.till+=PRICE
	order.stock=0
	s.notify("Keen sword in your pack. Equip it in Gear.")
	s.sound("coin")
	return "close"
