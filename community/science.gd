extends RefCounted
## Evidence is read from the active record. A survey stores its date and
## decision, never a copy of a fish, a battle, a texture or a reward bundle.
const State = preload("res://core/state.gd")
const MoonWalk = preload("res://world/moon_walk.gd")
const Fishing = preload("res://journey/fishing.gd")
const RiverArt = preload("res://journey/river_art.gd")
const KEY := "field_studies"
const SCIENTIST := "Dr. Mira Vale"
const SKY := ["","veil","sail"]
const WILD := {"hart":"Valehart","wolf":"Wild Wolf","deer":"Corrupted Deer","shark":"Reef shark"}
const REMOTE := {"veil":"Veilwing","sail":"Stormsail"}
# What the lens records, two interpretations, supported reading, journal discovery.
const PLATES := {
	"trout":["A copper flank. The spotted ribbon runs along the body.","Spotted swimmer","Gold-finned swimmer",0,"A notch like a little moon. Silas keeps an empty chair for one just like her."],
	"pike":["A long jaw. The tail sweeps once, then the body holds still.","Reed grazer","Ambush swimmer",1,"Briar pike wait in the shadow of a bank. Try deep water in daylight."],
	"lantern":["The scales go dark under a cloth. The fin tips still glow.","Light-bearing fins","Reflected sunlight",0,"My mother found the ferry steps by their light. Deep casts after dusk can bring one close."],
	"glass":["A ruled line remains visible beneath the flank. Only the spine hides it.","Silver shell","Clear tissue",1,"In the flooded coastlands, a silver thread can be a whole shoal swimming abreast."],
	"sun":["Gold dust stays on the fin rays after the silt washes away.","Gilded fins","River sediment",0,"The last river of the world carries a dawn of its own."],
	"hart":["A split hoofprint. The paired marks deepen when the animal turns.","Clawed runner","Cloven grazer",1,"Copper always turns toward Penny’s gate. I used to think I was the one leading him."],
	"wolf":["The trail has four toe pads with fine claw marks ahead of them.","Padded hunter","Split-hoofed grazer",0,"The front print is broader. Follow the narrower tracks back to shelter."],
	"deer":["A branching antler casts a shadow. Two pointed hoof marks lie below it.","Burrowing claw","Antlered ungulate",1,"Even through the Corruption, a deer remembers the shape of a safe trail."],
	"shark":["A tall dorsal fin turns above a tail that beats from side to side.","Reef hunter","Surface skimmer",0,"The patrol follows the deep channel. Stay on the raised planks."],
	"veil":["The dark frame is still. Both light plates show paired crescents folding inward.","A flaw in the lens","Paired wings",1,"Lys · Veilwing. My old sky charts called these scratches. The scratches came back in pairs."],
	"sail":["The empty frame is still. Three moving points open into a single fan, twice.","One spreading sail","Three separate wings",0,"Orison · Stormsail. A whole sail turns edge-on and a giant disappears. Grandmother drew one in her margins."]
}
# Original specimen silhouettes drawn into the same brass mount as the
# fishing guide. A cold archive stores IDs only. Plates are shared per view.
class Plates extends RiverArt:
	func glass(id: String) -> Texture2D:
		if PALETTES.has(id): return sigil(id)
		if _cache.has(id): return _cache[id]
		var rare := id in ["veil","sail"]
		var tone := Color("#71e6db") if rare else Color("#f3c77c")
		_im = Image.create(SIZE,SIZE,false,Image.FORMAT_RGBA8)
		for y: int in SIZE:
			for x: int in SIZE:
				var pos := Vector2(x-29,y-29)
				var radial := pos.length()
				var ink := Color("#205058").lerp(Color("#081327"),minf(1.0,radial/31.0))
				if x%8==5 or y%8==5: ink = ink.lightened(0.045)
				if absf(radial-23.0)<0.45: ink=ink.lerp(COPPER,0.5)
				if rare and (x*197+y*67)%103==0: ink=ink.lightened(0.49)
				_put(x,y,ink)
		match id:
			"veil":
				for side: int in [-1,1]:
					for u: int in range(1,22):
						var x := 29+side*u
						var span := roundi(11.0*sin(u*PI/22.0))
						var spine := 29-roundi(0.035*u*u)
						_line(Vector2i(x,spine-span),Vector2i(x,spine+span),tone.lerp(Color("#705aac"),u/23.0))
						_put(x,spine-span,PEARL)
						if u%3==0: _line(Vector2i(29,31),Vector2i(x,spine+span),Color("#3583a7"))
					_line(Vector2i(29,25),Vector2i(29+4*side,18),tone)
					_eye(Vector2i(29+12*side,22))
				_oval(Vector2i(29,32),Vector2i(1,7),PEARL)
			"sail":
				for x: int in range(-18,19):
					var y := 13+roundi(x*x*0.029)
					_line(Vector2i(29+x,y),Vector2i(29,39),tone.lerp(Color("#aa72d4"),absf(x/18.0)))
				for x: int in [-18,-12,-6,0,6,12,18]:
					_line(Vector2i(29+x,13+roundi(x*x*0.029)),Vector2i(29,39),Color("#4d6192"))
				for x: int in [-18,0,18]: _eye(Vector2i(29+x,13+roundi(x*x*0.029)))
				for i: int in 10: _put(29+roundi(sin(i*0.6)*2),39+i,tone)
			"shark":
				for x: int in range(-16,17):
					var girth := roundi(4*sin((x+17)*PI/34))
					var fin := maxi(0,12-absi(x+3)*2)
					_line(Vector2i(29+x,30-girth-fin),Vector2i(29+x,30+girth),tone)
				for h: int in range(-9,9): _line(Vector2i(9,30+h),Vector2i(17,30),tone)
				_oval(Vector2i(40,29),Vector2i(1,1),DARK)
			"wolf":
				_oval(Vector2i(29,37),Vector2i(10,7),tone)
				for x: int in [-13,-5,5,13]:
					var y := 17 if absi(x)==5 else 24
					_oval(Vector2i(29+x,y),Vector2i(3,5),tone)
					_line(Vector2i(29+x,y-7),Vector2i(30+x,y-9),PEARL)
			_:
				for side: int in [-1,1]:
					for y: int in range(15,41):
						var w := roundi(12.0*sin((y-14)*PI/28.0))
						var x := 29+side*(2+roundi((y-15)*0.085))
						_line(Vector2i(x,y),Vector2i(x+side*w,y),tone.darkened((y-15)*0.012))
					if id=="deer": _oval(Vector2i(29+side*9,44),Vector2i(2,2),tone)
		_frame()
		_cache[id] = ImageTexture.create_from_image(_im)
		return _cache[id]

	func _oval(at: Vector2i,half: Vector2i,ink: Color) -> void:
		for j: int in range(-half.y,half.y+1):
			var w := roundi(half.x*sqrt(1.0-pow(float(j)/half.y,2)))
			_line(at+Vector2i(-w,j),at+Vector2i(w,j),ink)

	func _eye(at: Vector2i) -> void:
		_oval(at,Vector2i(3,3),DARK)
		_oval(at,Vector2i(2,2),PEARL)
		_put(at.x,at.y,COPPER)

var _art := Plates.new()

static func _blank() -> Dictionary:
	return {"rev":0,"baseline":{},"surveys":{},"classified":{},"gifts":{}}

static func _title(id: String) -> String:
	if Fishing.FISH.has(id): return Fishing.FISH[id][0]
	return str(WILD.get(id,REMOTE.get(id,"")))

static func _progress(book: Dictionary) -> Array[int]:
	var counts: Array[int] = [0,0,0]
	for id: String in book.classified:
		counts[0 if Fishing.FISH.has(id) else 1 if WILD.has(id) else 2]+=1
	return counts

static func _calibrated(book: Dictionary) -> bool:
	var n := _progress(book)
	return n[0]>0 and n[1]>0

static func valid(flags: Dictionary) -> bool:
	if flags.has(RUN) and (flags[RUN] is not int or flags[RUN] not in [0,1,2,3,HOME]):return false
	if not flags.has(KEY): return true
	var b: Variant = flags[KEY]
	if b is not Dictionary or b.size()!=5 or b.get("rev") is not int: return false
	for name: String in ["baseline","surveys","classified","gifts"]:
		if b.get(name) is not Dictionary or b[name].size()>PLATES.size(): return false
		for id: Variant in b[name]:
			if id is not String or not PLATES.has(id): return false
			var value: Variant = b[name][id]
			if value is not int or value<1 or value>2147483646: return false
	if b.rev!=b.baseline.size()+b.surveys.size()+b.classified.size()+b.gifts.size(): return false
	for id: String in b.baseline:
		if not REMOTE.has(id) or not _calibrated(b): return false
	for id: String in b.surveys:
		if not b.baseline.has(id) or b.surveys[id]<b.baseline[id]: return false
	for id: String in b.classified:
		if REMOTE.has(id) and (not b.surveys.has(id) or b.classified[id]<b.surveys[id]): return false
	for id: String in b.gifts:
		if not b.classified.has(id) or b.gifts[id]>2: return false
	if b.baseline.has("sail") and (not b.classified.has("veil") or b.baseline.sail<=b.classified.veil): return false
	return true

static func _at_lab(s: State) -> bool:
	return s.mode=="room" and s.place=="skyline" and s.near("research_lab")

static func _site(s: State) -> String:
	if s.mode!="room" or s.place!="starport" or not s.near("signal_array"): return ""
	var p: Variant = s.flags.get("sky_destination",0)
	return SKY[p] if p is int and p>0 and p<SKY.size() else ""

static func _positive(raw: Variant) -> bool:
	return raw is int and raw>0

static func _evidence(s: State, book: Dictionary, id: String) -> bool:
	if REMOTE.has(id): return book.surveys.has(id)
	if Fishing.FISH.has(id):
		var eco: Variant = s.flags.get("eco")
		if eco is not Dictionary or eco.get("log") is not Dictionary: return false
		var tally: Variant = eco.log.get(id)
		return tally is Dictionary and _positive(tally.get("caught"))
	if id=="hart":
		var herd: Variant = s.flags.get("valeharts")
		return herd is Dictionary and _positive(herd.get("count")) and herd.get("trust") is Array and not herd.trust.is_empty() and _positive(herd.trust[0])
	if id=="shark":
		return s.flags.get("wild_seen_shark") is bool and s.flags.wild_seen_shark
	var ledger: Variant = s.battle.get("by_kind")
	return ledger is Dictionary and WILD.has(id) and _positive(ledger.get(WILD[id]))

static func _offer(s: State,book: Dictionary,id: String) -> bool:
	if not REMOTE.has(id) or book.surveys.has(id) or not _calibrated(book): return false
	return id=="veil" or (book.classified.has("veil") and s.day>book.classified.veil)

static func _next(s: State,book: Dictionary) -> String:
	var n := _progress(book)
	if n[0]==0 or n[1]==0:
		for id: String in PLATES:
			if ((n[0]==0 and Fishing.FISH.has(id)) or (n[1]==0 and WILD.has(id))) and _evidence(s,book,id):
				return "Skyline lab  ·  Study "+_title(id)
		if n[0]==0: return "Land a fish at the pond. A short cast finds trout."
		return "Brush Copper at Penny’s paddock or record a wild wolf in your bestiary."
	for id: String in REMOTE:
		if book.classified.has(id): continue
		if book.surveys.has(id): return "Take the light plates to the Skyline lab."
		if id=="sail" and s.day<=book.classified.veil: return "Orison rises on day %d."%(book.classified.veil+1)
		return "Use the signal array at "+("Lys." if id=="veil" else "Orison.")
	return "Both skies are charted. The rest of the field guide is yours to fill."

static func _button(s: State,b: Dictionary,id: String,verb: String,label: String,hint: String,icon: String) -> Dictionary:
	return s.row("study:%d:%d:%s:%s"%[b.rev,s.day,id,verb],label,hint,icon)

static func _card(title: String,body: String,rows: Array) -> Dictionary:
	rows.append({"id":"back","label":"Back","icon":"return"})
	return {"title":title,"body":body,"rows":rows}

# Two receivers, one missing courier. This log is independent of biological
# classifications, so existing plates, gifts and earned ranks remain valid.
const RUN := "post_tern"
const HOME := 7
const Watch = preload("res://journey/contact.gd")

static func _receiver(s: State) -> int:
	if s.mode!="room" or s.place!="starport" or not s.near("signal_array") or s.hp<=0: return -1
	var stop: Variant=s.flags.get("sky_destination",0)
	if stop is not int or stop not in [0,1,2] or Watch.active(s):return -1
	return stop

static func _guide(record: int, stop: int) -> String:
	if record==HOME:return "From Ivo · “First parcel on my route is yours.”"
	if record==3:return "Match the two signals in Haven orbit." if stop else "Find the first shared beat."
	if record==0 and stop==0:return "Check the signal array at Lys and Orison."
	if stop and (record & stop)==0:return "Read the pulse beside the ringed planet."
	return "Next signal · "+("Orison" if record==1 else "Lys")

static func _courier(s:State,stop:int) -> Dictionary:
	var data:Array[Dictionary]=[]
	if stop<0:return _card("The lost courier","Return to the signal array.",data)
	var state:int=s.flags.get(RUN,0)
	var stamp:="tern:%d:%d:%d:"%[s.day,state,stop]
	var line:=_guide(state,stop)
	if state==HOME:
		line="“Those yellow lights led me through the rings. Your grandmother used to leave one burning too.”   ·   Ivo"
	elif stop==0 and state==3:
		line="Lys flashes every two beats. Orison flashes every three. Which beat lights both first?"
		for beat in [4,5,6]:
			data.append(s.row(stamp+str(beat),"Beat "+str(beat),"Send the homing pulse.","lightning"))
	elif stop and (state & stop)==0:
		line="“Tern to Haven. My compass is dark. Can you still see me?”"
		data.append(s.row(stamp+"listen","Track the pulse","Every second beat" if stop==1 else "Every third beat","moon"))
	else:
		line="Ivo’s ship has lost its bearing. "+line
	var result:=_card("The lost courier",line,data)
	result.diagram=[
		{"label":"Lys","value":"2 · 4 · 6" if state&1 else "—","active":bool(state&1)},
		{"label":"Orison","value":"3 · 6 · 9" if state&2 else "—","active":bool(state&2)},
		{"label":"Haven","value":"Safe" if state==HOME else "Return" if state==3 else "—","active":state==HOME}
	]
	return result

static func _send(s: State, id: String) -> String:
	var stop:=_receiver(s)
	if stop<0:return ""
	var found:=false
	for row:Dictionary in _courier(s,stop).rows:
		if row.id==id:found=true
	if not found:return ""
	var before:int=s.flags.get(RUN,0)
	if stop>0:
		s.flags[RUN]=before|stop
		s.notify(("Lys  ·  2 beats" if stop==1 else "Orison  ·  3 beats")+"     "+_guide(before|stop,stop))
		s.sound("pick")
	elif id.get_slice(":",4)=="6":
		if not s.trade({},{"crystal":1},0):
			s.notify("Make room for Ivo’s crystal and retry.")
			return ""
		s.flags[RUN]=HOME
		s.award("exploration",30)
		s.sound("quest")
		s.notify("Tern docked  ·  1 crystal and 30 exploration")
	else:
		s.notify("No lock. Look for a number in both lines.")
		return ""
	return "close"

func panel(s: State,page: String) -> Dictionary:
	if not valid(s.flags):
		return _card("Field journal","The index is damaged. No entries were changed.",[])
	var b: Dictionary = s.flags.get(KEY,_blank())
	var rows: Array[Dictionary] = []
	var progress := _progress(b)
	if page=="tern":return _courier(s,_receiver(s))
	if page=="signal":
		var stop:=_receiver(s)
		if stop>=0:
			var state:int=s.flags.get(RUN,0)
			rows.append(s.row("page:tern","Ivo’s letter" if state==HOME else "The lost courier",_guide(state,stop),"moon"))
		var here := _site(s)
		if _offer(s,b,here):
			var site := "Lys" if here=="veil" else "Orison"
			if not b.baseline.has(here):
				rows.push_front(_button(s,b,here,"shade","Cover the lens","Record an empty frame.","veil_cloak"))
				return _card(site,"Mira on the wire  ·  “First, rule out a scratch in the glass.”",rows)
			rows.push_front(_button(s,b,here,"record","Open the shutter twice","Compare both exposures with the empty frame.","crystal"))
			return _card(site,"The covered plate is clear. Something crosses the light.",rows)
		var prompt := _next(s,b)
		if b.surveys.has(here): prompt = "Plates already filed. "+prompt
		rows.append(s.row("page:desk","View field journal","","journal"))
		return _card("Signal array",prompt,rows)
	if page.begins_with("plate:"):
		var id := page.trim_prefix("plate:")
		if not PLATES.has(id) or (not b.classified.has(id) and not _evidence(s,b,id)):
			return _card("Empty plate",_next(s,b),rows)
		var plate: Array = PLATES[id]
		var detail: String = plate[0]
		if b.classified.has(id):
			detail = "Day %d  ·  %s\n%s"%[b.classified[id],plate[1+plate[3]],plate[4]]
			if b.gifts.has(id):
				detail+="\n"+("Sent to Haven." if b.gifts[id]==1 else "Research stipend collected.")
			elif _at_lab(s):
				var rare := REMOTE.has(id)
				rows.append(_button(s,b,id,"share","Share the finding","Field kit  ·  "+("2 crystals" if rare else "2 seeds"),"crystal" if rare else "seed"))
				rows.append(_button(s,b,id,"grant","Take the stipend","%d gold instead"%(28 if rare else 12),"gold"))
			else:
				detail+="\nVisit Mira to choose your reward."
		elif _at_lab(s):
			for choice: int in 2:
				rows.append(_button(s,b,id,str(choice),plate[choice+1],"Classify this observation","mark"))
		else:
			detail+="\nCompare at the Skyline lab."
		var title := _title(id)
		if REMOTE.has(id) and not b.classified.has(id): title = "Lys plates" if id=="veil" else "Orison plates"
		var data := _card(title,detail,rows)
		if REMOTE.has(id):
			var trace := "2 arcs" if id=="veil" else "3 lights"
			data.diagram = [{"label":"Covered","value":"Clear","active":false},{"label":"First","value":trace,"active":true},{"label":"Second","value":trace,"active":true}]
		data.sigil = _art.glass(id)
		return data
	var lab := page=="lab" and _at_lab(s)
	var body := _next(s,b)
	if lab:
		body = ("“I kept one lens from your grandmother’s broken spyglass.”" if b.rev==0 else "“Your first survey proved the speck could move.”" if b.surveys.size()>0 else "“One river plate, one trail print. Then we can read the sky.”")+"\n"+body
		var request:=MoonWalk.offer(s,"research_lab",rows,"site:research_lab:%d:"%s.day)
		if not request.is_empty():body=request if MoonWalk.pending(s) else request+"\n"+_next(s,b)
	for rank: int in 3:
		for id: String in PLATES:
			var filed: bool = b.classified.has(id)
			if not filed and not _evidence(s,b,id): continue
			var order := 0 if not filed else 1 if not b.gifts.has(id) else 2
			if order!=rank: continue
			var tag: String = ["Examine" if lab else "New observation","Reward at the lab","Filed"][rank]
			var name := _title(id) if not REMOTE.has(id) or filed else ("Lys" if id=="veil" else "Orison")+" light plates"
			rows.append(s.row("page:plate:"+id,name,tag,"fish" if Fishing.FISH.has(id) else "crystal" if REMOTE.has(id) else "hide"))
	var result := _card(SCIENTIST if lab else "Field journal",body,rows)
	result.diagram = []
	for i: int in 3:
		result.diagram.append({"label":["River","Trail","Sky"][i],"value":"%d / %d"%[progress[i],[5,4,2][i]],"active":progress[i]>0})
	return result

func act(s: State,id: String) -> String:
	if not valid(s.flags) or s.hp<=0 or s.day<1 or s.day>2147483646: return ""
	var b: Dictionary = s.flags.get(KEY,_blank())
	if id.begins_with("tern:"):return _send(s,id)
	var prefix:="site:research_lab:%d:"%s.day
	if _at_lab(s) and id in [prefix+"reserve",prefix+"beacon"]:
		return MoonWalk.act(s,id.trim_prefix(prefix))
	var p := id.split(":")
	if p.size()!=5 or p[0]!="study" or p[1]!=str(b.rev) or p[2]!=str(s.day) or not PLATES.has(p[3]): return ""
	var kind := p[3]
	var verb := p[4]
	if verb=="shade":
		if _site(s)!=kind or not _offer(s,b,kind) or b.baseline.has(kind): return ""
		b.baseline[kind]=s.day
	elif verb=="record":
		if _site(s)!=kind or not _offer(s,b,kind) or not b.baseline.has(kind): return ""
		b.surveys[kind] = s.day
		s.notify("Two matching plates. Take them to Mira in Skyline.")
	elif not _at_lab(s): return ""
	elif verb in ["0","1"]:
		if b.classified.has(kind) or not _evidence(s,b,kind): return ""
		if int(verb)!=PLATES[kind][3]:
			s.notify("Mira realigns the lens. Compare the marks again.")
			return ""
		b.classified[kind] = s.day
		s.award("exploration",18 if REMOTE.has(kind) else 8)
		s.notify("Classified  ·  "+_title(kind))
	elif verb in ["share","grant"]:
		if not b.classified.has(kind) or b.gifts.has(kind): return ""
		var rare := REMOTE.has(kind)
		var share := verb=="share"
		var gain := {("crystal" if rare else "seed"):2} if share else {}
		if not s.trade({},gain,0 if share else (28 if rare else 12)):
			s.notify("Make room, then collect your reward.")
			return ""
		b.gifts[kind] = 1 if share else 2
		s.notify("Haven receives a copy. Your field kit is packed." if share else "Stipend paid.")
	else: return ""
	b.rev += 1
	s.flags[KEY] = b
	s.sound("pick")
	return "page:signal" if verb in ["record","shade"] else "page:plate:"+kind
