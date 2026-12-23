extends SceneTree
## All records stay in memory. Use the production record codec and archive
## checks without reading the user's save directory or opening any files.
const Science = preload("res://community/science.gd")
const Session = preload("res://core/session.gd")
const Archive = preload("res://core/archive.gd")
const Stable = preload("res://community/stable.gd")
const Stock = preload("res://craft/stock.gd")
var game := Session.new()
var lab := Science.new()
var care := Stable.new()
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok:
		printerr("FAIL field study ",label)
		failures+=1

func beside(station: String) -> void:
	var item := game.world.lookup(station)
	check(not item.is_empty(),"station "+station)
	if item.is_empty(): return
	game.s.pos=Vector2(item.p)+Vector2.DOWN
	check(game.s.near(station),"near "+station)
	var route := "lab" if station=="research_lab" else "signal"
	check(game.interact(item)=="go:science:"+route,"route "+route)

func room(place: String, station: String, destination := 0) -> void:
	game.move_to("field","",0,1,Vector2.ZERO)
	check(game.cross(place),"travel to "+place)
	if place=="starport":
		game.s.flags.sky_destination=0
		if destination!=0:
			var shuttle:=game.world.lookup("shuttle")
			game.s.pos=Vector2(shuttle.p)+Vector2.DOWN
			check(game.interact(shuttle)=="go:expedition:shuttle","access shuttle")
			check(game.modules.expedition.act(game.s,"site:shuttle:%d:fly%d"%[game.s.day,destination])=="close","fly")
	beside(station)

func row(page: String, suffix: String) -> String:
	for entry: Dictionary in lab.panel(game.s,page).rows:
		if entry.id.ends_with(suffix): return entry.id
	return ""

func press(page: String, suffix: String) -> void:
	var id:=row(page,suffix)
	check(id.begins_with("study:"),"available "+suffix)
	check(lab.act(game.s,id).begins_with("page:"),"recorded "+suffix)
	check(lab.act(game.s,id)=="" and Science.valid(game.s.flags),"spent "+suffix)

func reload_here() -> void:
	var original := game.s.place
	var db := Archive.new("science_fixture",true)
	var data := {}
	for field: String in db._types:
		data[field]=game.s.get(field)
	var slot := game.s.slot
	var envelope := db._encode(slot,1,var_to_bytes(data))
	check(db._envelope(envelope,slot),"valid envelope")
	var snapshot := db._hydrate(envelope,slot)
	check(snapshot!=null,"load record")
	if snapshot!=null:
		check(var_to_bytes(snapshot.flags[Science.KEY])==var_to_bytes(game.s.flags[Science.KEY]),"journal persisted")
		game.restore(snapshot)
		check(game.s.place==original,"restored station")

func land_trout() -> void:
	game.s.pos=Vector2(4,5)
	var pond:=Vector2i(4,6)
	check(game.eco.gather(game.s,pond,"fish")=="go:eco:fish","reach reeds")
	game.eco.act(game.s,game.eco.panel(game.s,"fish").rows[0].id)
	check(row("desk","plate:trout")=="","a hooked fish is not landed")
	for i: int in 8:
		var choice: String=""
		for r: Dictionary in game.eco.panel(game.s,"fish").rows:
			if r.id.begins_with("line:") and not r.detail.contains("escapes"):
				choice=r.id
				break
		if choice=="" or game.eco.act(game.s,choice)=="close": break
	check(row("desk","plate:trout")=="page:plate:trout","landing provides evidence")

func _initialize() -> void:
	quit(1)
	game.begin(1,1927,1)
	lab=game.modules.science
	for id: String in Science.PLATES:
		var pic := lab._art.glass(id)
		check(pic!=null and pic.get_size()==Vector2(58,58) and pic==lab._art.glass(id),"cached illustration "+id)
	check(Science.valid(game.s.flags),"older record")
	var before := var_to_bytes(game.s.flags)
	check(lab.panel(game.s,"desk").diagram[0].value=="0 / 5","initial journal")
	check(before==var_to_bytes(game.s.flags),"read-only visit")
	check(game.s.trade({},{"fish":1}),"supply bought fish")
	check(row("desk","plate:trout")=="","generic item gives no species credit")
	land_trout()
	check(row("plate:trout","trout:0")=="","no remote microscope")
	room("skyline","research_lab")
	check(lab.panel(game.s,"lab").title==Science.SCIENTIST,"researcher name")
	check(lab.act(game.s,"study:0:1:hart:1")=="","no false animal credit")
	check(lab.act(game.s,row("plate:trout","trout:1"))=="" and not game.s.flags.has(Science.KEY),"wrong interpretation")
	var action:=row("plate:trout","trout:0")
	game.s.pos=Vector2(0,3)
	check(lab.act(game.s,action)=="","lost proximity")
	beside("research_lab")
	press("plate:trout","trout:0")
	var wallet:=game.s.gold
	var gift:=row("plate:trout","trout:share")
	press("plate:trout","trout:grant")
	check(game.s.gold==wallet+12 and lab.act(game.s,gift)=="","one mutually exclusive reward")
	room("starport","signal_array",1)
	check(row("signal","veil:shade")=="","both baselines required")
	game.move_to("field","",0,1,Vector2(0,4))
	for verb: String in ["adopt","groom"]:
		var cmd: String=""
		for r: Dictionary in care.panel(game.s,"").rows:
			if r.id.ends_with(":"+verb): cmd=r.id
		check(cmd!="","available care")
		care.act(game.s,cmd)
		check((row("desk","plate:hart")!="")==(verb=="groom"),"care record "+verb)
	room("skyline","research_lab")
	press("plate:hart","hart:1")
	var bag:=game.s.bag.duplicate()
	game.s.bag={"sword":1,"wood":99*(Stock.CAPACITY-1)}
	var claim:=row("plate:hart","hart:share")
	check(lab.act(game.s,claim)=="" and row("plate:hart","hart:share")==claim,"full pack retains claim")
	game.s.bag=bag.duplicate()
	press("plate:hart","hart:share")
	check(game.s.count("seed")==int(bag.get("seed",0))+2,"seed kit issued")
	reload_here()
	for invalid: Variant in [-1,0,2,3,"1",true]:
		room("starport","signal_array")
		game.s.flags.sky_destination=invalid
		check(row("signal","veil:shade")=="","incorrect orbit")
	room("starport","signal_array",1)
	var scan:=row("signal","veil:shade")
	game.s.pos=Vector2(0,3)
	check(lab.act(game.s,scan)=="","cannot scan remotely")
	beside("signal_array")
	check(lab.act(game.s,scan.trim_suffix("shade")+"record")=="","no scan before lens check")
	press("signal","veil:shade")
	reload_here()
	room("starport","signal_array",1)
	press("signal","veil:record")
	check(row("desk","plate:veil")!="" and not lab.panel(game.s,"plate:veil").title.contains("Veilwing"),"unclassified discovery")
	room("skyline","research_lab")
	press("plate:veil","veil:1")
	room("starport","signal_array",2)
	check(row("signal","sail:shade")=="","second sky delayed")
	game.advance(1440)
	press("signal","sail:shade")
	press("signal","sail:record")
	room("skyline","research_lab")
	press("plate:sail","sail:0")
	press("plate:sail","sail:grant")
	check(game.s.gold==wallet+40,"second research grant")
	reload_here()
	check(lab.panel(game.s,"desk").diagram[2].value=="2 / 2","both skies retained")
	var flags:=game.s.flags.duplicate(true)
	for invalid: Variant in [null,{},{"rev":3,"gifts":[]},true,42]:
		game.s.flags[Science.KEY]=invalid
		check(not Science.valid(game.s.flags) and lab.panel(game.s,"desk").rows.size()==1 and lab.act(game.s,scan)=="","malformed study")
	game.s.flags=flags
	game.s.flags[Science.KEY].classified.erase("trout")
	check(not Science.valid(game.s.flags),"orphan reward rejected")
	game.begin(2,1927,1)
	check(not game.s.flags.has(Science.KEY) and row("desk","plate:trout")=="","slot isolation")
	room("skyline","research_lab")
	for fish: String in Science.Fishing.FISH:
		game.s.flags.eco.log[fish]={"caught":1}
		press("plate:"+fish,fish+":"+str(Science.PLATES[fish][3]))
	for kind: String in ["wolf","deer","shark"]:
		if kind=="shark": game.s.flags.wild_seen_shark=true
		else: game.s.battle.by_kind[Science.WILD[kind]]=1
		press("plate:"+kind,kind+":"+str(Science.PLATES[kind][3]))
	check(lab.act(game.s,"study:1:1:trout:0:ignored")=="","extra command tail")
	print("Field science ",checks," checks, ",failures," failures")
	quit(0 if failures==0 else 1)
