extends RefCounted
## Optional crossings are destinations, never a way around a chapter gate.
const MoonWalk = preload("res://world/moon_walk.gd")
const RainRoute = preload("res://world/rain_route.gd")
const Council = preload("res://community/briar_council.gd")
const Transit = preload("res://world/transit.gd")
const State = preload("res://core/state.gd")
const PLACES := {
	"world_tree":["Yggdrasil","Ilyra keeps the names of the living.","herb"],
	"beast_market":["Briar Exchange","Meet the antlered queen and her court.","apple"],
	"clinic":["Haven infirmary","Visit the apothecary or tend the wards.","poultice"],
	"academy":["Haven Academy","Practice your timing and study with Tavi.","book"],
	"rainmarket":["Rainmarket","Mend the night bus beacon by the canal.","lightning"],
	"skyline":["Skyline","Find the research lab under the elevated railway.","lightning"],
	"starport":["The Observatory","Fly to Lys to explore the ice, or survey Orison.","moon"],
	"hours_palace":["Palace of Borrowed Hours","Ask Nerez what a second life costs.","mark"]
}
const STOPS := {
	"moon_walk":[["ice_fault","Echo fault"],["veil_nest","Veilwing roost"],["lens_pole","Survey lens"],
		["sunken_relay","Sunken relay"],["crown_arch","Crown of ice"]],
	"bathhouse":[["cold_cistern","Rain cistern"],["shower","Cedar shower"],["linen_cupboard","Linen and herbs"]],
	"clinic":[["ward_bed","Infirmary cot"],["clinic_desk","Clinic desk"],["apothecary","Apothecary"]],
	"academy":[["practice","Training dummy"],["classmate","Tavi’s desk"],["blackboard","Arcane blackboard"]],
	"world_tree":[["nursery","Root nursery"],["yggdrasil","Ilyra, keeper of Yggdrasil"],["reflection","Pool of names"]],
	"beast_market":[["beast_healer","Jun, animal healer"],["beast_queen","Queen Ora"],["orchard_stall","Foxglove fruit stall"]],
	"rainmarket":[["market_bakery","Mina’s bakery"],["market_bus","Toma’s bus stop"],["market_radio","Suri’s radio shop"]],
	"skyline":[["research_lab","Dr. Mira Vale"],["tram","Skyline transit"],["diner","Brass Bun diner"]],
	"starport":[["signal_array","Signal array"],["telescope","Grand refractor"],["shuttle","Lys and Orison shuttle"],
		["outer_shuttle","Shuttle berth"]],
	"hours_palace":[["lender","The debt clock"],["demon_palace","Nerez, the Hour-Thief"],["lost","Book of lost hours"]]
}
const TARGETS := [Vector2i(-4,-2),Vector2i(0,-3),Vector2i(4,-2)]
const SKIES := ["Haven orbit","Lys","Orison"]

static func can_depart(s: State) -> bool:
	if s==null or s.mode!="field" or s.region!=0 or s.hp<=0 or s.battle.get("aggro",false):return false
	# Preserve the original centre and include the two new inhabited streets.
	if s.pos.length_squared()<=144.0:return true
	if s.flags.get("southbank",false) and preload("res://world/southbank.gd").warded(s.pos):return true
	return s.flags.get("northgate_life",false)==true and Rect2(preload("res://community/northgate.gd").bounds(s)).has_point(s.pos)

static func title(place: String) -> String:
	if place=="moon_walk":return "Lys · Echo Basin"
	return PLACES[place][0] if PLACES.has(place) else place.capitalize()

static func station(s: State,id: String) -> String:
	if s.mode!="room" or not STOPS.has(s.place) or not s.near(id):
		return ""
	if s.place=="skyline":
		if not Transit.applies(s,id):return ""
		if Transit.STOPS.has(id):return "go:expedition:"+id
	for entry: Array in STOPS[s.place]:
		if id==entry[0]:
			if s.place=="bathhouse":return "go:bath:"+id
			if s.place=="clinic":return "go:clinic:"+id
			match id:
				"classmate": return "go:school:campus"
				"blackboard": return "go:school:lesson:eldric"
				"yggdrasil": return "go:covenant:tree"
				"demon_palace": return "go:covenant:palace"
				"research_lab": return "go:science:lab"
				"signal_array": return "go:science:signal"
			return "go:expedition:"+id
	return ""

static func _used(s: State,task: String) -> bool:
	return s.flags.get("crossing_"+task,0)==s.day

static func circuit(s: State) -> String:
	var v: Variant=s.flags.get("skyline_power","normal")
	return v if v is String and v in ["rail","diner"] else "normal"

static func surplus(s: State) -> bool:
	var spent: Variant=s.flags.get("skyline_draw",0)
	var shift: Variant=s.flags.get("crossing_tram",0)
	return shift is int and shift==s.day and spent is int and spent>=0 and spent<s.day

func panel(s: State,page: String) -> Dictionary:
	var rows: Array[Dictionary] = []
	var heading := "Crossings"
	var body := ""
	if page=="routes":
		if not can_depart(s):
			body = "Return to the streets of Haven and leave combat to cross."
		else:
			body = "A crossing takes twenty minutes. Return by the brass seal."
			for id: String in PLACES:
				var stop: Array = PLACES[id]
				rows.append(s.row("do:cross:"+id,stop[0],stop[1],stop[2]))
	elif station(s,page)=="go:expedition:"+page:
		heading=title(s.place)
		var stamp := "site:%s:%d:"%[page,s.day]
		match page:
			"practice":
				heading="Three clean strikes"
				body="Stand within reach and face the dummy. Land two quick strikes and finish with a heavy swing."
				if s.flags.get("crossing_practice",0)==s.day:
					body="Tavi has recorded today’s sequence. Practice again anytime."
				rows.append(s.row("close","Begin practice","","sword"))
			"tram":
				heading="The last tram"
				body="The council needs a conductor. One late shift keeps the clinic on the grid."
				if not _used(s,page): rows.append(s.row(stamp+"shift","Take the late shift","18 gold · One hour","gold"))
				else: body="The clinic lights are on. Tomorrow’s timetable is already full."
				var route:=circuit(s)
				body+="\nPower · "+route.capitalize()+" · "+("One charge until midnight" if surplus(s) else "Charge spent" if _used(s,page) else "One charge per shift")
				if route=="rail" and surplus(s) and s.stamina<s.max_stamina: rows.append(s.row(stamp+"draw","Use the rail charger","+30 stamina · Uses the charge","lightning"))
				if route!="rail": rows.append(s.row(stamp+"rail","Power the rails","Blue lights · 1g rides and a charger","lightning"))
				if route!="diner": rows.append(s.row(stamp+"diner","Power the diner","Amber lights · One 6g skewer at Brass Bun","skewer"))
				if route!="normal": rows.append(s.row(stamp+"normal","Restore normal lighting","Keep unused charge","return"))
			"diner":
				heading="Brass Bun"
				if circuit(s)=="diner" and surplus(s):
					rows.append(s.row(stamp+"hot","Crew skewer","6 gold · Uses the shift charge","skewer"))
				rows.append(s.row(stamp+"lunch","Order a hearth skewer","9 gold · Goes into the pack","skewer"))
			"orchard_stall":
				body="Orchard rounds end at sundown. Fresh apples make good feed."
				rows.append(s.row(stamp+"fruit","Buy three apples","4 gold","apple"))
			"beast_healer":
				body="Jun is binding an owlet’s wing. She keeps extra dressings for riders."
				rows.append(s.row(stamp+"medicine","Trade one herb for a poultice","","poultice"))
			"beast_queen":
				body="“A market belongs to whoever feeds it.” Ora’s crown is a living bough. A council of herders can take it back."
				if not _used(s,page): rows.append(s.row(stamp+"share","Supply the winter pen","2 apples · 11 gold","apple"))
			"nursery":
				body="Pressed into the bark, three little seeds are waiting for the rain."
				if not _used(s,page): rows.append(s.row(stamp+"seeds","Collect a packet","Three seeds for the garden","seed"))
			"reflection":
				body="Grandmother’s hands rise through the ripples, holding two bowls. One is yours. A second name is scratched out."
				if not _used(s,page): rows.append(s.row(stamp+"remember","Hold the memory","Restore 15 health","heart"))
			"lender":
				body="The clock runs backwards. Each toll marks a life Nerez collected before its time."
			"lost":
				body="The ink forms a single instruction. A life borrowed here can be returned beneath the roots of Yggdrasil."
			"shuttle","outer_shuttle":
				heading="Shuttle berth" if page=="outer_shuttle" else "Flight desk"
				body="Now docked at "+SKIES[s.flags.get("sky_destination",0)]+"."
				if page=="shuttle":body+=" Book here or follow the cyan bridge to board at the outer ring."
				if s.flags.get("sky_destination",0)==1:
					rows.append(s.row(stamp+"land","Land in Echo Basin","Follow the call or cross the ridge to the sunken relay.","moon"))
				for i: int in 3:
					if i!=s.flags.get("sky_destination",0):
						rows.append(s.row(stamp+"fly%d"%i,"Fly to "+SKIES[i],"View the sky and survey new signals","waystone"))
			"telescope":
				body=["The blue light below is home. The narrow gold line is the old road, still lit.","There is frost on the dark side of Lys, and a repeating pulse beneath it.","Something under the rings of Orison has answered the telescope’s tracking beam."][s.flags.get("sky_destination",0)]
				rows.append(s.row("close","Watch the sky","","day"))
		if s.place=="moon_walk":
			body=MoonWalk.offer(s,page,rows,stamp)
			for stop:Array in STOPS[s.place]:
				if stop[0]==page:heading=stop[1]
		if s.place=="rainmarket":
			body=RainRoute.offer(s,page,rows,stamp)
			for stop:Array in STOPS[s.place]:
				if stop[0]==page:heading=stop[1]
		if s.place=="beast_market":
			body=Council.offer(s,page,rows,stamp,body)
		if s.place=="skyline":
			if Transit.STOPS.has(page):
				heading="On the tram"
				body=Transit.NAMES[page]+" · Choose your stop, or walk back out."
			elif page=="tram":
				body+="\nWalk up the brass steps to board the high line."
			Transit.append(s,rows,page,stamp)
			if page=="diner":
				body=[
					"Piri is folding paper round two buns. “Mum works the night train. Her lunch is always cold.”",
					"Piri points towards the tram. “Tell her I saved the crisp one.”",
					"Piri’s brass pass is warm in your hand. The two of them take their break together now."
				][Transit.supper(s)]
			elif page=="tram" and Transit.supper(s)==2:
				body+="\nThe conductor is saving a seat for Piri."
		if rows.is_empty() and _used(s,page): body+="\nReturn tomorrow."
	else: body="Stand beside the station to use it."
	rows.append(s.row("back","Back"))
	return {"title":heading,"body":body,"rows":rows}

func act(s: State,id: String) -> String:
	var args:=id.split(":")
	if args.size()!=4 or args[0]!="site" or str(s.day)!=args[2] or s.hp<=0: return ""
	var page:=args[1]
	if station(s,page)!="go:expedition:"+page: return ""
	var available:=false
	for row: Dictionary in panel(s,page).rows:
		if row.id==id: available=true
	if not available:return ""
	if s.place=="moon_walk":return MoonWalk.act(s,args[3])
	if page in ["shuttle","outer_shuttle"] and args[3]=="land":return "do:land"
	if s.place=="rainmarket":return RainRoute.act(s,args[3])
	if args[3] in Council.VERBS:return Council.act(s,args[3])
	var ok:=true
	match args[3]:
		"west","east","central","pack","deliver","rail_west","rail_east","rail_central": return Transit.select(s,args[3])
		"shift":
			if not s.trade({}, {},18):return ""
			s.flags.crossing_tram=s.day
			return "do:shift"
		"rail","diner","normal":
			if args[3]=="normal":s.flags.erase("skyline_power")
			else:s.flags.skyline_power=args[3]
			s.sound("pick")
			s.notify("Power · "+circuit(s).capitalize())
			return "close"
		"draw","hot":
			if args[3]=="hot":
				if not s.trade({},{"skewer":1},-6):
					s.notify("Bring 6 gold and make pack space.")
					return ""
				s.notify("Hearth skewer · −6 gold")
			else:
				s.stamina=minf(s.stamina+30.0,s.max_stamina)
				s.notify("Stamina restored")
			s.flags.skyline_draw=s.day
			s.sound("loot")
			return "close"
		"fruit": ok=s.trade({},{"apple":3},-4)
		"lunch": ok=s.trade({},{"skewer":1},-9)
		"medicine": ok=s.trade({"herb":1},{"poultice":1})
		"share": ok=s.trade({"apple":2},{},11)
		"seeds": ok=s.trade({},{"seed":3})
		"remember": s.hp=minf(s.max_hp,s.hp+15)
		"fly0","fly1","fly2":
			s.flags.sky_destination=int(args[3].right(1))
			s.sound("travel")
			s.notify("Arrived at "+SKIES[s.flags.sky_destination])
			return "close"
		_:return ""
	if not ok:
		s.notify("Check your supplies, gold and pack space.")
		return ""
	if page in ["nursery","reflection","beast_queen"]: s.flags["crossing_"+page]=s.day
	s.sound("loot")
	s.notify({"fruit":"Three apples · −4 gold","lunch":"Hearth skewer · −9 gold","medicine":"One poultice","share":"+11 gold","seeds":"Three garden seeds","remember":"The water settles."}[args[3]])
	return "close"
